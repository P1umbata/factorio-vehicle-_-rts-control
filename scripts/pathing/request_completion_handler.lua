return function(common_path)

  
  
  
  common_path.handle_completed_standard_path = function(event_data, state, vehicle)
    AD.entered_function({event_data, state, vehicle})

    if event_data.try_again_later then
      AD.entered_function(AD.EMPTY_TAB, "leave", "try_again_later")
      return nil, "try_again_later"
    end

    if event_data.path and #event_data.path > 0 then
      local compacted = common_path.extract_and_compact_path(event_data.path, vehicle)
      AD.entered_function("leave")
      return compacted, "success"
    else
      AD.entered_function(AD.EMPTY_TAB, "leave", "no_path")
      return nil, "no_path"
    end
  end

  common_path.request_path_finished_standard = common_path.handle_completed_standard_path

  
  
  
  common_path.handle_completed_path_request = function(event_data)
    AD.entered_function({event_data})

    local id = event_data.id
    if not (mod.path_requests and mod.path_requests[id]) then
      AD.entered_function(AD.EMPTY_TAB, "leave", "not our path")
      return
    end

    local v = mod.path_requests[id]
    local state = mod.vehicles and mod.vehicles[v]
    local vehicle = state and state.entity

    if not (vehicle and vehicle.valid) then
      if state then
        AD_vehicle.remove_vehicle(state)
      end
      AD.entered_function(AD.EMPTY_TAB, "leave", "invalid vehicle")
      return
    end

    local req_gen = mod.path_request_generations and mod.path_request_generations[id]
    local is_stale = (req_gen and state.order_generation and req_gen ~= state.order_generation)
                  or (state.path_request and state.path_request ~= id)

    if is_stale then
      AD.writeDebug("Discarding stale completed path request #%s for vehicle %s (req_gen %s vs state gen %s)",
                    {id, v, req_gen, state.order_generation})
      mod.path_requests[id] = nil
      if mod.path_request_modes then mod.path_request_modes[id] = nil end
      if mod.path_request_generations then mod.path_request_generations[id] = nil end
      AD.entered_function(AD.EMPTY_TAB, "leave", "stale path discarded")
      return
    end

    local mode = mod.path_request_modes and mod.path_request_modes[id] or "standard"

    
    state.path_request = nil
    state.path_request_tick = nil
    state.is_awaiting_engine_path = nil
    state.is_awaiting_queue = nil
    if state.status == "waiting_path" then
      state.status = nil
    end
    mod.path_requests[id] = nil
    if mod.path_request_modes then
      mod.path_request_modes[id] = nil
    end
    if mod.path_request_generations then
      mod.path_request_generations[id] = nil
    end

    if not state.is_patrol then
      common_path.remove_path_rendering(state)
    end

    if event_data.try_again_later then
      state.clearance = nil
      state.repath_after_tick = game.tick + 20
      common_path.render_target(state)
      
      common_path.advance_group_launch_queue(state)
      AD.entered_function("leave", "try_again_later")
      return
    end

    
    if mode == "spider" then
      if event_data.path and #event_data.path > 0 then
        local path = common_path.extract_and_compact_path(event_data.path, vehicle)
        if not path or #path == 0 then
          path = {}
          for _, pt in ipairs(event_data.path) do
            if pt and pt.position then
              table.insert(path, { position = { x = pt.position.x, y = pt.position.y } })
            end
          end
        end

        AD.writeDebug("Spidertron water-avoidance path ready (%s points). Starting driving!", {#path})
        state.radial_pairs = nil
        state.saved_main_goal = nil
        if state.is_patrol and state.in_patrol_approach and path and #path > 1 then
          for k = 1, #path - 1 do
            path[k].is_patrol_approach = true
          end
        end
        common_path.start_driving_path(state, vehicle, path)

        if state.is_patrol then
          if state.path and #state.path > 0 then
            state.path[#state.path].is_loop_waypoint = true
            state.path[#state.path].waypoint_idx = state.loop_index or 1
            state.path[#state.path].waypoint_id = state.target_waypoint_id
          end
          if state.pending_extensions and #state.pending_extensions > 0 then
            if common_path.dispatch_next_path_extension then
              common_path.dispatch_next_path_extension(state, vehicle)
            end
          elseif state.patrol_finalized and common_path.replenish_patrol_buffer then
            common_path.replenish_patrol_buffer(state, vehicle)
          end
        else
          if common_path.dispatch_next_path_extension then
            common_path.dispatch_next_path_extension(state, vehicle)
          end
        end

        AD.entered_function("leave", "spider water bypass path approved")
        return
      else
        common_path.handle_path_failure(state)
        AD.entered_function("leave", "spider path failed")
        return
      end
    end

    
    if event_data.path and #event_data.path > 0 then
      local path, status = common_path.handle_completed_standard_path(event_data, state, vehicle)
      if path and #path > 0 then
        
        local dep_pt = state.radial_dep_point or state.current_candidate_start
        if dep_pt then
          if dep_pt.has_close_obstacle and dep_pt.nudge_vec then
            state.departure_nudge_ticks = 10
            state.departure_nudge_vec = dep_pt.nudge_vec
            state.departure_nudge_step = 0.025
          end
          table.insert(path, 1, { position = { x = dep_pt.x, y = dep_pt.y } })
          table.insert(path, 1, { position = { x = vehicle.position.x, y = vehicle.position.y } })
          state.radial_dep_point = nil
          state.current_candidate_start = nil
          state.escape_points = nil
          state.escape_point_idx = nil
        end

        
        if state.radial_arr_point then
          local final_goal = state.saved_main_goal or state.goal
          table.insert(path, { position = { x = state.radial_arr_point.x, y = state.radial_arr_point.y } })
          if final_goal and (final_goal.x ~= state.radial_arr_point.x or final_goal.y ~= state.radial_arr_point.y) then
            table.insert(path, { position = { x = final_goal.x, y = final_goal.y } })
          end
          state.radial_arr_point = nil
        end

        state.radial_pairs = nil
        state.saved_main_goal = nil
        state.path_cascade_stage = nil

        if state.water_shore_goal then
          table.insert(path, { position = { x = state.water_shore_goal.x, y = state.water_shore_goal.y } })
          state.water_shore_goal = nil
        end

        
        if state.last_path_ignored_vehicles and common_path.master_validate_direct_path then
          local ray_opts = { check_foreign_vehicles = true }
          local is_clear = common_path.master_validate_direct_path(path, vehicle, state, nil, nil, nil, ray_opts)
          if not is_clear then
            AD.writeDebug("Path obstructed for vehicle #%s! Retrying with vehicle collisions enabled.", {v})
            state.last_path_ignored_vehicles = nil
            state.disable_ignore_vehicles = true

            local ctx = common_path.get_pathing_context and common_path.get_pathing_context(state)
            if ctx then
              local req_id = common_path.master_request_engine_path(state, ctx, { ignore_vehicles = false })
              if req_id then
                AD.entered_function(AD.EMPTY_TAB, "leave", "retrying with vehicle collisions enabled")
                return
              end
            end
          end
        end
        state.last_path_ignored_vehicles = nil
        state.disable_ignore_vehicles = nil

        if state.is_patrol and state.in_patrol_approach and path and #path > 1 then
          for k = 1, #path - 1 do
            path[k].is_patrol_approach = true
          end
        end
        common_path.start_driving_path(state, vehicle, path)

        if state.is_patrol then
          if state.path and #state.path > 0 then
            state.path[#state.path].is_loop_waypoint = true
            state.path[#state.path].waypoint_idx = state.loop_index or 1
            state.path[#state.path].waypoint_id = state.target_waypoint_id
          end
          if state.pending_extensions and #state.pending_extensions > 0 then
            if common_path.dispatch_next_path_extension then
              common_path.dispatch_next_path_extension(state, vehicle)
            end
          elseif state.patrol_finalized and common_path.replenish_patrol_buffer then
            common_path.replenish_patrol_buffer(state, vehicle)
          end
        else
          if common_path.dispatch_next_path_extension then
            common_path.dispatch_next_path_extension(state, vehicle)
          end
        end

        AD.entered_function("leave", "standard engine path success")
        return
      end
    end

    common_path.handle_path_failure_with_rescue(state)
    AD.entered_function("leave", "path failure processed")
  end

  
  
  
  common_path.handle_extension_path_finished = function(event_data, data)
    if not (data and data.vehicle_id) then return end

    local state = mod.vehicles and mod.vehicles[data.vehicle_id]
    local vehicle = state and state.entity
    if not (state and vehicle and vehicle.valid) then return end

    state.is_awaiting_extension_path = nil

    
    if data and data.is_loop_leg and not state.is_patrol then
      return
    end
    if data and data.order_generation and state.order_generation and data.order_generation ~= state.order_generation then
      return
    end

    if event_data.try_again_later then
      state.pending_extensions = state.pending_extensions or {}
      table.insert(state.pending_extensions, 1, {
        goal = data.goal,
        target = data.target,
        surface = vehicle.surface,
        is_loop_leg = data.is_loop_leg,
        waypoint_idx = data.waypoint_idx,
      })
      state.repath_after_tick = game.tick + 20
      return
    end

    local is_spider = (vehicle.type == "spider-vehicle") or (state and state.is_spider)

    if event_data.path and #event_data.path > 0 then
      local compacted = common_path.extract_and_compact_path(event_data.path, vehicle)
      if not compacted or #compacted == 0 then
        compacted = {}
        for _, pt in ipairs(event_data.path) do
          if pt and pt.position then
            table.insert(compacted, { position = { x = pt.position.x, y = pt.position.y } })
          end
        end
      end

      local start_idx = 1
      local was_path_empty = (not state.path or #state.path == 0)
      if was_path_empty then
        if common_path.prune_path_to_nearest_waypoint then
          compacted = common_path.prune_path_to_nearest_waypoint(compacted, vehicle, state)
        end
        if common_path.annotate_path_curvature then
          common_path.annotate_path_curvature(compacted, vehicle, state)
        end
        state.path = compacted
        state.path_index = 2
        if data and data.is_loop_leg then
          for idx = 1, #compacted do
            compacted[idx].is_patrol = true
          end
        end
        if is_spider and AD_vehicle and AD_vehicle.sync_spider_autopilot then
          AD_vehicle.sync_spider_autopilot(state, vehicle)
        end
      else
        if #compacted > 0 and state.path[#state.path] and state.path[#state.path].position then
          local last_p = state.path[#state.path].position
          local first_p = compacted[1].position
          if math.abs(last_p.x - first_p.x) < 0.2 and math.abs(last_p.y - first_p.y) < 0.2 then
            start_idx = 2
          end
        end

        for idx = start_idx, #compacted do
          if data and data.is_loop_leg then
            compacted[idx].is_patrol = true
          end
          table.insert(state.path, compacted[idx])
        end
        if is_spider and AD_vehicle and AD_vehicle.sync_spider_autopilot then
          AD_vehicle.sync_spider_autopilot(state, vehicle)
        end
      end

      if data and data.water_shore_goal then
        local shore_pt = { position = { x = data.water_shore_goal.x, y = data.water_shore_goal.y } }
        if data.is_loop_leg then
          shore_pt.is_patrol = true
        end
        table.insert(state.path, shore_pt)
      end

      
      if state.path and #state.path > 0 then
        if data and data.is_loop_leg then
          state.path[#state.path].is_loop_waypoint = true
          state.path[#state.path].waypoint_idx = data.waypoint_idx
          state.path[#state.path].waypoint_id = data.waypoint_id or (state.loop_waypoints and data.waypoint_idx and state.loop_waypoints[data.waypoint_idx] and state.loop_waypoints[data.waypoint_idx].id)
        elseif state.is_patrol and (state.in_patrol_approach or state.loop_index == 1) then
          state.path[#state.path].is_loop_waypoint = true
          state.path[#state.path].waypoint_idx = 1
          state.path[#state.path].waypoint_id = state.target_waypoint_id or (state.loop_waypoints and state.loop_waypoints[1] and state.loop_waypoints[1].id)
        elseif not state.is_patrol then
          state.path[#state.path].is_queue_waypoint = true
        end
        if common_path.annotate_path_curvature then
          common_path.annotate_path_curvature(state.path, vehicle, state)
        end
      end

      
      
      if data and data.is_loop_leg and data.waypoint_idx and common_path.splice_patrol_leg then
        local tail_count = (#compacted - start_idx + 1) + (data.water_shore_goal and 1 or 0)
        local wpt_id = data.waypoint_id or (state.loop_waypoints and data.waypoint_idx and state.loop_waypoints[data.waypoint_idx] and state.loop_waypoints[data.waypoint_idx].id)
        state.path = common_path.splice_patrol_leg(state.path, data.waypoint_idx, compacted, tail_count, wpt_id, nil, state)
        if is_spider and AD_vehicle and AD_vehicle.sync_spider_autopilot then
          AD_vehicle.sync_spider_autopilot(state, vehicle)
        end
      end

      state.goal = data.goal
      state.last_target_goal = data.goal
      state.is_driving = true
      if was_path_empty then
        state.needs_start_prune = true
      end

      common_path.render_target(state)

      if data and data.is_loop_leg and data.waypoint_idx then
        local w_idx = data.waypoint_idx
        state.patrol_leg_renderings = state.patrol_leg_renderings or {}
        if state.patrol_leg_renderings[w_idx] then
          for _, old_seg in ipairs(state.patrol_leg_renderings[w_idx]) do
            if common_path.master_destroy_path_segment then
              common_path.master_destroy_path_segment(old_seg)
            end
          end
          state.patrol_leg_renderings[w_idx] = nil
        end

        local new_leg_segments = {}
        for i = 2, #compacted do
          local p1 = compacted[i - 1].position or compacted[i - 1]
          local p2 = compacted[i].position or compacted[i]
          if p1 and p2 then
            local is_wpt = (i == #compacted)
            local seg = common_path.master_draw_path_segment(vehicle.surface, vehicle.force, p1, p2, true, { is_loop_waypoint = is_wpt })
            if seg then
              table.insert(new_leg_segments, seg)
            end
          end
        end
        state.patrol_leg_renderings[w_idx] = new_leg_segments

        local vid = state.id or (vehicle and vehicle.valid and vehicle.unit_number)
        local net_id = vid and ("v_" .. tostring(vid))
        local net = net_id and mod.waypoint_networks and mod.waypoint_networks[net_id]
        if net and net.nodes then
          local waypoints = state.loop_waypoints or state.patrol_spots
          local prev_idx = (w_idx == 1) and (waypoints and #waypoints) or (w_idx - 1)
          local prev_wpt = waypoints and waypoints[prev_idx]
          local prev_nid = prev_wpt and prev_wpt.id
          local prev_node = prev_nid and net.nodes[prev_nid]
          if prev_node and prev_node.renders and prev_node.renders.edge_seg then
            if common_path.master_destroy_path_segment then
              common_path.master_destroy_path_segment(prev_node.renders.edge_seg)
            end
            prev_node.renders.edge_seg = nil
          end
        end

        if state.path then
          state.path_index = #state.path + 1
        end
      else
        common_path.render_path(state)
      end
      AD.writeDebug("Standard Path Extension stitched for vehicle #%s! Total waypoints: %s",
                    {data.vehicle_id, #state.path})
    else
      AD.writeDebug("Standard Path Extension failed for vehicle #%s to {%s, %s}!",
                    {data.vehicle_id, data.goal.x, data.goal.y})
    end

    
    if common_path.dispatch_next_path_extension then
      common_path.dispatch_next_path_extension(state, vehicle)
    end
  end

  common_path.request_path_finished = common_path.handle_completed_path_request

end
