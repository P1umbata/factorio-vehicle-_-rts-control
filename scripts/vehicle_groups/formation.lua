



local Layout = require("scripts.vehicle_groups.layout")
local Validator = require("scripts.vehicle_groups.validator")
local Matcher = require("scripts.vehicle_groups.matcher")
local Renderer = require("scripts.vehicle_groups.renderer")
local Dispatcher = require("scripts.vehicle_groups.dispatcher")

return function(common_player)

  local function get_formation_movement_type(vehicle)
    if not (vehicle and vehicle.valid) then return "ground" end
    local pdata = AD_vehicle and AD_vehicle.master_get_prototype_data and AD_vehicle.master_get_prototype_data(vehicle)
    if pdata and pdata.is_airplane then
      return "flying"
    end
    return (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground"
  end

  
  
  
  
  
  
  
  
  
  
  
  
  
  
  local function adjust_target_for_water(surface, target, ref_vehicle, movement_type, selected_ids)
    
    if movement_type == "water" and Validator and Validator.find_nearest_shore_water_pos and not Validator.is_water_tile(surface, target) then
      
      local shore_pt = Validator.find_nearest_shore_water_pos(surface, target, ref_vehicle, selected_ids)
      if shore_pt then return shore_pt end
    end
    return target
  end

  
  
  
  
  
  
  
  
  local function notify_no_space(player, target, active_vehicles)
    
    if player and player.valid then
      player.create_local_flying_text{
        position = target,
        text = {"AUTODRIVE-messages.no-space"},
        color = {r = 1, g = 0.3, b = 0.3}
      }
    end
    
    for _, sv in ipairs(active_vehicles or {}) do
      if sv.state and AD_vehicle and AD_vehicle.clear_vehicle_orders then
        AD_vehicle.clear_vehicle_orders(sv.state, {brake = true, clear_whole_convoy = true})
      end
    end
  end

  
  
  
  
  
  
  
  
  
  local function create_formation_task(params)
    
    local shape_id = params.metrics.shape
    local shape_ctx = { dir = params.metrics.unit_dir, max_layers = params.metrics.max_layers }
    local bounds = params.bounds or Layout.get_search_bounds(params.n_vehicles, params.metrics.spacing, shape_id, shape_ctx)
    local init_layers = bounds.initial_layers or bounds.initial_rings
    
    local raw_spots = Layout.generate_spots(params.target, params.metrics.spacing, params.n_vehicles, 0, init_layers, shape_ctx, shape_id)
    return {
      id = params.id,
      convoy_id = params.convoy_id,
      created_tick = game.tick,
      p = params.p,
      player = params.player,
      surface = params.surface,
      target = params.target,
      selected_vehicles = params.selected_vehicles,
      sorted_vehicles = params.sorted_vehicles,
      ref_vehicle = params.ref_vehicle,
      movement_type = params.movement_type,
      selected_ids = params.selected_ids,
      metrics = params.metrics,
      search_radius = bounds.search_radius,
      spatial_cache = nil, 
      min_dist_sq = (params.metrics.spacing - 1.0) ^ 2, 
      final_candidates = {}, 
      pool_target_count = params.n_vehicles + 18, 
      raw_spots = raw_spots, 
      spot_index = 1, 
      cur_ring = init_layers, 
      max_expansion_rings = bounds.max_expansion, 
      chunk_exists = params.chunk_exists,
      chunk_pos = params.chunk_pos,
      s = params.s,
      x = params.x,
      y = params.y,
      event = params.event,
      budget_per_tick = 15, 
    }
  end

  
  
  
  
  
  
  
  
  
  
  
  
  common_player.get_formation_slots = function(selected_vehicles, target, surface)
    
    if not (selected_vehicles and #selected_vehicles > 0 and target and surface) then return {} end

    
    local p_owner = selected_vehicles[1] and selected_vehicles[1].state and (selected_vehicles[1].state.owner or selected_vehicles[1].state.player)
    local metrics = Layout.calculate_group_metrics(selected_vehicles, target, { player = p_owner })
    if not metrics then return {} end

    local sorted_vehicles = metrics.sorted_vehicles
    local n_vehicles = #sorted_vehicles
    local ref_vehicle = sorted_vehicles[1].vehicle
    
    local movement_type = get_formation_movement_type(ref_vehicle)

    
    local selected_ids = {}
    for _, sv in ipairs(sorted_vehicles) do
      if sv.vehicle and sv.vehicle.valid then
        selected_ids[sv.vehicle.unit_number] = true
      end
    end

    
    target = adjust_target_for_water(surface, target, ref_vehicle, movement_type, selected_ids)

    
    local min_dist_sq = (metrics.spacing - 1.0) ^ 2
    local final_candidates = {}
    local pool_target_count = n_vehicles + 18

    
    local shape_id = metrics.shape
    local shape_ctx = { dir = metrics.unit_dir, max_layers = metrics.max_layers }
    local bounds = Layout.get_search_bounds(n_vehicles, metrics.spacing, shape_id, shape_ctx)
    local init_layers = bounds.initial_layers or bounds.initial_rings
    local spatial_cache = Validator.build_spatial_cache(surface, target, bounds.search_radius, ref_vehicle, selected_ids, movement_type)

    
    local function try_add_point(pt)
      
      if #final_candidates >= pool_target_count then return true end
      local next_idx = math.min(#final_candidates + 1, n_vehicles)
      local v_ref = sorted_vehicles[next_idx] and sorted_vehicles[next_idx].vehicle or ref_vehicle
      if not (v_ref and v_ref.valid) then
        v_ref = (ref_vehicle and ref_vehicle.valid and ref_vehicle) or nil
      end
      local m_type = (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and v_ref and v_ref.valid and AD_vehicle.master_get_vehicle_movement_type(v_ref)) or movement_type

      
      if not Validator.is_valid_point_for_vehicle(surface, pt, v_ref, m_type, selected_ids, spatial_cache) then
        return false 
      end

      
      for _, existing in ipairs(final_candidates) do
        local dx = pt.x - existing.x
        local dy = pt.y - existing.y
        if (dx * dx + dy * dy) < min_dist_sq then
          return false 
        end
      end

      
      table.insert(final_candidates, { x = pt.x, y = pt.y })
      return #final_candidates >= pool_target_count
    end

    
    local raw_spots = Layout.generate_spots(target, metrics.spacing, n_vehicles, 0, init_layers, shape_ctx, shape_id)
    for _, pt in ipairs(raw_spots or {}) do
      if try_add_point(pt) then break end
    end

    
    local cur_ring = init_layers
    while #final_candidates < n_vehicles and cur_ring < bounds.max_expansion do
      cur_ring = cur_ring + 1
      
      if spatial_cache and (cur_ring * metrics.spacing + 10.0) > spatial_cache.radius then
        local new_radius = cur_ring * metrics.spacing + 25.0
        spatial_cache = Validator.build_spatial_cache(surface, target, new_radius, ref_vehicle, selected_ids, movement_type) or spatial_cache
      end
      local extra_spots = Layout.generate_spots(target, metrics.spacing, n_vehicles, cur_ring, cur_ring, shape_ctx, shape_id)
      for _, pt in ipairs(extra_spots or {}) do
        if try_add_point(pt) then break end
      end
    end

    
    if #final_candidates == 0 then return {} end

    
    local valid_slots = {}
    for _, pt in ipairs(final_candidates) do
      local slot_proj = (pt.x - target.x) * metrics.unit_dir.x + (pt.y - target.y) * metrics.unit_dir.y
      table.insert(valid_slots, {
        slot = { x = pt.x, y = pt.y },
        proj = slot_proj,
        spacing = metrics.spacing
      })
    end

    return valid_slots
  end

  
  
  
  
  
  
  
  
  
  
  
  
  common_player.assign_formation_goals = function(selected_vehicles, target, surface)
    if not (selected_vehicles and #selected_vehicles > 0 and target and surface) then return {} end

    
    local valid_slots = common_player.get_formation_slots(selected_vehicles, target, surface)
    if not valid_slots or #valid_slots == 0 then return {} end

    local n_vehicles = #selected_vehicles
    local primary_slots = {}
    local reserve_slots = {}

    
    for i, vs in ipairs(valid_slots) do
      if i <= n_vehicles then
        table.insert(primary_slots, vs)
      else
        table.insert(reserve_slots, { x = vs.slot.x, y = vs.slot.y })
      end
    end

    
    local departure_queue = Matcher.assign_goals(selected_vehicles, primary_slots, target)
    if departure_queue then
      departure_queue.reserve_slots = reserve_slots
    end

    return departure_queue
  end

  
  
  
  
  
  
  
  
  
  
  
  common_player.calculate_formation_spots = function(selected_vehicles, target, surface)
    if not (selected_vehicles and #selected_vehicles > 0 and target and surface) then return {} end

    local departure_queue = common_player.assign_formation_goals(selected_vehicles, target, surface)
    local destination_slots = {}

    
    if departure_queue and #departure_queue > 0 then
      local goal_by_vehicle = {}
      for _, item in ipairs(departure_queue) do
        if item.sv and item.sv.vehicle and item.sv.vehicle.valid then
          goal_by_vehicle[item.sv.vehicle.unit_number] = item.assigned_goal
        end
      end
      for _, sv in ipairs(selected_vehicles) do
        local slot_pos = (sv.vehicle and sv.vehicle.valid and goal_by_vehicle[sv.vehicle.unit_number]) or sv.assigned_slot
        if slot_pos then
          table.insert(destination_slots, { x = slot_pos.x, y = slot_pos.y })
        end
      end
    end

    
    if #destination_slots == 0 then
      for i, sv in ipairs(selected_vehicles) do
        local angle = (i - 1) * (2 * math.pi / #selected_vehicles)
        local radius = math.max(3.0, #selected_vehicles * 2.0)
        table.insert(destination_slots, {
          x = target.x + radius * math.cos(angle),
          y = target.y + radius * math.sin(angle)
        })
      end
    end

    return destination_slots
  end

  
  
  
  
  
  
  
  common_player.process_formation_tasks = function(tick)
    
    if not (mod.formation_tasks and next(mod.formation_tasks)) then return end

    for task_id, task in pairs(mod.formation_tasks) do
      
      if not (task.surface and task.surface.valid) then
        mod.formation_tasks[task_id] = nil
      elseif not task.spatial_cache then
        
        if task.ref_vehicle and not task.ref_vehicle.valid then
          task.ref_vehicle = nil
          if task.sorted_vehicles then
            for _, sv in ipairs(task.sorted_vehicles) do
              if sv.vehicle and sv.vehicle.valid then
                task.ref_vehicle = sv.vehicle
                break
              end
            end
          end
        end
        if not task.ref_vehicle then
          mod.formation_tasks[task_id] = nil
        else
          task.spatial_cache = Validator.build_spatial_cache(task.surface, task.target, task.search_radius, task.ref_vehicle, task.selected_ids, task.movement_type)
        end
      else
        
        local budget = task.budget_per_tick or 15
        local checks_done = 0
        local task_finished = false
        local n_vehicles = #task.selected_vehicles
        local raw_spots = task.raw_spots or {}

        while checks_done < budget and not task_finished do
          
          if #task.final_candidates >= task.pool_target_count then
            task_finished = true
            break
          end

          
          if task.spot_index <= #raw_spots then
            local pt = raw_spots[task.spot_index]
            task.spot_index = task.spot_index + 1
            checks_done = checks_done + 1

            local next_idx = math.min(#task.final_candidates + 1, n_vehicles)
            local v_ref = task.sorted_vehicles[next_idx] and task.sorted_vehicles[next_idx].vehicle
            if not (v_ref and v_ref.valid) then
              v_ref = (task.ref_vehicle and task.ref_vehicle.valid and task.ref_vehicle) or nil
              if not v_ref and task.sorted_vehicles then
                for _, sv in ipairs(task.sorted_vehicles) do
                  if sv.vehicle and sv.vehicle.valid then
                    v_ref = sv.vehicle
                    task.ref_vehicle = v_ref
                    break
                  end
                end
              end
            end

            
            if not v_ref then
              task_finished = true
              mod.formation_tasks[task_id] = nil
              break
            end

            local m_type = (v_ref and v_ref.valid) and get_formation_movement_type(v_ref) or task.movement_type

            
            if Validator.is_valid_point_for_vehicle(task.surface, pt, v_ref, m_type, task.selected_ids, task.spatial_cache) then
              local too_close = false
              for _, existing in ipairs(task.final_candidates) do
                local dx = pt.x - existing.x
                local dy = pt.y - existing.y
                if (dx * dx + dy * dy) < task.min_dist_sq then
                  too_close = true
                  break
                end
              end
              
              if not too_close then
                table.insert(task.final_candidates, { x = pt.x, y = pt.y, ring = pt.ring or task.cur_ring or 1 })
                if #task.final_candidates >= task.pool_target_count then
                  task_finished = true
                  break
                end
              end
            end
          else
            
            if #task.final_candidates < n_vehicles and task.cur_ring < task.max_expansion_rings then
              task.cur_ring = task.cur_ring + 1
              
              if task.spatial_cache and (task.cur_ring * task.metrics.spacing + 10.0) > task.spatial_cache.radius then
                local new_radius = task.cur_ring * task.metrics.spacing + 25.0
                local ref_v = (task.ref_vehicle and task.ref_vehicle.valid and task.ref_vehicle) or nil
                if not ref_v and task.sorted_vehicles then
                  for _, sv in ipairs(task.sorted_vehicles) do
                    if sv.vehicle and sv.vehicle.valid then
                      ref_v = sv.vehicle
                      task.ref_vehicle = ref_v
                      break
                    end
                  end
                end
                if ref_v then
                  task.spatial_cache = Validator.build_spatial_cache(task.surface, task.target, new_radius, ref_v, task.selected_ids, task.movement_type) or task.spatial_cache
                end
              end
              local shape_ctx = { dir = task.metrics and task.metrics.unit_dir, max_layers = task.metrics and task.metrics.max_layers }
              task.raw_spots = Layout.generate_spots(task.target, task.metrics.spacing, n_vehicles, task.cur_ring, task.cur_ring, shape_ctx, task.metrics and task.metrics.shape)
              raw_spots = task.raw_spots
              task.spot_index = 1
            else
              task_finished = true
              break
            end
          end
        end

        
        if task_finished then
          mod.formation_tasks[task_id] = nil

          
          local active_vehicles = {}
          for _, sv in ipairs(task.selected_vehicles) do
            if sv.vehicle and sv.vehicle.valid then
              table.insert(active_vehicles, sv)
            end
          end

          if #active_vehicles > 0 and #task.final_candidates > 0 then
            
            if task.convoy_id then
              if AD_driving and AD_driving.convoy and AD_driving.convoy.apply_refined_parking_slots then
                AD_driving.convoy.apply_refined_parking_slots(task.convoy_id, task.target, task.metrics, task.final_candidates, task.p, task.surface)
              end
            else
              
              local valid_slots = {}
              for _, pt in ipairs(task.final_candidates) do
                local slot_proj = (pt.x - task.target.x) * task.metrics.unit_dir.x + (pt.y - task.target.y) * task.metrics.unit_dir.y
                table.insert(valid_slots, {
                  slot = { x = pt.x, y = pt.y },
                  proj = slot_proj,
                  spacing = task.metrics.spacing
                })
              end

              local n_active = #active_vehicles
              local primary_slots = {}
              local reserve_slots = {}
              for i, vs in ipairs(valid_slots) do
                if i <= n_active then
                  table.insert(primary_slots, vs)
                else
                  table.insert(reserve_slots, { x = vs.slot.x, y = vs.slot.y })
                end
              end

              
              local departure_queue = Matcher.assign_goals(active_vehicles, primary_slots, task.target)
              if departure_queue and #departure_queue > 0 then
                departure_queue.reserve_slots = reserve_slots
                
                Dispatcher.launch_formation_group(departure_queue, task.event, task.player, task.chunk_exists, task.chunk_pos, task.s, task.x, task.y)
                local is_loop_order = task.event and (task.event.is_loop or task.event.is_ctrl or task.event.control)
                local is_queue_order = task.event and (task.event.is_shift or task.event.shift)
                
                if not is_loop_order and not is_queue_order then
                  Renderer.render_destination_preview(task.p, task.surface, departure_queue)
                end
              elseif task.player and task.player.valid then
                notify_no_space(task.player, task.target, active_vehicles)
              end
            end
          elseif task.player and task.player.valid and #active_vehicles > 0 and not task.convoy_id then
            
            notify_no_space(task.player, task.target, active_vehicles)
          end
        end
      end
    end
  end

  
  
  
  
  
  
  
  
  
  
  
  common_player.queue_convoy_formation_task = function(convoy_id, selected_vehicles, target, surface, p, player, formation_dir, formation_layers)
    if not (convoy_id and selected_vehicles and #selected_vehicles > 0 and target and surface) then return end
    local cdata = mod.active_convoys and mod.active_convoys[convoy_id]
    
    if cdata and cdata.is_patrol then return end
    local dir_override = formation_dir or (cdata and cdata.formation_dir)
    local layers_override = (formation_layers ~= nil) and formation_layers or (cdata and cdata.formation_layers)
    local metrics = Layout.calculate_group_metrics(selected_vehicles, target, { player = player, p = p, dir = dir_override, max_layers = layers_override })
    if not metrics then return end

    local sorted_vehicles = metrics.sorted_vehicles
    local n_vehicles = #sorted_vehicles
    local ref_vehicle = sorted_vehicles[1].vehicle
    local movement_type = get_formation_movement_type(ref_vehicle)

    local selected_ids = {}
    for _, sv in ipairs(sorted_vehicles) do
      if sv.vehicle and sv.vehicle.valid then
        selected_ids[sv.vehicle.unit_number] = true
      end
    end

    local task_id = "convoy_form_" .. convoy_id
    mod.formation_tasks = mod.formation_tasks or {}
    
    mod.formation_tasks[task_id] = create_formation_task({
      id = task_id,
      convoy_id = convoy_id,
      p = p,
      player = player,
      surface = surface,
      target = target,
      selected_vehicles = selected_vehicles,
      sorted_vehicles = sorted_vehicles,
      ref_vehicle = ref_vehicle,
      movement_type = movement_type,
      selected_ids = selected_ids,
      metrics = metrics,
      n_vehicles = n_vehicles
    })
  end

  
  
  
  
  
  
  
  
  
  
  
  common_player.assign_and_render_formation = function(selected_vehicles, target, event, p, player, chunk_exists, chunk_pos, s, x, y)
    if not (selected_vehicles and #selected_vehicles > 0 and target) then return end

    local surface = event.surface

    
    local first_veh = selected_vehicles[1] and selected_vehicles[1].vehicle
    local mtype = get_formation_movement_type(first_veh)
    target = adjust_target_for_water(surface, target, first_veh, mtype)

    
    local metrics = Layout.calculate_group_metrics(selected_vehicles, target, {
      player = player,
      p = p,
      dir = event and event.formation_dir,
      max_layers = event and event.formation_layers,
    })
    if not metrics then return end

    local sorted_vehicles = metrics.sorted_vehicles
    local n_vehicles = #sorted_vehicles
    local ref_vehicle = sorted_vehicles[1].vehicle
    local movement_type = (ref_vehicle and ref_vehicle.valid) and get_formation_movement_type(ref_vehicle) or mtype

    local selected_ids = {}
    for _, sv in ipairs(sorted_vehicles) do
      if sv.vehicle and sv.vehicle.valid then
        selected_ids[sv.vehicle.unit_number] = true
        
        if sv.state and not sv.state.is_spider then
          AD_vehicle.brake(sv.state)
        end
      end
    end

    
    mod.formation_tasks = mod.formation_tasks or {}
    for tid, existing in pairs(mod.formation_tasks) do
      for _, sv in ipairs(existing.selected_vehicles or {}) do
        if sv.vehicle and sv.vehicle.valid and selected_ids[sv.vehicle.unit_number] then
          mod.formation_tasks[tid] = nil
          break
        end
      end
    end

    
    local task_id = "form_" .. game.tick .. "_" .. p .. "_" .. math.random(1000, 9999)
    mod.formation_tasks[task_id] = create_formation_task({
      id = task_id,
      p = p,
      player = player,
      surface = surface,
      target = target,
      selected_vehicles = selected_vehicles,
      sorted_vehicles = sorted_vehicles,
      ref_vehicle = ref_vehicle,
      movement_type = movement_type,
      selected_ids = selected_ids,
      metrics = metrics,
      n_vehicles = n_vehicles,
      chunk_exists = chunk_exists,
      chunk_pos = chunk_pos,
      s = s,
      x = x,
      y = y,
      event = event
    })

    
    if n_vehicles <= 4 then
      common_player.process_formation_tasks(game.tick)
    end
  end

end
