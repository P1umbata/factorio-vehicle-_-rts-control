


return function(driving)

  
  
  
  
  
  
  
  
  
  
  
  driving.handle_pathless_vehicle = function(state, vehicle)
    
    if state.is_shadow_following then
      return
    end

    
    local is_delay_expired = not state.initial_departure_delay or state.initial_departure_delay <= game.tick
    local is_repath_expired = not state.repath_after_tick or state.repath_after_tick <= game.tick
    local is_follow = (state.drive_mode == "follow_player" or state.drive_mode == "follow_vehicle")
                   or (state.follow ~= nil or state.follow_vehicle_id ~= nil)

    
    local is_in_launch_queue = false
    if state.launch_group_id and mod.group_launches and mod.group_launches[state.launch_group_id] then
      local gdata = mod.group_launches[state.launch_group_id]
      local idx = state.launch_group_index or 1
      local cur = gdata.current_index or 1
      if idx > cur or (idx == cur and (not state.path or #state.path == 0) and gdata.pending_dispatch == idx) then
        is_in_launch_queue = true
      end
    end

    
    if is_in_launch_queue then
      if not state.is_spider then
        AD_vehicle.brake(state, {allow_other_direction = true})
      elseif vehicle and vehicle.valid and vehicle.autopilot_destination then
        vehicle.autopilot_destination = nil
      end
      if AD.is_debug then
        AD.entered_function(AD.EMPTY_TAB, "leave", "waiting for launch queue turn")
      end
      return
    end

    
    if state.drive_mode == "convoy" and (state.convoy_status == "waiting_master_path" or state.convoy_status == "waiting_launch_turn" or state.convoy_status == "waiting_entry_path" or state.convoy_status == "waiting_departure") then
      if not state.is_spider then
        AD_vehicle.brake(state, {allow_other_direction = true})
      end
      if AD.is_debug then
        AD.entered_function(AD.EMPTY_TAB, "leave", "convoy vehicle waiting for master path or launch turn")
      end
      return
    end

    
    local is_waypoint_waiting = (state.waypoint_wait_until_tick and state.waypoint_wait_until_tick > game.tick)
                             or (state.convoy_id and mod.active_convoys and mod.active_convoys[state.convoy_id] and mod.active_convoys[state.convoy_id].waypoint_wait_until_tick and mod.active_convoys[state.convoy_id].waypoint_wait_until_tick > game.tick)
    if not is_waypoint_waiting and state.is_spider and state.is_patrol and ((state.loop_waypoints and #state.loop_waypoints >= 2) or (state.patrol_spots and #state.patrol_spots >= 2)) then
      
      if not vehicle.autopilot_destination and (#vehicle.autopilot_destinations == 0) and not state.path_request and not state.is_awaiting_engine_path then
        if AD_path and AD_path.advance_loop_round then
          AD_path.advance_loop_round(state, vehicle, vehicle.surface)
          return
        end
      end
    end

    
    local is_no_path_waiting = state.no_path_until and state.no_path_until > game.tick
    if not is_follow and state.drive_mode ~= "convoy" and state.goal and not state.arrived and not state.path_request and not state.radial_pairs and not is_no_path_waiting and is_delay_expired and is_repath_expired then
      state.initial_departure_delay = nil
      state.repath_after_tick = nil
      state.radius = 0.5
      local bbox = AD_path and AD_path.master_get_expanded_bounding_box and AD_path.master_get_expanded_bounding_box(vehicle, state)
      AD_path.request_path(state, bbox)
      if AD.is_debug then
        AD.entered_function(AD.EMPTY_TAB, "leave", "re-requesting path")
      end
      return
    end

    if AD.is_debug then
      AD.entered_function(AD.EMPTY_TAB, "leave", "no path")
    end
  end

end
