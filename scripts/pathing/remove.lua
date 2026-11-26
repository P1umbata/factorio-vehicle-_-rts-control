return function(common_path)
  
  common_path.remove_path = function(state, msg, options)
    AD.entered_function({state})

    AD.assert(state, "table")
    if not state then
      AD.entered_function(AD.EMPTY_TAB, "leave", "no state")
      return
    end
    state.last_passed_wpt = nil
    AD.assert(msg, {"table", "string"}, "removal message")
    msg = (type(msg) == "table") and msg or {msg}

    local brake = true
    if options and options.brake ~= nil then
      brake = options.brake
    end

    if AD_vehicle and AD_vehicle.clear_vehicle_orders then
      AD_vehicle.clear_vehicle_orders(state, {brake = brake})
    else
      if common_path.cancel_active_path_requests then
        common_path.cancel_active_path_requests(state)
      else
        common_path.remove_path_rendering(state)
        state.path = nil
        state.path_index = nil
      end

      if common_path.cleanup_wait_waypoints then
        common_path.cleanup_wait_waypoints(state)
      end
      state.loop_waypoints = nil
      state.waypoints_by_id = nil
      state.target_waypoint = nil
      state.target_waypoint_id = nil
      state.next_wpt_uid = nil
      state.waypoint_wait_until_tick = nil
      state.waypoint_waiting_pos = nil
      state.is_patrol = nil
      state.patrol_spots = nil
      state.patrol_full_path = nil
      state.cached_loop_path = nil
      state.patrol_cached_loop = nil
      state.in_patrol_approach = nil
      state.initial_start_spot = nil
      state.order_queue = nil
      state.saved_main_goal = nil
      state.is_rescue_routing = nil
      state.pending_extensions = nil
      state.is_awaiting_extension_path = nil
      state.patrol_tail_idx = nil
      state.last_patrol_buffer_tick = nil
      state.water_near_goal_since = nil

      AD.writeDebug("Removing state.goal!")
      state.goal = nil

      AD.writeDebug("Removing state.manual_goal!")
      state.manual_goal = nil
    end

    AD.writeDebug("Trying to print flying text!")
    AD_vehicle.notify(state, msg)

    AD.entered_function("leave")
  end

  
  common_path.remove_path_segment = function(state)
    AD.entered_function({state})

    AD.assert(state, "table")

    
    if common_path.remove_waypoint_rendering then
      common_path.remove_waypoint_rendering(state)
    end

    
    local popped = nil
    if state.path and #state.path > 0 then
      popped = table.remove(state.path, 1)
      if popped then
        state.last_passed_wpt = popped
        if popped.node_id then
          state.trail_node_id = popped.node_id
        end
      end
    end

    
    if common_path.sync_lead_segment then
      common_path.sync_lead_segment(state)
    end

    
    state.path_index = math.max(2, (state.path_index or 3) - 1)

    AD.entered_function("leave")
    return popped
  end
end
