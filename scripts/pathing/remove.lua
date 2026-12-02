return function(common_path)
  
  common_path.remove_path = function(state, msg, options)

    if not state then
      return
    end
    state.last_passed_wpt = nil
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

      state.goal = nil

      state.manual_goal = nil
    end

    AD_vehicle.notify(state, msg)

  end

  
  common_path.remove_path_segment = function(state)
    local popped = nil
    if state.path and #state.path > 0 then
      popped = table.remove(state.path, 1)
      if popped then
        state.last_passed_wpt = popped
        if popped.node_id then
          state.trail_node_id = popped.node_id
        end
        local vid = state.id or (state.entity and state.entity.valid and state.entity.unit_number)
        if common_path.release_path_point then
          common_path.release_path_point(popped, vid)
        end
      end
    end

    if common_path.sync_path_renderings then
      common_path.sync_path_renderings(state)
    end

    return popped
  end
end
