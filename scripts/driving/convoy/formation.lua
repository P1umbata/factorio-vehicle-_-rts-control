



local Renderer = require("scripts.vehicle_groups.renderer")
local Validator = require("scripts.vehicle_groups.validator")
local Layout = require("scripts.vehicle_groups.layout")

return function(convoy)

  
  
  
  local function dist_sq(p1, p2)
    local dx = p1.x - p2.x
    local dy = p1.y - p2.y
    return dx * dx + dy * dy
  end

  
  
  
  local function dist(p1, p2)
    return math.sqrt(dist_sq(p1, p2))
  end
  convoy.dist = dist
  convoy.dist_sq = dist_sq

  
  
  
  
  
  
  
  
  
  
  
  convoy.calculate_destination_slots = function(selected_vehicles, target, metrics)
    local n = #selected_vehicles
    local destination_slots = {}
    
    metrics = metrics or (Layout and Layout.calculate_group_metrics and Layout.calculate_group_metrics(selected_vehicles, target))
    if metrics and Layout.generate_ring_range then
      if n <= 9 then
        
        local raw_spots = Layout.generate_ring_range(target, metrics.spacing, n, 1, 1)
        for _, s in ipairs(raw_spots) do
          table.insert(destination_slots, { x = s.x, y = s.y, ring = s.ring or 1 })
        end
      else
        
        local base_ring = Layout.get_base_ring_count and Layout.get_base_ring_count(n) or 2
        local raw_spots = Layout.generate_ring_range(target, metrics.spacing, n, 0, base_ring)
        local min_d_sq = (metrics.spacing - 1.0) ^ 2
        for _, spot in ipairs(raw_spots) do
          local is_ok = true
          for _, chosen in ipairs(destination_slots) do
            local dx = spot.x - chosen.x
            local dy = spot.y - chosen.y
            if (dx * dx + dy * dy) < min_d_sq then
              is_ok = false
              break
            end
          end
          if is_ok then
            table.insert(destination_slots, { x = spot.x, y = spot.y, ring = spot.ring or 0 })
            if #destination_slots >= n then break end
          end
        end
        if #destination_slots < n then
          local extra_spots = Layout.generate_ring_range(target, metrics.spacing, n, base_ring + 1, base_ring + 2)
          for _, spot in ipairs(extra_spots) do
            local is_ok = true
            for _, chosen in ipairs(destination_slots) do
              local dx = spot.x - chosen.x
              local dy = spot.y - chosen.y
              if (dx * dx + dy * dy) < min_d_sq then
                is_ok = false
                break
              end
            end
            if is_ok then
              table.insert(destination_slots, { x = spot.x, y = spot.y, ring = spot.ring or (base_ring + 1) })
              if #destination_slots >= n then break end
            end
          end
        end
      end

      
      local u_x = (metrics.unit_dir and metrics.unit_dir.x) or 1.0
      local u_y = (metrics.unit_dir and metrics.unit_dir.y) or 0.0
      table.sort(destination_slots, function(a, b)
        local proj_a = (a.x - target.x) * u_x + (a.y - target.y) * u_y
        local proj_b = (b.x - target.x) * u_x + (b.y - target.y) * u_y
        return proj_a > proj_b
      end)
      
      while #destination_slots > n do
        table.remove(destination_slots)
      end
      while #destination_slots < n do
        table.insert(destination_slots, target)
      end
    else
      
      for _, sv in ipairs(selected_vehicles) do
        table.insert(destination_slots, target)
      end
    end
    return destination_slots
  end

  
  
  
  
  
  
  
  
  
  convoy.render_destination_preview = function(selected_vehicles, destination_slots, surface, p)
    if not (p and surface and destination_slots) then return end
    
    Renderer.clear_player_preview(p)
    
    for i, sv in ipairs(selected_vehicles) do
      local spot = destination_slots[i]
      local veh = sv.vehicle or sv.entity
      if spot and spot.x and spot.y and veh and veh.valid then
        local veh_r = (Renderer and Renderer.get_vehicle_reticle_radius and Renderer.get_vehicle_reticle_radius(veh)) or 1.2
        Renderer.draw_formation_reticle({
          target = spot,
          surface = surface,
          radius = veh_r,
          vehicle = veh,
          time_to_live = 180,
          store = mod.player_click_renderings[p],
        })
      end
    end
  end

  
  
  
  
  
  
  
  
  
  
  
  
  convoy.apply_refined_parking_slots = function(convoy_id, target, metrics, final_candidates, p, surface)
    local cdata = mod.active_convoys and mod.active_convoys[convoy_id]
    if not (cdata and cdata.vehicles and #cdata.vehicles > 0 and final_candidates and #final_candidates > 0) then
      return
    end
    
    local is_relevant_target = not cdata.target or (target and math.sqrt((cdata.target.x - target.x)^2 + (cdata.target.y - target.y)^2) < 20.0)
    if not is_relevant_target then return end

    
    local ref_throat = cdata.throat_out
    local u_x = metrics and metrics.unit_dir and metrics.unit_dir.x or 1.0
    local u_y = metrics and metrics.unit_dir and metrics.unit_dir.y or 0.0
    if ref_throat then
      local t_dx = target.x - ref_throat.x
      local t_dy = target.y - ref_throat.y
      local t_len = math.sqrt(t_dx * t_dx + t_dy * t_dy)
      if t_len > 0.1 then
        u_x = t_dx / t_len
        u_y = t_dy / t_len
      end
    end

    
    local candidates_by_ring = {}
    local available_rings = {}
    for _, pt in ipairs(final_candidates) do
      local r = pt.ring or 1
      if not candidates_by_ring[r] then
        candidates_by_ring[r] = {}
        table.insert(available_rings, r)
      end
      table.insert(candidates_by_ring[r], pt)
    end
    table.sort(available_rings)

    
    local chosen_slots = {}
    local n_needed = #cdata.vehicles
    for _, r in ipairs(available_rings) do
      local ring_pts = candidates_by_ring[r]
      table.sort(ring_pts, function(a, b)
        local fwd_a = (a.x - target.x) * u_x + (a.y - target.y) * u_y
        local fwd_b = (b.x - target.x) * u_x + (b.y - target.y) * u_y
        return fwd_a > fwd_b
      end)
      for _, pt in ipairs(ring_pts) do
        table.insert(chosen_slots, { x = pt.x, y = pt.y })
        if #chosen_slots >= n_needed then break end
      end
      if #chosen_slots >= n_needed then break end
    end

    
    if ref_throat then
      table.sort(chosen_slots, function(a, b)
        local da = (a.x - ref_throat.x)^2 + (a.y - ref_throat.y)^2
        local db = (b.x - ref_throat.x)^2 + (b.y - ref_throat.y)^2
        return da > db
      end)
    else
      table.sort(chosen_slots, function(a, b)
        local fwd_a = (a.x - target.x) * u_x + (a.y - target.y) * u_y
        local fwd_b = (b.x - target.x) * u_x + (b.y - target.y) * u_y
        return fwd_a > fwd_b
      end)
    end

    
    local refined_slots = {}
    for idx, vid in ipairs(cdata.vehicles) do
      local chosen_slot = chosen_slots[idx] or target
      table.insert(refined_slots, chosen_slot)
      local vst = mod.vehicles and mod.vehicles[vid]
      if vst then
        local old_slot = vst.convoy_slot
        vst.convoy_slot = chosen_slot
        
        if cdata.cached_exit_paths and old_slot and (old_slot.x ~= chosen_slot.x or old_slot.y ~= chosen_slot.y) then
          cdata.cached_exit_paths[vid] = nil
        end
        
        if cdata.layout_applied then
          vst.goal = chosen_slot
          vst.last_target_goal = chosen_slot
          if convoy.apply_single_vehicle_parking_layout then
            convoy.apply_single_vehicle_parking_layout(cdata, idx, vid)
          end
        end
      end
    end
    cdata.destination_slots = refined_slots
    cdata.formation_ready = true
    AD.writeDebug("Convoy %s destination parking slots refined via background formation task (%s slots)", {convoy_id, #refined_slots})

    
    if not cdata.layout_applied and not cdata.is_patrol and (not cdata.order_queue or #cdata.order_queue == 0) and not cdata.waiting_extension_path then
      local leader_id = cdata.leader_id or (cdata.vehicles and cdata.vehicles[1])
      local leader_st = leader_id and mod.vehicles and mod.vehicles[leader_id]
      local is_departing = leader_st and leader_st.initial_departure_delay and (leader_st.initial_departure_delay > game.tick)
      local click_age = cdata.last_queue_click_tick and (game.tick - cdata.last_queue_click_tick) or 999
      local queue_delay = (cdata.is_queue_order or is_departing) and 60 or 30
      if not is_departing and click_age >= queue_delay and convoy.apply_final_parking_layout then
        convoy.apply_final_parking_layout(cdata)
      end
    end

    
    local leader_id = cdata.leader_id or (cdata.vehicles and cdata.vehicles[1])
    local leader_st = leader_id and mod.vehicles and mod.vehicles[leader_id]
    local is_departing = leader_st and leader_st.initial_departure_delay and (leader_st.initial_departure_delay > game.tick)
    local is_queue_active = cdata.is_queue_order or (cdata.order_queue and #cdata.order_queue > 0) or is_departing or (cdata.last_queue_click_tick and (game.tick - cdata.last_queue_click_tick < 60))
    if not cdata.is_patrol and not is_queue_active and p and surface and surface.valid then
      local tail_target = cdata.target
      local is_tail = not tail_target or (target and math.abs(target.x - tail_target.x) < 1.0 and math.abs(target.y - tail_target.y) < 1.0)
      if is_tail then
        Renderer.clear_player_preview(p)
        for idx, vid in ipairs(cdata.vehicles) do
          local spot = refined_slots[idx]
          local vst = mod.vehicles and mod.vehicles[vid]
          local vent = vst and vst.entity
          if spot and spot.x and spot.y and vent and vent.valid then
            local veh_r = (Renderer and Renderer.get_vehicle_reticle_radius and Renderer.get_vehicle_reticle_radius(vent)) or 1.2
            Renderer.draw_formation_reticle({
              target = spot,
              surface = surface,
              radius = veh_r,
              vehicle = vent,
              time_to_live = 180,
              store = mod.player_click_renderings[p],
            })
          end
        end
      end
    end
  end

  convoy.init_convoy = function(selected_vehicles, target, event, p, player, chunk_exists, chunk_pos, s, x, y, force_convoy, skip_formation_preview)
    local min_vehicles = settings.global["autodrive-convoy-min-vehicles"] and settings.global["autodrive-convoy-min-vehicles"].value or 2
    if not (selected_vehicles and #selected_vehicles >= min_vehicles and target) then return false end

    local surface = event.surface
    local first_veh = selected_vehicles[1] and selected_vehicles[1].vehicle
    local first_mtype = first_veh and AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(first_veh) or "ground"
    local is_spider = (first_veh and first_veh.valid and first_veh.type == "spider-vehicle") or (selected_vehicles[1] and selected_vehicles[1].state and selected_vehicles[1].state.is_spider)
    local allow_spiders = settings.global["autodrive-convoy-enable-spidertrons"] and settings.global["autodrive-convoy-enable-spidertrons"].value
    local allow_aircraft = settings.global["autodrive-convoy-enable-aircraft"] and settings.global["autodrive-convoy-enable-aircraft"].value
    if (is_spider or first_mtype == "spider") and not allow_spiders then
      return false
    end
    if first_mtype == "flying" and not allow_aircraft then
      return false
    end
    if first_mtype == "water" and Validator and Validator.find_nearest_shore_water_pos and not Validator.is_water_tile(surface, target) then
      local shore_target = Validator.find_nearest_shore_water_pos(surface, target, first_veh)
      if shore_target then
        target = shore_target
      end
    end

    
    local center_x = 0
    local center_y = 0
    local n = #selected_vehicles
    for _, sv in ipairs(selected_vehicles) do
      center_x = center_x + sv.vehicle.position.x
      center_y = center_y + sv.vehicle.position.y
    end
    local group_center = { x = center_x / n, y = center_y / n }

    
    local dx = target.x - group_center.x
    local dy = target.y - group_center.y
    local total_dist = math.sqrt(dx * dx + dy * dy)
    local is_queued = (event and (event.is_shift or event.is_loop or event.is_ctrl or event.shift or event.control))
    local convoy_min_dist = (is_queued or force_convoy) and 0 or (settings.global["autodrive-convoy-distance"] and settings.global["autodrive-convoy-distance"].value or 100)
    if total_dist <= convoy_min_dist or total_dist < 1.0 then
      return false
    end
    local dir_vec = { x = dx / total_dist, y = dy / total_dist }

    
    table.sort(selected_vehicles, function(a, b)
      local proj_a = a.vehicle.position.x * dir_vec.x + a.vehicle.position.y * dir_vec.y
      local proj_b = b.vehicle.position.x * dir_vec.x + b.vehicle.position.y * dir_vec.y
      return proj_a > proj_b
    end)

    local leader_sv = selected_vehicles[1]
    local leader_entity = leader_sv.vehicle
    local leader_state = leader_sv.state
    local convoy_id = "convoy_" .. game.tick .. "_" .. leader_entity.unit_number

    local surface = event.surface
    local is_loop = (event and (event.is_loop or event.is_ctrl or event.control)) and true or false
    local is_shift = (event and (event.is_shift or event.shift)) and true or false

    local metrics = Layout and Layout.calculate_group_metrics and Layout.calculate_group_metrics(selected_vehicles, target)

    
    
    local destination_slots = convoy.calculate_destination_slots(selected_vehicles, target, metrics)

    if not is_loop and AD_player and AD_player.queue_convoy_formation_task then
      AD_player.queue_convoy_formation_task(convoy_id, selected_vehicles, target, surface, p, player)
    end

    local max_dest_radius = 0
    for _, slot in ipairs(destination_slots) do
      local r_d = dist(slot, target)
      if r_d > max_dest_radius then max_dest_radius = r_d end
    end

    local max_group_radius = 0
    for _, sv in ipairs(selected_vehicles) do
      local r_g = dist(sv.vehicle.position, group_center)
      if r_g > max_group_radius then max_group_radius = r_g end
    end

    mod.active_convoys = mod.active_convoys or {}
    local vehicle_ids = {}
    for _, sv in ipairs(selected_vehicles) do
      table.insert(vehicle_ids, sv.vehicle.unit_number)
    end

    local first_patrol_wpt = nil
    if is_loop then
      local c_net_id = "c_" .. tostring(convoy_id)
      local f = leader_entity and leader_entity.valid and leader_entity.force
      first_patrol_wpt = { x = target.x, y = target.y, is_loop_waypoint = true, network_id = c_net_id }
      if AD_path and AD_path.master_create_node then
        local nid, node = AD_path.master_create_node(c_net_id, surface, f, first_patrol_wpt, nil, { is_patrol = true })
        first_patrol_wpt = node or first_patrol_wpt
        first_patrol_wpt.id = nid or first_patrol_wpt.id
        if AD_path.master_bind_convoy_target then
          AD_path.master_bind_convoy_target(convoy_id, c_net_id, nid)
        end
      elseif AD_path and AD_path.ensure_waypoint_model then
        first_patrol_wpt = AD_path.ensure_waypoint_model(first_patrol_wpt, { id = convoy_id, convoy_id = convoy_id, surface = surface, force = f })
      end
    end
    local convoy_data = {
      id = convoy_id,
      leader_id = leader_entity.unit_number,
      vehicles = vehicle_ids,
      target = target,
      dir_vec = dir_vec,
      group_center = group_center,
      max_group_radius = max_group_radius,
      max_dest_radius = max_dest_radius,
      spacing = (metrics and metrics.spacing) or 4.0,
      max_spare_radius = math.max(16.0, (max_dest_radius or 6.0) + (((metrics and metrics.spacing) or 4.0) * 2.5)),
      throat_in = nil,
      throat_out = nil,
      launch_queue = {},
      in_transit_count = 0,
      released_index = 1,
      released_tick = game.tick,
      status = "waiting_master_path",
      master_path = nil,
      trunk_request_id = nil,
      created_tick = game.tick,
      surface = surface,
      player_index = p,
      destination_slots = destination_slots,
      is_queue_order = is_shift and true or nil,
      last_queue_click_tick = is_shift and game.tick or nil,
      is_patrol = is_loop or nil,
      in_patrol_approach = is_loop and true or nil,
      last_patrol_click_tick = is_loop and game.tick or nil,
      patrol_player_index = is_loop and p or nil,
      patrol_finalized = nil,
      patrol_remote_released = nil,
      reached_penultimate_waypoint = nil,
      patrol_targets = is_loop and { first_patrol_wpt } or nil,
      patrol_cycle_idx = 1,
      start_grace_tick = game.tick + 60
    }
    mod.active_convoys[convoy_id] = convoy_data


    for i, sv in ipairs(selected_vehicles) do
      local v_state = sv.state

      if AD_vehicle and AD_vehicle.clear_vehicle_orders then
        AD_vehicle.clear_vehicle_orders(v_state, {keep_convoy_mode = true, brake = true})
      else
        if AD_path and AD_path.remove_path_rendering then
          AD_path.remove_path_rendering(v_state)
        end
        if AD_path and AD_path.remove_target_rendering then
          AD_path.remove_target_rendering(v_state)
        end
      end

      v_state.drive_mode = "convoy"
      v_state.convoy_id = convoy_id
      v_state.convoy_group_id = convoy_id
      v_state.convoy_index = i
      v_state.convoy_leader = leader_entity.unit_number
      v_state.convoy_status = "waiting_master_path"
      v_state.convoy_front = (i > 1) and selected_vehicles[i - 1].vehicle.unit_number or nil
      v_state.convoy_rear = (i < n) and selected_vehicles[i + 1].vehicle.unit_number or nil
      v_state.convoy_slot = destination_slots[i]
      v_state.goal = target
      v_state.last_target_goal = target
      v_state.last_aura_tick = game.tick + (i % 30)
      v_state.is_queue_order = is_shift and true or nil
      v_state.last_queue_click_tick = is_shift and game.tick or nil
      v_state.is_patrol = is_loop and true or nil
      v_state.in_patrol_approach = is_loop and true or nil
      v_state.last_patrol_click_tick = is_loop and game.tick or nil
      v_state.patrol_player_index = is_loop and p or nil
      v_state.patrol_finalized = nil
      v_state.patrol_remote_released = nil
      v_state.reached_penultimate_waypoint = nil
      v_state.patrol_spots = nil
      v_state.arrived = nil
      v_state.cleanup_after_tick = nil
      v_state.departed = nil
      v_state.path = nil
      v_state.path_index = nil
      v_state.is_driving = false
      v_state.initial_departure_delay = game.tick + 60
      v_state.radius = 1.0

      local is_water = (sv.mtype == "water") or (sv.vehicle and sv.vehicle.valid and AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(sv.vehicle) == "water")
      if is_water then
        v_state.shore_departure_grace_until = game.tick + 60
        v_state.water_order_tick = game.tick
        v_state.water_stuck = nil
        v_state.last_water_goal_check = nil
        v_state.hot_aura_ticks = nil
        v_state.aura_override_ticks = nil
        v_state.rescue_ticks = nil
        v_state.rescue_target = nil
        v_state.stuck_points = 0
        v_state.stuck_ticks = 0
        v_state.unstick_attempts = 0
        v_state.severe_stuck = nil
        v_state.riding_state = nil
      end

      if not v_state.is_spider then
        AD_vehicle.brake(v_state)
      end
    end

    local bounding_box = AD_path.master_get_expanded_bounding_box and AD_path.master_get_expanded_bounding_box(leader_entity, leader_state)
                      or { left_top = {-1.5, -1.5}, right_bottom = {1.5, 1.5} }
    local ctx = AD_path and AD_path.get_pathing_context and AD_path.get_pathing_context(leader_state, bounding_box)
    local mask = (ctx and ctx.collision_mask)
              or (AD_path and AD_path.master_get_collision_mask and AD_path.master_get_collision_mask(leader_entity, ctx and ctx.mtype))
              or (leader_entity.prototype and leader_entity.prototype.collision_mask)

    local engine_goal = target
    if ctx and ctx.mtype == "water" and AD_path and AD_path.get_water_approach_goal then
      local approach_goal = AD_path.get_water_approach_goal(surface, target, leader_entity)
      if approach_goal and (approach_goal.x ~= target.x or approach_goal.y ~= target.y) then
        engine_goal = approach_goal
      end
    end

    local path_args = {
      bounding_box        = bounding_box,
      collision_mask      = mask,
      start               = leader_entity.position,
      goal                = engine_goal,
      force               = leader_entity.force,
      radius              = 1.5,
      can_open_gates      = true,
      entity_to_ignore    = leader_entity,
      pathfind_flags      = AD_path and AD_path.master_get_pathfind_flags and AD_path.master_get_pathfind_flags(leader_entity),
    }

    
    local direct_scout = {
      { position = { x = leader_entity.position.x, y = leader_entity.position.y } },
      { position = { x = engine_goal.x, y = engine_goal.y } }
    }
    local is_direct_clear = AD_path and AD_path.master_validate_direct_path and AD_path.master_validate_direct_path(
      direct_scout, leader_entity, leader_state, bounding_box, true, true
    )

    if is_direct_clear then
      AD.writeDebug("Convoy %s direct scout route approved (0-tick)! Initializing trunk immediately.", {convoy_id})
      if AD_path and AD_path.subdivide_long_segments then
        direct_scout = AD_path.subdivide_long_segments(direct_scout, 5.0)
      end
      convoy.handle_trunk_path_finished({ path = direct_scout }, convoy_id)
    else
      local enqueued = nil
      if AD_path and AD_path.enqueue_engine_request then
        enqueued = AD_path.enqueue_engine_request(
          leader_state,
          { vehicle = leader_entity, surface = surface, goal = engine_goal },
          path_args,
          "convoy_trunk",
          { convoy_id = convoy_id }
        )
      else
        local req_id = surface.request_path(path_args)
        if req_id then
          mod.convoy_trunk_requests = mod.convoy_trunk_requests or {}
          mod.convoy_trunk_requests[req_id] = convoy_id
          convoy_data.trunk_request_id = req_id
          enqueued = true
        end
      end

      if enqueued then
        AD.writeDebug("Enqueued Convoy Scout Path %s from Leader {%s, %s} to Target {%s, %s}!",
                      {convoy_id, leader_entity.position.x, leader_entity.position.y, target.x, target.y})
      else
        convoy.abort_convoy_to_standard(convoy_id, selected_vehicles, target, event, p, player)
        return false
      end
    end

    mod.player_click_renderings = mod.player_click_renderings or {}
    if mod.player_click_renderings[p] then
      for _, rid in ipairs(mod.player_click_renderings[p]) do
        if rid and rid.valid then rid:destroy() end
      end
      mod.player_click_renderings[p] = {}
    end

    
    if not is_loop and not is_shift and not skip_formation_preview and Renderer and Renderer.draw_formation_reticle and surface then
      local leader_r = (leader_entity and leader_entity.valid and Renderer and Renderer.get_vehicle_reticle_radius and Renderer.get_vehicle_reticle_radius(leader_entity)) or 1.2
      Renderer.draw_formation_reticle({
        target = target,
        surface = surface,
        radius = leader_r,
        vehicle = leader_entity,
        time_to_live = 180,
        store = mod.player_click_renderings[p],
      })
    end

    return convoy_id
  end

  convoy.abort_convoy_to_standard = function(convoy_id, selected_vehicles, target, event, p, player)
    local convoy_data = mod.active_convoys and mod.active_convoys[convoy_id]
    if convoy_data and AD_path and AD_path.cleanup_wait_waypoints then
      AD_path.cleanup_wait_waypoints(convoy_data.patrol_targets)
    end
    if convoy_data and AD_path and AD_path.clear_convoy_trunk then
      AD_path.clear_convoy_trunk(convoy_data)
    end
    if mod.active_convoys then
      mod.active_convoys[convoy_id] = nil
    end

    local vehicles_to_abort = selected_vehicles
    if (not vehicles_to_abort or #vehicles_to_abort == 0) and convoy_data then
      vehicles_to_abort = {}
      for _, vid in ipairs(convoy_data.vehicles or {}) do
        local st = mod.vehicles[vid]
        if st and st.entity and st.entity.valid then
          table.insert(vehicles_to_abort, { state = st, vehicle = st.entity })
        end
      end
    end

    for _, sv in ipairs(vehicles_to_abort or {}) do
      if sv.state then
        sv.state.drive_mode = "goto_point"
        sv.state.convoy_id = nil
        sv.state.convoy_index = nil
        sv.state.convoy_front = nil
        sv.state.convoy_rear = nil
        sv.state.convoy_status = nil
        sv.state.initial_departure_delay = nil
        sv.state.is_driving = true
        local bbox = sv.vehicle and AD_path and AD_path.master_get_expanded_bounding_box and AD_path.master_get_expanded_bounding_box(sv.vehicle, sv.state)
        AD_path.request_path(sv.state, bbox)
      end
    end
  end

end
