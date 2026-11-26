return function(common_path)
  
  
  
  

  
  
  
  
  common_path.dispatch_next_path_extension = function(state, vehicle)
    if not (state and vehicle and vehicle.valid) then return false end
    if not (state.pending_extensions and #state.pending_extensions > 0) then return false end
    if state.is_awaiting_extension_path or state.is_awaiting_engine_path then return false end

    local next_ext = table.remove(state.pending_extensions, 1)
    local start_pos = (state.path and #state.path > 0 and state.path[#state.path].position)
                   or state.goal or state.last_target_goal or vehicle.position
    local bbox = common_path.master_get_expanded_bounding_box and common_path.master_get_expanded_bounding_box(vehicle, state)
    if common_path.request_single_path_extension then
      return common_path.request_single_path_extension(
        state, vehicle, start_pos, next_ext.goal, next_ext.target, bbox, next_ext.surface, next_ext.is_loop_leg, next_ext.waypoint_idx, next_ext.waypoint_id
      )
    end
    return false
  end

  
  
  
  
  common_path.append_order_to_vehicle = function(state, vehicle, spot, target, surface, is_loop_leg)
    if not (state and vehicle and vehicle.valid and spot) then return false end

    local surf = surface or vehicle.surface
    local is_persistent = (is_loop_leg == true)
    local dest = common_path.normalize_waypoint
      and common_path.normalize_waypoint(spot, { persistent = is_persistent, is_patrol = is_persistent }, state, surf, vehicle.force)
      or { x = spot.x, y = spot.y, persistent = is_persistent, is_loop_waypoint = is_persistent }

    if not is_loop_leg then
      state.is_queue_order = true
      state.last_queue_click_tick = game.tick
    end

    
    if not state.is_driving and (not state.path or #state.path == 0) and (not state.goal or state.arrived) then
      state.goal = dest
      state.last_target_goal = dest
      state.active_destination = dest
      state.arrived = nil
      state.is_driving = true
      if common_path.render_target then
        common_path.render_target(state)
      end
      local bbox = common_path.master_get_expanded_bounding_box and common_path.master_get_expanded_bounding_box(vehicle, state)
      common_path.request_path(state, bbox)
      return true
    end

    
    state.pending_extensions = state.pending_extensions or {}
    table.insert(state.pending_extensions, {
      goal = dest,
      target = target or dest,
      surface = surf,
      is_loop_leg = is_loop_leg
    })

    if common_path.dispatch_next_path_extension then
      common_path.dispatch_next_path_extension(state, vehicle)
    end

    AD.writeDebug("Queued and dispatched order extension for vehicle #%s -> Goal {%s, %s} (pending: %s)",
                  {vehicle.unit_number, dest.x, dest.y, #state.pending_extensions})

    return true
  end

  
  
  
  
  common_path.request_single_path_extension = function(state, vehicle, start_pos, spot, target, bbox, surface, is_loop_leg, waypoint_idx, waypoint_id)
    if not (state and vehicle and vehicle.valid and spot) then return false end

    local surf = surface or vehicle.surface
    local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle) or "ground"
    local is_spider = state.is_spider or (mtype == "spider" or vehicle.type == "spider-vehicle")
    local is_flying = AD_vehicle and AD_vehicle.is_flying_vehicle and AD_vehicle.is_flying_vehicle(vehicle)

    local dest = { x = spot.x, y = spot.y }
    if common_path.sanitize_goal_for_type then
      dest = common_path.sanitize_goal_for_type(mtype, surf, dest)
    end
    local from_pos = start_pos or (state.path and #state.path > 0 and state.path[#state.path].position) or vehicle.position

    local data = {
      vehicle_id = state.id or vehicle.unit_number,
      goal = dest,
      target = target or dest,
      is_loop_leg = is_loop_leg,
      waypoint_idx = waypoint_idx,
      waypoint_id = waypoint_id,
      start_pos = from_pos,
      order_generation = state.order_generation or 0
    }

    local base_buf, default_box, v_size, c_box, auto_rocks, auto_trees
    if AD_vehicle and AD_vehicle.master_get_vehicle_buffer then
      base_buf, default_box, v_size, c_box, auto_rocks, auto_trees = AD_vehicle.master_get_vehicle_buffer(vehicle, state)
    end
    local avoid_rocks = (auto_rocks ~= nil) and auto_rocks or (not is_spider and not is_flying and mtype ~= "water")
    local avoid_trees = (auto_trees ~= nil) and auto_trees or (not is_spider and not is_flying and mtype ~= "water")

    local exp_box
    if is_spider then
      exp_box = { left_top = { x = 0, y = 0 }, right_bottom = { x = 0, y = 0 } }
    else
      exp_box = bbox or default_box or (common_path.master_get_expanded_bounding_box and common_path.master_get_expanded_bounding_box(vehicle, state))
    end

    
    local direct_ext = {
      { position = { x = from_pos.x, y = from_pos.y } },
      { position = { x = dest.x, y = dest.y } }
    }
    local is_direct_clear = false
    if is_flying then
      is_direct_clear = true
    elseif common_path.master_validate_direct_path then
      is_direct_clear = common_path.master_validate_direct_path(
        direct_ext, vehicle, state, exp_box, avoid_rocks, avoid_trees
      )
    end

    if is_direct_clear then
      if common_path.subdivide_long_segments then
        local seg_len = is_flying and (common_path.get_flying_segment_length and common_path.get_flying_segment_length(vehicle, state) or 10.0) or 5.0
        direct_ext = common_path.subdivide_long_segments(direct_ext, seg_len)
      end
      if common_path.handle_extension_path_finished then
        common_path.handle_extension_path_finished({ path = direct_ext }, data)
      end
      return true
    end

    
    local engine_dest = dest
    if mtype == "water" and common_path.get_water_approach_goal then
      local approach = common_path.get_water_approach_goal(surf, dest, vehicle)
      if approach and (approach.x ~= dest.x or approach.y ~= dest.y) then
        data.water_shore_goal = dest
        engine_dest = approach
      end
    end

    local mask = common_path.master_get_collision_mask(vehicle, mtype, avoid_rocks, avoid_trees)
    local pathfind_flags = common_path.master_get_pathfind_flags and common_path.master_get_pathfind_flags(is_spider)

    local path_args = {
      bounding_box        = exp_box,
      collision_mask      = mask,
      start               = from_pos,
      goal                = engine_dest,
      force               = vehicle.force,
      radius              = state.radius or (is_spider and 1.5 or 0.5),
      can_open_gates      = not is_spider,
      max_gap_size        = 0,
      entity_to_ignore    = vehicle,
      pathfind_flags      = pathfind_flags,
    }

    if common_path.enqueue_engine_request then
      local enqueued = common_path.enqueue_engine_request(
        state,
        { vehicle = vehicle, surface = surf, goal = engine_dest },
        path_args,
        "path_extension",
        data
      )
      if enqueued then
        state.is_awaiting_extension_path = true
        AD.writeDebug("Enqueued single path extension for vehicle %s -> Goal {%s, %s}",
                      {data.vehicle_id, dest.x, dest.y})
        return true
      end
    else
      local req_id = surf.request_path(path_args)
      if req_id then
        mod.path_extension_requests = mod.path_extension_requests or {}
        mod.path_extension_requests[req_id] = data
        state.is_awaiting_extension_path = true
        AD.writeDebug("Requested single path extension #%s for vehicle %s -> Goal {%s, %s}",
                      {req_id, data.vehicle_id, dest.x, dest.y})
        return true
      end
    end

    return false
  end
end
