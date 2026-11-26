local Renderer = require("scripts.vehicle_groups.renderer")
local Validator = require("scripts.vehicle_groups.validator")

local function is_point_in_selection_box(pt, ent)
  if not (ent and ent.valid and pt and pt.x and pt.y) then return false end
  local sbox = ent.selection_box
  if not sbox then return false end
  return pt.x >= (sbox.left_top.x - 0.1) and pt.x <= (sbox.right_bottom.x + 0.1)
     and pt.y >= (sbox.left_top.y - 0.1) and pt.y <= (sbox.right_bottom.y + 0.1)
end

return function(common_player)
  
  common_player.on_player_alt_selected_area = function(event)
    AD.entered_function({event})

    
    if not event.item or (event.item ~= AD.remote_control_name and not string.find(event.item, "autodrive")) then
      AD.entered_function(AD.EMPTY_TAB, "leave", AD.argprint(event.item).." is not our remote")
      return
    end

    local p = event.player_index
    local player = AD.ascertain_player(p)
    local p_char = player and player.valid and player.character
    local p_data = player and player.valid and mod.player_data[p]

    
    if p_data and p_data.suspended then
      local in_cursor = player.cursor_stack
      if in_cursor.valid_for_read and AD.is_remote_control(in_cursor.name) then
        in_cursor.clear()
      end
      AD.output(player, {"AUTODRIVE-misc.player_suspended"})
      AD.entered_function(AD.EMPTY_TAB, "leave", "player has been suspended from game")
      return
    end

    
    local f_data = player and player.valid and mod.force_data and mod.force_data[player.force.name]
    local is_unlocked = (f_data and f_data.enable_selectiontool)
    if not is_unlocked and player and player.valid then
      local tech = player.force.technologies["autodriving"] or player.force.technologies["nullius-autodriving"]
      if tech and tech.researched then
        if f_data then f_data.enable_selectiontool = true end
        is_unlocked = true
      end
    end

    if not is_unlocked then
      AD.entered_function(AD.EMPTY_TAB, "leave", "unlock tech not yet researched by force")
      return
    end

    
    local cur_tick = event.tick or (game and game.tick)
    if not event.is_loop and mod.last_loop_patrol_tick and mod.last_loop_patrol_tick[p] == cur_tick then
      AD.entered_function(AD.EMPTY_TAB, "leave", "duplicate selection event after loop patrol custom input")
      return
    end

    
    local target = {
      x = (event.area.left_top.x + event.area.right_bottom.x) / 2,
      y = (event.area.left_top.y + event.area.right_bottom.y) / 2
    }

    local chunk_exists = true
    local chunk_pos = AD.get_chunk_pos(target)
    local s = event.surface.index
    local x, y = chunk_pos.x, chunk_pos.y

    if player.controller_type == defines.controllers.remote then
      chunk_exists = event.surface.is_chunk_generated(chunk_pos)
    end

    local function check_helicopter_takeoff(v_ent, v_st)
      if not (v_ent and v_ent.valid) then return end
      if AD_vehicle and AD_vehicle.check_helicopter_takeoff then
        AD_vehicle.check_helicopter_takeoff(v_ent, p, v_st)
      end
    end

    local selected_vehicles = {}
    local processed_units = {}

    if not p_data then
      mod.player_data = mod.player_data or {}
      mod.player_data[p] = mod.player_data[p] or {}
      p_data = mod.player_data[p]
    end

    
    if p_data and p_data.last_selected_units and next(p_data.last_selected_units) then
      for u_id, vehicle in pairs(p_data.last_selected_units) do
        if not (vehicle and vehicle.valid) then
          p_data.last_selected_units[u_id] = nil
        elseif vehicle.surface ~= event.surface then
          
        elseif not AD_vehicle.has_fuel(vehicle) then
          p_data.last_selected_units[u_id] = nil
          local state_e = mod.vehicles[u_id]
          if state_e then
            state_e.selected = nil
            AD_vehicle.remove_vehicle(state_e)
          end
          if player and player.valid then
            player.create_local_flying_text{
              position = vehicle.position,
              text = {"AUTODRIVE-messages.no-fuel"},
              color = {r = 1, g = 0.25, b = 0.25}
            }
          end
        else
          local state = mod.vehicles[u_id]
          if not state then
            
            state = AD_vehicle.add_vehicle({entity = vehicle, owner = p, selected = true})
            if state and AD_vehicle and AD_vehicle.add_vehicle_selected_rendering then
              AD_vehicle.add_vehicle_selected_rendering(state)
            end
          else
            state.cleanup_after_tick = nil
            if not state.selected or state.owner ~= p then
              if AD_vehicle and AD_vehicle.set_owner then
                AD_vehicle.set_owner(vehicle, p)
              else
                state.owner = p
              end
              if AD_vehicle and AD_vehicle.add_vehicle_selected_rendering then
                AD_vehicle.add_vehicle_selected_rendering(state)
              end
              state.selected = true
            end
          end

          if state and AD_vehicle.vehicle_belongs_to_player(state, p) then
            local occupants = AD_vehicle.get_occupants(vehicle)
            local is_driver = occupants and (occupants.driver == player or occupants.driver == p_char)
            local is_passenger = occupants and (occupants.passenger == player or occupants.passenger == p_char)

            if (not state.circuit_goal) or is_driver or is_passenger then
              state.user_order_tick = game.tick
              table.insert(selected_vehicles, {state = state, vehicle = vehicle})
              processed_units[u_id] = true
            end
          end
        end
      end
    end

    
    for v, vehicle in pairs(f_data.vehicles or AD.EMPTY_TAB) do
      if not processed_units[v] then
        local state = mod.vehicles[v]

        if not (vehicle and vehicle.valid) then
          
        elseif vehicle.surface ~= event.surface then
          
        elseif not AD_vehicle.has_fuel(vehicle) then
          if state then
            state.selected = nil
            AD_vehicle.remove_vehicle(state)
          end
          if player and player.valid then
            player.create_local_flying_text{
              position = vehicle.position,
              text = {"AUTODRIVE-messages.no-fuel"},
              color = {r = 1, g = 0.25, b = 0.25}
            }
          end
        elseif state and state.selected and AD_vehicle.vehicle_belongs_to_player(state, p) then
          local occupants = AD_vehicle.get_occupants(vehicle)
          local is_driver = occupants and (occupants.driver == player or occupants.driver == p_char)
          local is_passenger = occupants and (occupants.passenger == player or occupants.passenger == p_char)

          if (not state.circuit_goal) or is_driver or is_passenger then
            state.user_order_tick = game.tick
            table.insert(selected_vehicles, {state = state, vehicle = vehicle})
            if p_data then
              p_data.last_selected_units = p_data.last_selected_units or {}
              p_data.last_selected_units[v] = vehicle
            end
          end
        end
      end
    end

    
    if #selected_vehicles == 0 then
      local p_veh = player.vehicle
      if p_veh and p_veh.valid and p_veh.surface == event.surface and AD_vehicle.has_fuel(p_veh) then
        local pv_state = mod.vehicles[p_veh.unit_number]
        if not pv_state then
          pv_state = AD_vehicle.add_vehicle({entity = p_veh, owner = p})
        else
          if AD_vehicle and AD_vehicle.set_owner then
            AD_vehicle.set_owner(p_veh, p)
          else
            pv_state.owner = p
          end
        end
        if pv_state then
          pv_state.user_order_tick = game.tick
          table.insert(selected_vehicles, {state = pv_state, vehicle = p_veh})
          if p_data then
            p_data.last_selected_units = { [p_veh.unit_number] = p_veh }
          end
        end
      end
    end

    
    if #selected_vehicles == 0 then
      for v, vehicle in pairs(f_data.vehicles or AD.EMPTY_TAB) do
        local state = mod.vehicles[v]
        if vehicle and vehicle.valid and vehicle.surface == event.surface then
          if not AD_vehicle.has_fuel(vehicle) then
            if state then
              state.selected = nil
              AD_vehicle.remove_vehicle(state)
            end
            if player and player.valid then
              player.create_local_flying_text{
                position = vehicle.position,
                text = {"AUTODRIVE-messages.no-fuel"},
                color = {r = 1, g = 0.25, b = 0.25}
              }
            end
          else
            if not state then
              state = AD_vehicle.add_vehicle({entity = vehicle, owner = p})
            end
            if state and AD_vehicle.vehicle_belongs_to_player(state, p) then
              state.user_order_tick = game.tick
              table.insert(selected_vehicles, {state = state, vehicle = vehicle})
            end
          end
        end
      end
    end

    if #selected_vehicles > 0 then
      local is_shift = (event.name == defines.events.on_player_alt_reverse_selected_area) or (event.is_shift == true) or (event.shift == true)
      local is_loop = (event.is_loop == true) or (event.is_ctrl == true) or (event.ctrl == true) or (event.control == true)
      event.is_shift = is_shift
      event.is_loop = is_loop

      
      local player_veh = (player and player.valid and (player.vehicle or (player.physical_vehicle and player.physical_vehicle.valid and player.physical_vehicle)))
      if not player_veh and p_char and p_char.valid and p_char.surface and p_char.surface.valid then
        local nearby_vehs = p_char.surface.find_entities_filtered{position = p_char.position, type = {"car", "spider-vehicle"}}
        for _, nv in ipairs(nearby_vehs) do
          if nv.valid and (nv.get_driver() == p_char or nv.get_passenger() == p_char) then
            player_veh = nv
            break
          end
        end
      end

      local box_w = math.abs(event.area.right_bottom.x - event.area.left_top.x)
      local box_h = math.abs(event.area.right_bottom.y - event.area.left_top.y)
      local is_click = (box_w <= 1.5 and box_h <= 1.5)
      local is_strategic_chart = (player and player.valid and player.render_mode == defines.render_mode.chart)

      
      local clicked_veh_target = nil
      if not is_strategic_chart and not is_loop and is_click and event.surface and event.surface.valid then
        local best_v = nil

        
        local sel = player and player.valid and player.selected
        if sel and sel.valid and sel.surface == event.surface
           and (sel.type == "car" or sel.type == "spider-vehicle" or (AD_vehicle and AD_vehicle.is_autodrive_vehicle and AD_vehicle.is_autodrive_vehicle(sel)))
           and not (AD_vehicle and AD_vehicle.is_excluded_vehicle and AD_vehicle.is_excluded_vehicle(sel))
           and (not player.force or sel.force == player.force) then
          best_v = sel
        end

        
        if not best_v and player_veh and player_veh.valid and player_veh.surface == event.surface then
          if is_point_in_selection_box(target, player_veh) then
            best_v = player_veh
          end
        end

        
        if not best_v then
          local cand_vehicles = {}
          local seen = {}
          local nearby = event.surface.find_entities_filtered{
            area = {{target.x - 4, target.y - 4}, {target.x + 4, target.y + 4}},
            type = {"car", "spider-vehicle"},
            force = player and player.force
          }
          if nearby then
            for _, ent in ipairs(nearby) do
              if ent and ent.valid and ent.unit_number and not seen[ent.unit_number]
                 and not (AD_vehicle and AD_vehicle.is_excluded_vehicle and AD_vehicle.is_excluded_vehicle(ent)) then
                seen[ent.unit_number] = true
                table.insert(cand_vehicles, ent)
              end
            end
          end
          if event.entities then
            for _, ent in ipairs(event.entities) do
              if ent and ent.valid and (ent.type == "car" or ent.type == "spider-vehicle")
                 and (not player or not player.force or ent.force == player.force)
                 and ent.unit_number and not seen[ent.unit_number]
                 and not (AD_vehicle and AD_vehicle.is_excluded_vehicle and AD_vehicle.is_excluded_vehicle(ent)) then
                seen[ent.unit_number] = true
                table.insert(cand_vehicles, ent)
              end
            end
          end

          if #cand_vehicles > 0 then
            local best_d2 = 999999
            for _, cv in ipairs(cand_vehicles) do
              if cv and cv.valid and is_point_in_selection_box(target, cv) then
                local d2 = (cv.position.x - target.x)^2 + (cv.position.y - target.y)^2
                if d2 < best_d2 then
                  best_d2 = d2
                  best_v = cv
                end
              end
            end
          end
        end

        if best_v then
          local other_vehicles_count = 0
          for _, sv in ipairs(selected_vehicles) do
            if sv.vehicle ~= best_v then
              other_vehicles_count = other_vehicles_count + 1
            end
          end
          if other_vehicles_count > 0 then
            clicked_veh_target = best_v
          end
        end
      end

      if clicked_veh_target then
        local leader_veh = clicked_veh_target
        local leader_id = leader_veh.unit_number
        local leader_state = mod.vehicles and mod.vehicles[leader_id]
        if not leader_state then
          AD_vehicle.add_vehicle({entity = leader_veh, owner = p})
          leader_state = mod.vehicles and mod.vehicles[leader_id]
        end
        if not leader_state then
          AD.entered_function("leave")
          return
        end
        leader_state.cleanup_after_tick = nil
        if leader_state.selected then
          leader_state.selected = nil
          if AD_vehicle and AD_vehicle.remove_vehicle_selected_rendering then
            AD_vehicle.remove_vehicle_selected_rendering(leader_veh)
          end
        end
        if AD_vehicle and AD_vehicle.reset_color then
          AD_vehicle.reset_color(leader_veh)
        end

        local all_already_following = true
        local eligible_count = 0
        for _, sv in ipairs(selected_vehicles) do
          if sv.vehicle ~= leader_veh then
            eligible_count = eligible_count + 1
            if not sv.state or sv.state.follow_vehicle_id ~= leader_id then
              all_already_following = false
            end
          end
        end

        if eligible_count > 0 and all_already_following then
          for _, sv in ipairs(selected_vehicles) do
            local state = sv.state
            if state then
              if leader_state and leader_state.escort_followers then
                leader_state.escort_followers[state.id] = nil
              end
              state.follow_vehicle_id = nil
              state.follow_type = nil
              if state.drive_mode == "follow_vehicle" then
                state.drive_mode = nil
              end
              if AD_vehicle and AD_vehicle.brake then
                AD_vehicle.brake(state)
              end
              if AD_gui and AD_gui.update_guis then
                AD_gui.update_guis(state)
              end
            end
          end
          if AD_vehicle and AD_vehicle.update_escort_lines and player and player.valid then
            AD_vehicle.update_escort_lines(player)
          end
        else
          local cand_ids = {}
          for _, sv in ipairs(selected_vehicles) do
            local vehicle = sv.vehicle
            if vehicle and vehicle.valid and vehicle ~= leader_veh then
              table.insert(cand_ids, vehicle.unit_number)
            end
          end

          if AD_sensors and AD_sensors.follow and AD_sensors.follow.would_exceed_escort_limit
             and AD_sensors.follow.would_exceed_escort_limit(nil, leader_id, cand_ids) then
            if player and player.valid then
              player.create_local_flying_text{
                text = {"AUTODRIVE-messages.escort-limit-exceeded", AD_sensors.follow.MAX_ESCORT_VEHICLES or 20},
                position = leader_veh.position,
                color = {r = 1, g = 0.25, b = 0.25}
              }
              player.play_sound{path = "utility/cannot_build"}
            end
            AD.entered_function("leave")
            return
          end

          leader_state.escort_followers = leader_state.escort_followers or {}
          if leader_state.follow_vehicle_id then
            local prev_l = mod.vehicles and mod.vehicles[leader_state.follow_vehicle_id]
            if prev_l and prev_l.escort_followers then
              prev_l.escort_followers[leader_state.id] = nil
            end
            leader_state.follow_vehicle_id = nil
            leader_state.follow_type = nil
          end

          local active_player = AD_vehicle.get_vehicle_active_player and AD_vehicle.get_vehicle_active_player(leader_veh)
          local has_player = (active_player ~= nil)
          leader_state.has_player_driver = has_player

          local is_mod_controlled = (
            (leader_state.path and #leader_state.path > 0)
            or (leader_state.goal ~= nil)
            or (leader_state.path_request ~= nil)
            or (leader_state.is_awaiting_engine_path == true)
            or (leader_state.is_awaiting_extension_path == true)
            or (leader_state.is_awaiting_queue == true)
            or (leader_state.status == "waiting_path")
            or (leader_state.is_patrol == true)
            or (leader_state.follow ~= nil)
            or (leader_state.follow_vehicle_id ~= nil)
            or (leader_state.drive_mode == "convoy" or leader_state.convoy_id ~= nil)
            or (leader_state.is_moving == true)
            or (math.abs(leader_veh.speed or 0) > 0.001)
            or (leader_veh.type == "spider-vehicle" and (leader_veh.autopilot_destination ~= nil or (leader_veh.autopilot_destinations and #leader_veh.autopilot_destinations > 0)))
          )
          local is_leader_active = has_player or is_mod_controlled

          local bound_count = 0
          for _, sv in ipairs(selected_vehicles) do
            local state = sv.state
            local vehicle = sv.vehicle
            if state and vehicle and vehicle.valid and vehicle ~= leader_veh then
              check_helicopter_takeoff(vehicle, state)
              if AD_vehicle and AD_vehicle.clear_vehicle_orders then
                AD_vehicle.clear_vehicle_orders(state, {brake = false})
              end
              if AD_vehicle and AD_vehicle.reset_vehicle then
                state = AD_vehicle.reset_vehicle(state) or state
              end
              state.follow_vehicle_id = leader_id
              state.follow_type = "vehicle"
              state.drive_mode = "follow_vehicle"
              state.escort_active_move = true
              leader_state.escort_followers[state.id] = true

              if is_leader_active then
                if AD_sensors and AD_sensors.follow and AD_sensors.follow.check_follow then
                  AD_sensors.follow.check_follow(state)
                end
              else
                if AD_vehicle and AD_vehicle.brake then
                  AD_vehicle.brake(state)
                end
              end

              if AD_gui and AD_gui.update_guis then
                AD_gui.update_guis(state)
              end
              bound_count = bound_count + 1
            end
          end

          if AD_vehicle and AD_vehicle.update_escort_lines and player and player.valid then
            AD_vehicle.update_escort_lines(player)
          end
        end

        AD.entered_function("leave")
        return
      end

      
      local clicked_self = false
      local follow_pos = nil
      if not is_strategic_chart and not is_loop and is_click and not player_veh and p_char and p_char.valid and p_char.surface == event.surface then
        if common_player and common_player.ensure_player_proxy then
          common_player.ensure_player_proxy(p)
        end
        local proxy = (p_data and p_data.follow_proxy and p_data.follow_proxy.valid and p_data.follow_proxy)
        if not proxy and event.surface and event.surface.valid then
          local hit_proxies = event.surface.find_entities_filtered{
            position = target,
            name = AD.player_proxy_name,
            force = player and player.force
          }
          if hit_proxies and hit_proxies[1] and hit_proxies[1].valid then
            proxy = hit_proxies[1]
          end
        end

        if proxy and proxy.valid and is_point_in_selection_box(target, proxy) then
          clicked_self = true
          follow_pos = p_char.position
        elseif event.entities then
          for _, ent in ipairs(event.entities) do
            if ent and ent.valid and ent.name == AD.player_proxy_name and is_point_in_selection_box(target, ent) then
              clicked_self = true
              follow_pos = p_char.position
              break
            end
          end
        end
      end

      if clicked_self and follow_pos then
        
        local all_already_following = true
        local eligible_count = 0
        for _, sv in ipairs(selected_vehicles) do
          if sv.vehicle ~= (p_char and p_char.vehicle) then
            eligible_count = eligible_count + 1
            if not sv.state or sv.state.follow ~= p then
              all_already_following = false
            end
          end
        end

        if eligible_count > 0 and all_already_following then
          
          for _, sv in ipairs(selected_vehicles) do
            local state = sv.state
            if state then
              if AD_vehicle and AD_vehicle.clear_vehicle_orders then
                AD_vehicle.clear_vehicle_orders(state, {brake = true, clear_whole_convoy = true})
              else
                state.follow = nil
                state.drive_mode = nil
              end
              if AD_gui and AD_gui.update_guis then
                AD_gui.update_guis(state)
              end
            end
          end
          if AD_vehicle and AD_vehicle.update_escort_lines and player and player.valid then
            AD_vehicle.update_escort_lines(player)
          end
        else
          
          local cand_ids = {}
          for _, sv in ipairs(selected_vehicles) do
            local vehicle = sv.vehicle
            if vehicle and vehicle.valid and vehicle ~= (p_char and p_char.vehicle) then
              table.insert(cand_ids, vehicle.unit_number)
            end
          end

          if AD_sensors and AD_sensors.follow and AD_sensors.follow.would_exceed_escort_limit
             and AD_sensors.follow.would_exceed_escort_limit(p, nil, cand_ids) then
            if player and player.valid then
              player.create_local_flying_text{
                text = {"AUTODRIVE-messages.escort-limit-exceeded", AD_sensors.follow.MAX_ESCORT_VEHICLES or 20},
                position = follow_pos or player.position,
                color = {r = 1, g = 0.25, b = 0.25}
              }
              player.play_sound{path = "utility/cannot_build"}
            end
            AD.entered_function("leave")
            return
          end

          if p_data then
            if p_data.trail_renderings then
              for _, r in ipairs(p_data.trail_renderings) do
                if r and r.valid then r.destroy() end
              end
              p_data.trail_renderings = nil
            end
          end

          for _, sv in ipairs(selected_vehicles) do
            local state = sv.state
            local vehicle = sv.vehicle
            if state and vehicle and vehicle.valid and vehicle ~= (p_char and p_char.vehicle) then
              check_helicopter_takeoff(vehicle, state)
              if AD_vehicle and AD_vehicle.clear_vehicle_orders then
                AD_vehicle.clear_vehicle_orders(state, {brake = false, clear_whole_convoy = true})
              end
              state.follow = p
              state.drive_mode = "follow_player"
              if AD_vehicle and AD_vehicle.reset_vehicle then
                state = AD_vehicle.reset_vehicle(state) or state
              end
              if AD_vehicle and AD_vehicle.reset_color then
                AD_vehicle.reset_color(vehicle)
              end
              if AD_sensors and AD_sensors.follow and AD_sensors.follow.check_follow then
                AD_sensors.follow.check_follow(state)
              end
              if AD_gui and AD_gui.update_guis then
                AD_gui.update_guis(state)
              end
            end
          end
          if AD_vehicle and AD_vehicle.update_escort_lines and player and player.valid then
            AD_vehicle.update_escort_lines(player)
          end
        end

        AD.entered_function("leave")
        return
      end

      

      
      local any_in_patrol = false
      local patrol_can_continue = false
      local PATROL_CHAIN_TIMEOUT = 600 

      for _, sv in ipairs(selected_vehicles) do
        local vst = sv.state
        if vst then
          local cdata = vst.convoy_id and mod.active_convoys and mod.active_convoys[vst.convoy_id]
          local is_pat = vst.is_patrol or (cdata and not cdata.is_follow_convoy and cdata.is_patrol)
          if is_pat then
            any_in_patrol = true
            local is_fin = (cdata and (cdata.patrol_finalized or cdata.patrol_remote_released)) or vst.patrol_finalized or vst.patrol_remote_released
            local last_click = (cdata and cdata.last_patrol_click_tick) or vst.last_patrol_click_tick or 0
            if not is_fin and ((game.tick - last_click) <= PATROL_CHAIN_TIMEOUT) then
              patrol_can_continue = true
            end
            break
          end
        end
      end

      
      local any_in_queue = false
      local has_ordinary_order = false

      for _, sv in ipairs(selected_vehicles) do
        local vst = sv.state
        if vst then
          local cdata = vst.convoy_id and mod.active_convoys and mod.active_convoys[vst.convoy_id]
          local is_q = vst.is_queue_order or (cdata and not cdata.is_follow_convoy and cdata.is_queue_order)
          local is_pat = vst.is_patrol or (cdata and not cdata.is_follow_convoy and cdata.is_patrol)
          local is_follow = vst.follow or (cdata and cdata.is_follow_convoy)
          local is_driving_now = (vst.is_driving and not vst.arrived) or (vst.path and #vst.path > 0) or (vst.pending_extensions and #vst.pending_extensions > 0) or vst.is_awaiting_engine_path or vst.is_awaiting_queue
          local is_active = (cdata and not cdata.is_follow_convoy and (cdata.status ~= "waiting_master_path" or cdata.master_path or (cdata.order_queue and #cdata.order_queue > 0)))
                         or is_driving_now

          if is_active and not is_pat and not is_follow then
            if is_q then
              any_in_queue = true
            else
              has_ordinary_order = true
            end
          end
        end
      end

      
      
      
      
      
      
      
      local is_queued = false
      if is_loop then
        is_queued = any_in_patrol and patrol_can_continue
      elseif is_shift then
        is_queued = (any_in_queue or has_ordinary_order) and not any_in_patrol
      end

      
      
      
      
      
      local family_groups = {
        ground = {},
        water = {},
        spider = {},
        flying = {},
      }
      local ordered_families = { "ground", "water", "spider", "flying" }

      for _, sv in ipairs(selected_vehicles) do
        local v_ent = sv.vehicle
        local is_spider = (v_ent and v_ent.valid and v_ent.type == "spider-vehicle") or (sv.state and sv.state.is_spider)
        local mtype = (not is_spider) and AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(v_ent) or "ground"

        if is_spider then
          table.insert(family_groups.spider, sv)
        elseif mtype == "water" then
          table.insert(family_groups.water, sv)
        elseif mtype == "flying" then
          table.insert(family_groups.flying, sv)
        else
          table.insert(family_groups.ground, sv)
        end
      end

      local convoy_min_vehicles = settings.global["autodrive-convoy-min-vehicles"] and settings.global["autodrive-convoy-min-vehicles"].value or 2

      
      if is_queued then
        for _, fam_name in ipairs(ordered_families) do
          local fam_vehicles = family_groups[fam_name]
          if #fam_vehicles > 0 then
            local allow_spiders = settings.global["autodrive-convoy-enable-spidertrons"] and settings.global["autodrive-convoy-enable-spidertrons"].value
            local allow_aircraft = settings.global["autodrive-convoy-enable-aircraft"] and settings.global["autodrive-convoy-enable-aircraft"].value
            local is_convoy_eligible = not ((fam_name == "spider" and not allow_spiders) or (fam_name == "flying" and not allow_aircraft))
            local active_convoy_id = nil
            if is_convoy_eligible then
              for _, sv in ipairs(fam_vehicles) do
                if sv.state and sv.state.drive_mode == "convoy" and sv.state.convoy_id and mod.active_convoys and mod.active_convoys[sv.state.convoy_id] then
                  local cdata = mod.active_convoys[sv.state.convoy_id]
                  if not cdata.is_follow_convoy and (is_loop or not cdata.is_patrol) then
                    active_convoy_id = sv.state.convoy_id
                    break
                  end
                end
              end
            end

            for _, sv in ipairs(fam_vehicles) do
              check_helicopter_takeoff(sv.vehicle, sv.state)
              if sv.state and (sv.state.follow or sv.state.follow_vehicle_id) then
                if sv.state.follow_vehicle_id and mod.vehicles then
                  local l_state = mod.vehicles[sv.state.follow_vehicle_id]
                  if l_state and l_state.escort_followers then
                    l_state.escort_followers[sv.state.id] = nil
                  end
                end
                sv.state.follow_vehicle_id = nil
                sv.state.follow_type = nil
                sv.state.follow = nil
                sv.state.follow_order = nil
                if sv.state.drive_mode == "follow_player" or sv.state.drive_mode == "follow_vehicle" then
                  sv.state.drive_mode = nil
                elseif sv.state.drive_mode == "convoy" and sv.state.convoy_id and mod.active_convoys and mod.active_convoys[sv.state.convoy_id] and mod.active_convoys[sv.state.convoy_id].is_follow_convoy then
                  sv.state.drive_mode = nil
                  sv.state.convoy_id = nil
                end
              end
            end

            if active_convoy_id then
              AD_driving.convoy.append_order_to_convoy(active_convoy_id, target, event, p, player, chunk_exists, chunk_pos, s, x, y, is_loop)
            elseif is_convoy_eligible and #fam_vehicles >= convoy_min_vehicles and AD_driving and AD_driving.convoy and AD_driving.convoy.init_convoy then
              
              local cx, cy = 0, 0
              local count = 0
              local cur_cx, cur_cy = 0, 0
              local cur_cnt = 0
              for _, sv in ipairs(fam_vehicles) do
                local is_moving = sv.state and sv.state.is_driving and not sv.state.arrived
                local g = is_moving and (sv.state.last_target_goal or sv.state.goal)
                if g then
                  cx = cx + g.x
                  cy = cy + g.y
                  count = count + 1
                end
                if sv.vehicle and sv.vehicle.valid then
                  cur_cx = cur_cx + sv.vehicle.position.x
                  cur_cy = cur_cy + sv.vehicle.position.y
                  cur_cnt = cur_cnt + 1
                end
              end
              local point1 = (count > 0) and { x = cx / count, y = cy / count } or nil
              local cur_center = (cur_cnt > 0) and { x = cur_cx / cur_cnt, y = cur_cy / cur_cnt } or nil
              local dist_to_p1 = (point1 and cur_center) and math.sqrt((point1.x - cur_center.x)^2 + (point1.y - cur_center.y)^2) or 0

              local convoy_started = nil
              if point1 and dist_to_p1 >= 15.0 then
                local new_convoy_id = AD_driving.convoy.init_convoy(
                  fam_vehicles, point1, event, p, player, chunk_exists, chunk_pos, s, x, y, true, true
                )
                if new_convoy_id then
                  convoy_started = true
                  AD_driving.convoy.append_order_to_convoy(new_convoy_id, target, event, p, player, chunk_exists, chunk_pos, s, x, y, is_loop)
                end
              else
                convoy_started = AD_driving.convoy.init_convoy(
                  fam_vehicles, target, event, p, player, chunk_exists, chunk_pos, s, x, y, true, is_shift
                )
              end

              if not convoy_started then
                
                for _, sv in ipairs(fam_vehicles) do
                  local v_ent = sv.vehicle
                  local v_st = sv.state
                  if v_st and v_ent and v_ent.valid then
                    local v_target = target
                    local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(v_ent) or "ground"
                    if mtype == "water" and Validator and Validator.find_nearest_shore_water_pos and not Validator.is_water_tile(event.surface, target) then
                      v_target = Validator.find_nearest_shore_water_pos(event.surface, target, v_ent) or target
                    end
                    if AD_path and AD_path.append_order_to_vehicle then
                      AD_path.append_order_to_vehicle(v_st, v_ent, v_target, v_target, event.surface)
                    end
                  end
                end
              end
            else
              
              for _, sv in ipairs(fam_vehicles) do
                local v_ent = sv.vehicle
                local v_st = sv.state
                if v_st and v_ent and v_ent.valid then
                  local v_target = target
                  local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(v_ent) or "ground"
                  if mtype == "water" and Validator and Validator.find_nearest_shore_water_pos and not Validator.is_water_tile(event.surface, target) then
                    v_target = Validator.find_nearest_shore_water_pos(event.surface, target, v_ent) or target
                  end
                  if is_loop then
                    v_st.last_patrol_click_tick = game.tick
                    v_st.patrol_player_index = p
                    if AD_path and AD_path.add_loop_waypoint then
                      AD_path.add_loop_waypoint(v_st, v_ent, v_target, event.surface)
                    end
                  elseif not v_st.is_patrol and AD_path and AD_path.append_order_to_vehicle then
                    AD_path.append_order_to_vehicle(v_st, v_ent, v_target, v_target, event.surface)
                  end
                end
              end
            end
          end
        end
        if AD_vehicle and AD_vehicle.update_all_escort_lines then
          AD_vehicle.update_all_escort_lines()
        elseif AD_vehicle and AD_vehicle.update_escort_lines and player and player.valid then
          AD_vehicle.update_escort_lines(player)
        end
        AD.entered_function("leave")
        return
      end

      
      for _, sv in ipairs(selected_vehicles) do
        check_helicopter_takeoff(sv.vehicle, sv.state)
        if sv.state then
          sv.state.last_patrol_click_tick = is_loop and game.tick or nil
          sv.state.patrol_finalized = nil
          sv.state.patrol_remote_released = nil
          sv.state.reached_penultimate_waypoint = nil
          sv.state.patrol_player_index = is_loop and p or nil
          sv.state.is_queue_order = is_shift and true or nil
          sv.state.last_queue_click_tick = is_shift and game.tick or nil
          local is_water = (sv.mtype == "water") or (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(sv.vehicle) == "water")
          if is_water then
            sv.state.shore_departure_grace_until = game.tick + 60
            sv.state.water_order_tick = game.tick
            sv.state.water_stuck = nil
            sv.state.last_water_goal_check = nil
            sv.state.hot_aura_ticks = nil
            sv.state.aura_override_ticks = nil
            sv.state.rescue_ticks = nil
            sv.state.rescue_target = nil
            sv.state.stuck_points = 0
            sv.state.stuck_ticks = 0
            sv.state.unstick_attempts = 0
            sv.state.severe_stuck = nil
            sv.state.riding_state = nil
          end
          if AD_vehicle and AD_vehicle.clear_vehicle_orders then
            AD_vehicle.clear_vehicle_orders(sv.state, {brake = false, clear_whole_convoy = not is_loop})
          else
            sv.state.order_queue = nil
            sv.state.saved_main_goal = nil
            sv.state.is_rescue_routing = nil
            sv.state.pending_extensions = nil
            sv.state.is_awaiting_extension_path = nil
            if AD_path and AD_path.cleanup_wait_waypoints then
              AD_path.cleanup_wait_waypoints(sv.state)
            end
            sv.state.waypoint_wait_until_tick = nil
            sv.state.waypoint_waiting_pos = nil
            sv.state.is_patrol = is_loop and true or nil
            sv.state.patrol_spots = nil
            sv.state.loop_waypoints = nil
            sv.state.loop_index = nil
            sv.state.loop_cache = nil
            sv.state.loop_round = nil
            if sv.state.convoy_id and mod.active_convoys and mod.active_convoys[sv.state.convoy_id] then
              mod.active_convoys[sv.state.convoy_id] = nil
            end
          end
        end
      end

      
      local assign_fn = (common_player and common_player.assign_and_render_formation) or (AD_player and AD_player.assign_and_render_formation)

      for _, fam_name in ipairs(ordered_families) do
        local fam_vehicles = family_groups[fam_name]
        if #fam_vehicles > 0 then
          local use_convoy = false
          local allow_spiders = settings.global["autodrive-convoy-enable-spidertrons"] and settings.global["autodrive-convoy-enable-spidertrons"].value
          local allow_aircraft = settings.global["autodrive-convoy-enable-aircraft"] and settings.global["autodrive-convoy-enable-aircraft"].value
          local is_convoy_eligible = not ((fam_name == "spider" and not allow_spiders) or (fam_name == "flying" and not allow_aircraft))

          if is_convoy_eligible and #fam_vehicles >= convoy_min_vehicles then
            local cx, cy = 0, 0
            for _, sv in ipairs(fam_vehicles) do
              cx = cx + sv.vehicle.position.x
              cy = cy + sv.vehicle.position.y
            end
            cx = cx / #fam_vehicles
            local d = math.sqrt((target.x - cx)^2 + (target.y - cy)^2)
            local convoy_min_dist = (is_shift or is_loop or is_queued) and 0 or (settings.global["autodrive-convoy-distance"] and settings.global["autodrive-convoy-distance"].value or 100)

            if d > convoy_min_dist and AD_driving and AD_driving.convoy and AD_driving.convoy.init_convoy then
              local convoy_started = AD_driving.convoy.init_convoy(
                fam_vehicles, target, event, p, player, chunk_exists, chunk_pos, s, x, y
              )
              if convoy_started then
                use_convoy = true
              end
            end
          end

          if not use_convoy and assign_fn then
            assign_fn(
              fam_vehicles, target, event, p, player, chunk_exists, chunk_pos, s, x, y
            )
          end
        end
      end

      if AD_vehicle and AD_vehicle.update_all_escort_lines then
        AD_vehicle.update_all_escort_lines()
      elseif AD_vehicle and AD_vehicle.update_escort_lines and player and player.valid then
        AD_vehicle.update_escort_lines(player)
      end
    end

    AD.entered_function("leave")
  end
end
