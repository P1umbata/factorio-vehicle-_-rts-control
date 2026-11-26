return function(common_path)
  
  
  
  
  
  
  
  common_path.cancel_active_vehicle_path_requests = function(state)
    
    if not state then return end
    
    local vid = state.id or (state.entity and state.entity.valid and state.entity.unit_number)

    
    if state.path_request then
      
      if mod.path_requests then
        mod.path_requests[state.path_request] = nil
      end
      
      if mod.path_request_modes then
        mod.path_request_modes[state.path_request] = nil
      end
      
      if mod.path_request_generations then
        mod.path_request_generations[state.path_request] = nil
      end
      
      state.path_request = nil
    end

    
    if vid and mod.path_requests then
      for req_id, v_unit in pairs(mod.path_requests) do
        
        if v_unit == vid or tostring(v_unit) == tostring(vid) then
          mod.path_requests[req_id] = nil
          if mod.path_request_modes then
            mod.path_request_modes[req_id] = nil
          end
          if mod.path_request_generations then
            mod.path_request_generations[req_id] = nil
          end
        end
      end
    end

    
    if vid and mod.path_extension_requests then
      for req_id, data in pairs(mod.path_extension_requests) do
        if data.vehicle_id == vid or tostring(data.vehicle_id) == tostring(vid) then
          mod.path_extension_requests[req_id] = nil
        end
      end
    end

    
    if vid and mod.convoy_entry_requests then
      for req_id, data in pairs(mod.convoy_entry_requests) do
        if data.vehicle_id == vid then
          mod.convoy_entry_requests[req_id] = nil
        end
      end
    end

    
    if vid and mod.convoy_exit_requests then
      for req_id, data in pairs(mod.convoy_exit_requests) do
        if data.vehicle_id == vid then
          mod.convoy_exit_requests[req_id] = nil
        end
      end
    end

    
    if state.convoy_id then
      if mod.convoy_trunk_requests then
        for req_id, cid in pairs(mod.convoy_trunk_requests) do
          if cid == state.convoy_id then
            mod.convoy_trunk_requests[req_id] = nil
          end
        end
      end
      
      if mod.convoy_extension_requests then
        for req_id, data in pairs(mod.convoy_extension_requests) do
          if data.convoy_id == state.convoy_id then
            mod.convoy_extension_requests[req_id] = nil
          end
        end
      end
      
      if common_path.cancel_queued_engine_request then
        common_path.cancel_queued_engine_request(state.convoy_id)
      end
    end

    
    if vid and common_path.cancel_queued_engine_request then
      common_path.cancel_queued_engine_request(vid)
    end

    
    state.is_awaiting_engine_path = nil
    state.is_awaiting_queue = nil
    
    if state.status == "waiting_path" then
      state.status = nil
    end
    
    state.is_awaiting_extension_path = nil
    state.pending_extensions = nil
  end

  
  common_path.cancel_active_path_requests = common_path.cancel_active_vehicle_path_requests

  
  
  
  
  
  local function finalize_group_launch(gid, gdata)
    if not gdata then return end
    if gdata.sync_barrier and gdata.queue and #gdata.queue > 0 then
      local all_direct = true
      for _, item in ipairs(gdata.queue) do
        local vst = (item.state and item.state.id and mod.vehicles and mod.vehicles[item.state.id]) or item.state
        if not (vst and vst.path and #vst.path <= 2 and #vst.path > 0) then
          all_direct = false
          break
        end
      end

      if not all_direct then
        local step_ticks = 6
        for _, item in ipairs(gdata.queue) do
          local vst = (item.state and item.state.id and mod.vehicles and mod.vehicles[item.state.id]) or item.state
          local wave = item.wave_idx or (vst and vst.wave_index) or 1
          if vst and wave > 1 then
            vst.initial_departure_delay = game.tick + (wave - 1) * step_ticks
          end
        end
      end
      gdata.sync_barrier = nil
    end
    mod.group_launches[gid] = nil
  end

  
  
  
  
  
  
  
  common_path.advance_group_launch_queue = function(state)
    
    local gid = state and state.launch_group_id
    
    if not (gid and mod.group_launches and mod.group_launches[gid]) then return end
    
    if state.launch_group_advanced then return end
    state.launch_group_advanced = true

    local gdata = mod.group_launches[gid]
    
    local next_idx = (state.launch_group_index or gdata.current_index or 1) + 1
    if next_idx <= (gdata.current_index or 1) then
      next_idx = (gdata.current_index or 1) + 1
    end
    gdata.current_index = next_idx

    
    local next_item = gdata.queue and gdata.queue[next_idx]
    if next_item then
      
      gdata.pending_dispatch = next_idx
      gdata.next_launch_tick = game.tick + 1

      
      if not (mod.enable_optional_events and mod.enable_optional_events.on_tick) then
        if AD_events and AD_events.helper and AD_events.helper.enable_optional_events then
          AD_events.helper.enable_optional_events({"on_tick"})
        end
      end
    else
      
      finalize_group_launch(gid, gdata)
    end
  end

  
  
  
  
  common_path.process_group_launches = function()
    
    if not (mod.group_launches and next(mod.group_launches)) then return end

    
    for gid, gdata in pairs(mod.group_launches) do
      
      if gdata.pending_dispatch and game.tick >= (gdata.next_launch_tick or 0) then
        local dispatched = false
        
        while gdata.pending_dispatch and not dispatched do
          local next_idx = gdata.pending_dispatch
          local next_item = gdata.queue and gdata.queue[next_idx]
          
          if not next_item then
            finalize_group_launch(gid, gdata)
            break
          end

          
          local next_state = (next_item.state and next_item.state.id and mod.vehicles and mod.vehicles[next_item.state.id]) or next_item.state
          next_item.state = next_state
          
          if next_state and next_state.entity and next_state.entity.valid and next_state.goal then
            
            if next_state.launch_group_id ~= gid then
              finalize_group_launch(gid, gdata)
              break
            end
            
            gdata.pending_dispatch = nil
            gdata.next_launch_tick = nil
            dispatched = true
            AD.writeDebug("Advancing group launch queue %s: dispatching vehicle %s (idx %s/%s, wave %s)",
                          {gid, next_state.id, next_idx, #gdata.queue, next_state.wave_index or 1})
            
            local bbox = next_state.entity and common_path.master_get_expanded_bounding_box(next_state.entity, next_state)
            
            common_path.request_path(next_state, bbox)
          else
            
            next_idx = next_idx + 1
            gdata.current_index = next_idx
            if next_idx > #gdata.queue then
              finalize_group_launch(gid, gdata)
              break
            else
              gdata.pending_dispatch = next_idx
            end
          end
        end
      end
    end
  end

  
  
  
  
  
  
  
  
  
  
  
  common_path.try_next_escape_candidate = function(state, vehicle)
    if not (state and vehicle and vehicle.valid) then return false end
    
    local goal = (state.drive_mode == "convoy" and state.convoy_slot) or state.saved_main_goal or state.goal
    if not goal then return false end
    
    state.saved_main_goal = goal

    
    if common_path.find_accessible_departure_point then
      local dep_pt = common_path.find_accessible_departure_point(vehicle, state, goal)
      if dep_pt then
        
        state.current_candidate_start = dep_pt
        AD.writeDebug("Reachable departure candidate point found at {%s, %s}! Requesting path via master function.",
                      {dep_pt.x, dep_pt.y})
        
        local bbox = common_path.master_get_expanded_bounding_box and common_path.master_get_expanded_bounding_box(vehicle, state)
        common_path.request_path(state, bbox)
        return true
      end
    end

    
    state.current_candidate_start = nil
    return false
  end

  
  
  
  
  
  
  
  common_path.handle_path_failure_with_rescue = function(state)
    AD.entered_function({state})
    AD.writeDebugNewBlock("Path could not be found!")

    
    state.path = nil
    state.path_request = nil
    state.riding_state = nil
    
    common_path.remove_path_rendering(state)

    local vehicle = state and state.entity
    
    if not (vehicle and vehicle.valid) then
      state.path_failure_retries = nil
      state.escape_points = nil
      state.escape_point_idx = nil
      state.current_candidate_start = nil
      
      common_path.advance_group_launch_queue(state)
      state = AD_vehicle.reset_vehicle(state)
      AD.entered_function("leave", "vehicle invalid, reset")
      return
    end

    
    local gid = state.launch_group_id
    local gdata = gid and mod.group_launches and mod.group_launches[gid]
    if gdata and gdata.reserve_slots and #gdata.reserve_slots > 0 then
      
      local next_reserve_slot = table.remove(gdata.reserve_slots, 1)
      if next_reserve_slot then
        AD.writeDebug("Path failed for vehicle %s. Retrying with group reserve slot at {%s, %s}!",
                      {state.id, next_reserve_slot.x, next_reserve_slot.y})
        
        state.goal = next_reserve_slot
        state.last_target_goal = next_reserve_slot
        
        common_path.render_target(state)
        
        local bbox = vehicle and common_path.master_get_expanded_bounding_box(vehicle, state)
        common_path.request_path(state, bbox)
        AD.entered_function("leave", "retrying with reserve slot from group pool")
        return
      end
    end

    
    local main_goal = (state.drive_mode == "convoy" and state.convoy_slot) or state.saved_main_goal or state.goal
    if not main_goal then
      common_path.advance_group_launch_queue(state)
      AD.entered_function("leave", "no goal to repath")
      return
    end
    state.saved_main_goal = main_goal

    
    if not state.radial_pairs then
      
      local dep_points = common_path.find_accessible_departure_points and
                         common_path.find_accessible_departure_points(vehicle, state, main_goal) or {}
      
      local arr_points = common_path.find_accessible_arrival_points and
                         common_path.find_accessible_arrival_points(vehicle, state, main_goal) or {}

      
      local starts = {}
      table.insert(starts, { x = vehicle.position.x, y = vehicle.position.y, is_original = true })
      for _, dp in ipairs(dep_points) do
        table.insert(starts, {
          x = dp.x,
          y = dp.y,
          is_original = false,
          has_close_obstacle = dp.has_close_obstacle,
          nudge_vec = dp.nudge_vec,
        })
      end

      
      local goals = {}
      table.insert(goals, { x = main_goal.x, y = main_goal.y, is_original = true })
      for _, ap in ipairs(arr_points) do
        table.insert(goals, { x = ap.x, y = ap.y, is_original = false })
      end

      
      local pairs_list = {}
      for _, s_pt in ipairs(starts) do
        for _, g_pt in ipairs(goals) do
          
          if not (s_pt.is_original and g_pt.is_original) then
            local dx = g_pt.x - s_pt.x
            local dy = g_pt.y - s_pt.y
            local dist_sq = dx * dx + dy * dy
            
            local double_penalty = (not s_pt.is_original and not g_pt.is_original) and 10000 or 0
            table.insert(pairs_list, {
              start = s_pt.is_original and nil or {
                x = s_pt.x,
                y = s_pt.y,
                has_close_obstacle = s_pt.has_close_obstacle,
                nudge_vec = s_pt.nudge_vec,
              },
              goal = g_pt.is_original and nil or { x = g_pt.x, y = g_pt.y },
              score = dist_sq + double_penalty,
            })
          end
        end
      end

      
      table.sort(pairs_list, function(a, b)
        return a.score < b.score
      end)

      
      state.radial_pairs = pairs_list
    end

    
    if state.radial_pairs and #state.radial_pairs > 0 then
      
      local next_pair = table.remove(state.radial_pairs, 1)
      state.radial_dep_point = next_pair.start
      state.radial_arr_point = next_pair.goal
      state.current_candidate_start = next_pair.start
      state.path_failure_retries = 0

      AD.writeDebug("Cascading radial pairwise retry for vehicle %s: start=%s, goal=%s (remaining pairs: %s)",
                    {state.id, next_pair.start and (next_pair.start.x .. "," .. next_pair.start.y) or "original",
                     next_pair.goal and (next_pair.goal.x .. "," .. next_pair.goal.y) or "original",
                     #state.radial_pairs})

      
      local bbox = vehicle and common_path.master_get_expanded_bounding_box and common_path.master_get_expanded_bounding_box(vehicle, state)
      common_path.request_path(state, bbox)
      AD.entered_function("leave", "dispatched next radial pair")
      return
    end

    
    state.radial_pairs = nil
    state.path_cascade_stage = nil
    state.radial_dep_point = nil
    state.radial_arr_point = nil
    state.departure_nudge_ticks = nil
    state.departure_nudge_vec = nil
    state.departure_nudge_step = nil
    state.escape_points = nil
    state.escape_point_idx = nil
    state.current_candidate_start = nil

    
    
    
    local is_spider_flying = AD_vehicle and (
      (AD_vehicle.is_flying_or_spider and AD_vehicle.is_flying_or_spider(vehicle)) or
      (vehicle and vehicle.valid and vehicle.type == "spider-vehicle")
    )
    
    local is_in_haz = not is_spider_flying and (AD_vehicle and AD_vehicle.is_in_hazard and AD_vehicle.is_in_hazard(vehicle, state))
    
    local is_severe = (state and state.stuck_level and state.stuck_level >= 380)
    local is_hot = is_in_haz or is_severe

    
    if is_hot then
      
      if not (AD_vehicle and AD_vehicle.can_start_rescue and AD_vehicle.can_start_rescue(vehicle, state)) then
        
        state.repath_after_tick = game.tick + 2
        AD.writeDebug("Hot rescue budget limit reached for vehicle %s. Retrying in 2 ticks.", {state.id})
        common_path.advance_group_launch_queue(state)
        AD.entered_function("leave", "hot rescue budget limit, retry in 2 ticks")
        return
      end
      
      state.is_rescue_active = true
      state.is_waiting_rescue = nil
      state.saved_main_goal = main_goal

      
      local rescue_pt, method = AD_vehicle and AD_vehicle.find_clear_rescue_point and AD_vehicle.find_clear_rescue_point(vehicle, state)
      if rescue_pt and common_path then
        
        state.is_rescue_routing = true
        state.rescue_routing_start_tick = game.tick
        state.goal = rescue_pt
        state.last_target_goal = rescue_pt
        state.stuck_ticks = 60
        state.rescue_target = nil
        state.rescue_ticks = nil
        state.stuck_monitoring_until = game.tick + 180
        state.repath_after_tick = nil
        state.riding_state = nil
        state.aura_override_ticks = nil

        common_path.render_target(state)
        
        if common_path.start_driving_path then
          common_path.start_driving_path(state, vehicle, { { position = rescue_pt } })
        end

        
        if AD_vehicle and AD_vehicle.apply_vehicle_separation_aura then
          AD_vehicle.apply_vehicle_separation_aura(state)
        end
        AD.writeDebug("Hot rescue for vehicle %s: routed to rescue waypoint at {%s, %s}.",
                      {state.id, rescue_pt.x, rescue_pt.y})
        AD.entered_function("leave", "hot rescue routed to clear rescue waypoint")
        return
      end

      
      state.goal = main_goal
      state.is_rescue_routing = true
      state.rescue_routing_start_tick = game.tick
      state.touch_push_ticks = 60
      if is_severe then
        state.hot_aura_ticks = 60
        state.stuck_ticks = 60
      end
      state.path_failure_retries = (state.path_failure_retries or 0) + 1
      state.repath_after_tick = game.tick + 60
      state.stuck_monitoring_until = game.tick + 180

      
      if AD_vehicle and AD_vehicle.apply_vehicle_separation_aura then
        AD_vehicle.apply_vehicle_separation_aura(state)
      end
      AD.writeDebug("Hot rescue for vehicle %s: persistent aura rescue push active.", {state.id})
      AD.entered_function("leave", "hot rescue aura push active")
      return
    end

    
    state.saved_main_goal = nil
    state.path_cascade_stage = nil
    state.radial_dep_point = nil
    state.radial_arr_point = nil
    state.departure_nudge_ticks = nil
    state.departure_nudge_vec = nil
    state.departure_nudge_step = nil
    state.escape_points = nil
    state.escape_point_idx = nil
    state.current_candidate_start = nil
    state.is_rescue_routing = nil
    state.rescue_routing_start_tick = nil
    state.is_rescue_active = nil
    state.path_failure_retries = nil
    
    state.goal = nil
    state.last_target_goal = nil
    state.active_destination = nil
    state.arrived = nil
    state.path = nil
    state.path_request = nil
    state.path_request_tick = nil
    state.is_awaiting_engine_path = nil
    state.is_awaiting_queue = nil
    state.repath_after_tick = nil
    if state.status == "waiting_path" then
      state.status = nil
    end

    
    if AD_vehicle and AD_vehicle.finish_rescue then
      AD_vehicle.finish_rescue(vehicle, state)
    end
    
    state.no_path_until = game.tick + 180
    
    common_path.remove_path_rendering(state)

    
    if not state.is_spider then
      AD_vehicle.brake(state)
    
    else
      if AD_vehicle and AD_vehicle.clear_autopilot_destinations then
        AD_vehicle.clear_autopilot_destinations(state)
      end
      if vehicle and vehicle.valid and vehicle.stop_spider then
        vehicle.stop_spider()
      end
    end

    
    if AD_sensors and AD_sensors.thought and AD_sensors.thought.request_state then
      AD_sensors.thought.request_state(state, "no_path", 120)
    end

    
    if AD_vehicle and AD_vehicle.show_floating_text then
      AD_vehicle.show_floating_text(vehicle, {"AUTODRIVE-messages.no-path"}, { r = 1.0, g = 0.25, b = 0.25 })
    end

    
    AD_vehicle.notify(state, {"AUTODRIVE-messages.no-path"})
    
    common_path.advance_group_launch_queue(state)
    AD.entered_function("leave", "all radial pairs failed, destination unreachable, goal cleared, vehicle stopped")
  end

  
  common_path.handle_path_failure = common_path.handle_path_failure_with_rescue
end
