


return function(driving)

  
  
  
  
  
  
  
  
  
  
  local function hold_and_wait(state)
    state.stuck_ticks = 0
    state.aura_override_ticks = nil
    state.riding_state = nil
    state.hot_aura_ticks = nil
    state.touch_push_ticks = nil
    if not state.is_spider then
      AD_vehicle.brake(state, {allow_other_direction = true})
    end
    return true
  end

  
  
  
  
  
  
  
  
  
  
  
  
  driving.check_wait_conditions = function(state, vehicle)
    
    local is_in_launch_queue = false
    if state.launch_group_id and mod.group_launches and mod.group_launches[state.launch_group_id] then
      local gdata = mod.group_launches[state.launch_group_id]
      local idx = state.launch_group_index or 1
      local cur = gdata.current_index or 1
      if gdata.sync_barrier or idx > cur or (idx == cur and (not state.path or #state.path == 0) and gdata.pending_dispatch == idx) then
        is_in_launch_queue = true
      end
    end

    
    local is_convoy_waiting = (state.drive_mode == "convoy" and (state.convoy_status == "waiting_master_path" or state.convoy_status == "waiting_launch_turn" or state.convoy_status == "waiting_departure"))

    
    local is_awaiting_path = state.path_request or state.is_awaiting_engine_path or state.is_awaiting_extension_path or state.is_awaiting_queue or (state.status == "waiting_path")

    if is_awaiting_path then
      
      if state.path_request and state.path_request_tick and (game.tick - state.path_request_tick > 600) then
        AD.writeDebug("Vehicle %s engine path request #%s hung for >600 ticks! Resetting and retrying rescue.",
                      {state.id, state.path_request})
        if mod.path_requests then
          mod.path_requests[state.path_request] = nil
        end
        if mod.path_request_modes then
          mod.path_request_modes[state.path_request] = nil
        end
        state.path_request = nil
        state.path_request_tick = nil
        state.is_awaiting_engine_path = nil
        state.is_awaiting_queue = nil
        if state.status == "waiting_path" then state.status = nil end
        if AD_path and AD_path.handle_path_failure_with_rescue then
          AD_path.handle_path_failure_with_rescue(state)
        end
        return true
      end

      
      local is_in_rescue = state.is_rescue_routing or (state.hot_aura_ticks and state.hot_aura_ticks > 0)
      if not is_in_rescue then
        hold_and_wait(state)
        if AD.is_debug then
          AD.entered_function(AD.EMPTY_TAB, "leave", "waiting for path_request")
        end
        return true
      end
    end

    
    if state.drive_mode == "convoy" and state.convoy_status == "waiting_departure" then
      if driving.convoy and driving.convoy.check_vehicle_departure then
        if not driving.convoy.check_vehicle_departure(state, vehicle) then
          hold_and_wait(state)
          if AD.is_debug then
            AD.entered_function(AD.EMPTY_TAB, "leave", "waiting for convoy departure timer/yield")
          end
          return true
        end
      end
    end

    
    if is_in_launch_queue or is_convoy_waiting then
      hold_and_wait(state)
      if AD.is_debug then
        AD.entered_function(AD.EMPTY_TAB, "leave", "waiting in launch/convoy queue")
      end
      return true
    end

    
    if state.repath_after_tick and state.repath_after_tick > game.tick then
      local is_hot_escape = (state.hot_aura_ticks and state.hot_aura_ticks > 0) or state.is_rescue_routing
      if not is_hot_escape then
        hold_and_wait(state)
        if AD.is_debug then
          AD.entered_function(AD.EMPTY_TAB, "leave", "waiting for repath_after_tick")
        end
        return true
      end
    end

    
    if state.waypoint_wait_until_tick and state.waypoint_wait_until_tick > game.tick then
      hold_and_wait(state)
      if vehicle and vehicle.valid then
        driving.master_hold_vehicle_stop(state, vehicle)
        if state.is_spider and AD_vehicle and AD_vehicle.sync_spider_autopilot then
          AD_vehicle.sync_spider_autopilot(state, vehicle)
        end
      end
      if AD.is_debug then
        AD.entered_function(AD.EMPTY_TAB, "leave", "waiting at waypoint")
      end
      return true
    elseif state.waypoint_wait_until_tick then
      state.waypoint_wait_until_tick = nil
      state.waypoint_waiting_pos = nil
      if state.drive_mode == "convoy" and state.convoy_id and mod.active_convoys and mod.active_convoys[state.convoy_id] then
        mod.active_convoys[state.convoy_id].waypoint_wait_until_tick = nil
      end
    end

    
    if state.initial_departure_delay then
      if state.initial_departure_delay > game.tick then
        hold_and_wait(state)
        if AD.is_debug then
          AD.entered_function(AD.EMPTY_TAB, "leave", "waiting for initial_departure_delay")
        end
        return true
      else
        state.initial_departure_delay = nil
      end
    end

    
    if AD_vehicle and AD_vehicle.is_helicopter_taking_off and AD_vehicle.is_helicopter_taking_off(state, vehicle) then
      hold_and_wait(state)
      if AD.is_debug then
        AD.entered_function(AD.EMPTY_TAB, "leave", "waiting for helicopter takeoff animation")
      end
      return true
    end

    
    if state.is_waiting_rescue then
      state.is_waiting_rescue = nil
      state.waiting_rescue_since = nil
    end

    return false
  end

end
