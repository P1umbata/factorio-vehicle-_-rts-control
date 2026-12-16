return function(common_path)

  
  
  
  common_path.master_get_expanded_bounding_box = function(vehicle, state)
    if AD_vehicle and AD_vehicle.master_get_vehicle_buffer then
      local base_buf, exp_box, v_size, c_box, avoid_rocks, avoid_trees = AD_vehicle.master_get_vehicle_buffer(vehicle, state)
      return exp_box, avoid_rocks, avoid_trees
    end

    if not (vehicle and vehicle.valid) then
      return { left_top = { x = -1.0, y = -1.0 }, right_bottom = { x = 1.0, y = 1.0 } }, true, true
    end

    local c_box = vehicle.prototype and vehicle.prototype.collision_box or vehicle.collision_box
    if not (c_box and c_box.left_top and c_box.right_bottom) then
      return { left_top = {x = -1.0, y = -1.0}, right_bottom = {x = 1.0, y = 1.0} }, true, true
    end

    local v_size = math.max(
      math.abs(c_box.right_bottom.x - c_box.left_top.x),
      math.abs(c_box.right_bottom.y - c_box.left_top.y)
    )

    local setting_buf = (mod and mod.settings and mod.settings.obstacle_clearance_buffer)
                     or (settings and settings.global and settings.global["autodrive-obstacle-clearance-buffer"] and settings.global["autodrive-obstacle-clearance-buffer"].value)
                     or 2.0
    local base_buf = setting_buf or 2.0
    local dynamic_margin = (state and state.reduced_margin) or base_buf
    local half_extent = (v_size * 0.5) + dynamic_margin

    return {
      left_top = {
        x = -half_extent,
        y = -half_extent
      },
      right_bottom = {
        x = half_extent,
        y = half_extent
      }
    }, true, true
  end

  

  
  
  
  common_path.extract_and_compact_path = function(raw_path, vehicle)
    if not (raw_path and #raw_path > 0) then return nil end

    local path = {}
    for i = 1, #raw_path do
      if raw_path[i] and raw_path[i].position then
        table.insert(path, {position = {x = raw_path[i].position.x, y = raw_path[i].position.y}})
      end
    end

    local compacted = common_path.compress_path(path, vehicle)
    return compacted
  end

  common_path.start_driving_path = function(state, vehicle, path)

    if common_path.remove_path_rendering then
      common_path.remove_path_rendering(state)
    end

    state.is_driving = true
    state.is_awaiting_engine_path = nil
    state.is_awaiting_queue = nil
    state.path_request = nil
    state.path_request_tick = nil
    state.tried_ignore_vehicles = nil
    if state.status == "waiting_path" then
      state.status = nil
    end

    state.arrived = nil
    state.rescue_target = nil
    state.rescue_ticks = nil
    state.last_aura_tick = nil
    if vehicle and vehicle.valid and vehicle.type == "car" and AD_vehicle and AD_vehicle.restore_base_friction then
      AD_vehicle.restore_base_friction(vehicle, state)
    end

    local curr_vpos = vehicle and vehicle.valid and vehicle.position
    local last_chk = state.last_pos_check
    local has_moved = not last_chk or not curr_vpos or ((curr_vpos.x - last_chk.x)^2 + (curr_vpos.y - last_chk.y)^2 > 1.0)
    if has_moved then
      if AD_driving and AD_driving.reset_stuck then
        AD_driving.reset_stuck(state, vehicle)
      end
      state.expanded_pickup_until = nil
    end

    state.escape_points = nil
    state.escape_point_idx = nil
    state.current_candidate_start = nil
    if not state.is_rescue_routing and not state.saved_main_goal and not state.skip_direct_path then
      state.path_failure_retries = nil
      state.rescue_candidates = nil
      state.rescue_origin = nil
      state.rescue_cycle_count = nil
    end
    state.severe_stuck = nil
    state.water_order_tick = game.tick
    state.water_stuck = nil
    state.last_water_goal_check = nil
    state.nearest_land_pos = nil
    state.shore_departure_grace_until = game.tick + 60
    state.unstick_attempts = 0
    state.riding_state = nil

    if path and #path > 1 then
      if common_path.compress_path then
        path = common_path.compress_path(path, vehicle, state)
      elseif common_path.subdivide_long_segments then
        local is_flying = (state and state.is_flying) or (vehicle and AD_vehicle and AD_vehicle.is_flying_vehicle and AD_vehicle.is_flying_vehicle(vehicle))
        local seg_len = is_flying and (common_path.get_flying_segment_length and common_path.get_flying_segment_length(vehicle, state) or 40.0) or 5.0
        path = common_path.subdivide_long_segments(path, seg_len)
      end
      if common_path.prune_path_to_nearest_waypoint then
        path = common_path.prune_path_to_nearest_waypoint(path, vehicle, state)
      end
    end

    if common_path.annotate_path_curvature then
      common_path.annotate_path_curvature(path, vehicle, state)
    end

    if state.path and #state.path > 0 and common_path.release_path_points then
      local vid = state.id or (vehicle and vehicle.valid and vehicle.unit_number)
      common_path.release_path_points(state.path, vid, false)
    end
    if common_path.master_purge_vehicle_lead_segments then
      common_path.master_purge_vehicle_lead_segments(vehicle, nil)
    end

    state.path = path

    local is_spider = state.is_spider or (vehicle and vehicle.valid and vehicle.type == "spider-vehicle")
    if is_spider and AD_vehicle and AD_vehicle.sync_spider_autopilot then
      AD_vehicle.sync_spider_autopilot(state, vehicle)
    end

    if state.is_patrol and state.path and #state.path > 0 then
      if state.in_patrol_approach and #state.path > 1 then
        for k = 1, #state.path - 1 do
          state.path[k].is_patrol_approach = true
        end
      end
      state.path[#state.path].is_loop_waypoint = true
      state.path[#state.path].waypoint_idx = state.loop_index or 1
      state.path[#state.path].waypoint_id = state.target_waypoint_id
      if state.patrol_finalized and common_path.replenish_patrol_buffer then
        common_path.replenish_patrol_buffer(state, vehicle)
      end
    elseif not state.is_patrol and state.path and #state.path > 0 then
      state.path[#state.path].is_queue_waypoint = true
    end

    state.path_render_suppressed = nil
    common_path.render_target(state)
    common_path.render_path(state)

    if not state.departed or has_moved then
      state.departed = game.tick
    end
    state.needs_start_prune = true
    state.stuck_monitoring_until = nil

    if AD_vehicle and AD_vehicle.update_vehicle_dummy then
      AD_vehicle.update_vehicle_dummy(vehicle, state)
    end

    if is_spider then
      state.is_driving = true
      state.active_destination = state.goal
      AD_vehicle.notify(state, {"AUTODRIVE-messages.driving"})
      common_path.advance_group_launch_queue(state)
      return
    end

    AD_vehicle.notify(state, {"AUTODRIVE-messages.driving"})

    
    common_path.advance_group_launch_queue(state)

  end

  
  
  
  common_path.get_pathing_context = function(state, bounding_box, avoid_rocks, avoid_trees)
    if not state then return nil end
    local vehicle = state.entity
    if not (vehicle and vehicle.valid and state.goal) then return nil end

    if not AD_vehicle.has_fuel(vehicle) then
      state.path = nil
      state.goal = nil
      common_path.remove_path_rendering(state)
      if not state.is_spider then
        AD_vehicle.brake(state)
      end
      AD_vehicle.notify(state, {"AUTODRIVE-messages.no-fuel"})
      AD_vehicle.remove_vehicle(state)
      return nil
    end

    local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle) or "ground"
    local pdata = AD_vehicle and AD_vehicle.master_get_prototype_data and AD_vehicle.master_get_prototype_data(vehicle, state)
    local is_spider = (mtype == "spider" or vehicle.type == "spider-vehicle")
    local is_flying = (mtype == "flying" or (AD_vehicle and AD_vehicle.is_flying_vehicle and AD_vehicle.is_flying_vehicle(vehicle)))

    local base_buf, default_box, v_size, c_box, auto_rocks, auto_trees
    if AD_vehicle and AD_vehicle.master_get_vehicle_buffer then
      base_buf, default_box, v_size, c_box, auto_rocks, auto_trees = AD_vehicle.master_get_vehicle_buffer(vehicle, state)
    end

    if avoid_rocks == nil then
      avoid_rocks = (auto_rocks ~= nil) and auto_rocks or (not is_spider and not is_flying and mtype ~= "water")
    end
    if avoid_trees == nil then
      avoid_trees = (auto_trees ~= nil) and auto_trees or (not is_spider and not is_flying and mtype ~= "water")
    end

    local active_goal = (state.drive_mode == "convoy" and state.convoy_status == "waiting_entry_path" and state.entry_goal) or state.goal
    local sanitize_mtype = (pdata and pdata.is_airplane) and "flying" or mtype
    local safe_goal = common_path.sanitize_goal_for_type(sanitize_mtype, vehicle.surface, active_goal)
    if not safe_goal then
      AD_vehicle.notify(state, {"AUTODRIVE-messages.no-space"})
      if state.circuit_goal then
        state.circuit_goal = nil
      else
        state = AD_vehicle.reset_vehicle(state)
      end
      return nil
    end

    local expanded_box
    if is_spider then
      expanded_box = { left_top = { x = 0, y = 0 }, right_bottom = { x = 0, y = 0 } }
    else
      expanded_box = bounding_box or default_box or common_path.master_get_expanded_bounding_box(vehicle, state)
    end

    local collision_mask = common_path.master_get_collision_mask(vehicle, mtype, avoid_rocks, avoid_trees)

    return {
      vehicle = vehicle,
      mtype = mtype,
      is_spider = is_spider,
      is_flying = is_flying,
      goal = safe_goal,
      expanded_box = expanded_box,
      collision_mask = collision_mask,
      avoid_rocks = avoid_rocks,
      avoid_trees = avoid_trees,
      v_size = v_size,
      base_buf = base_buf,
    }
  end

  
  
  
  common_path.master_request_engine_path = function(state, ctx, options)
    if not (state and ctx and ctx.vehicle and ctx.vehicle.valid and ctx.goal) then
      return nil
    end

    options = options or {}
    local ignore_vehicles = (options.ignore_vehicles == true) and (not state.disable_ignore_vehicles)
    options.ignore_vehicles = ignore_vehicles
    state.last_path_ignored_vehicles = ignore_vehicles

    if game and game.map_settings and game.map_settings.path_finder and (game.map_settings.path_finder.general_entity_subsequent_collision_penalty or 0) < 40 then
      game.map_settings.path_finder.general_entity_subsequent_collision_penalty = 40
    end
    local vehicle = ctx.vehicle
    local mode = options.mode or (ctx.is_spider and "spider" or "standard")
    local radius = options.radius or state.radius or (ctx.is_spider and 1.5 or 0.5)
    local start_pos = options.start or vehicle.position
    local target_goal = options.goal or ctx.goal
    local is_spider = ctx.is_spider or (mode == "spider")
    local mask = options.collision_mask
    if not mask then
      mask = common_path.master_get_collision_mask and common_path.master_get_collision_mask(vehicle, ctx.mtype, ctx.avoid_rocks, ctx.avoid_trees, options)
          or ctx.collision_mask or (vehicle.prototype and vehicle.prototype.collision_mask)
    end
    local pathfind_flags = options.pathfind_flags or (common_path.master_get_pathfind_flags and common_path.master_get_pathfind_flags(is_spider, options))

    local path_args = {
      bounding_box        = options.bounding_box or ctx.expanded_box,
      collision_mask      = mask,
      start               = start_pos,
      goal                = target_goal,
      force               = vehicle.force,
      radius              = radius,
      can_open_gates      = not is_spider,
      max_gap_size        = 0,
      entity_to_ignore    = vehicle,
      pathfind_flags      = pathfind_flags,
    }

    if common_path.enqueue_engine_request then
      local res = common_path.enqueue_engine_request(state, ctx, path_args, mode, options and options.extra_data)
      return res
    end

    local req_id = ctx.vehicle.surface.request_path(path_args)
    if req_id then
      state.path_request = req_id
      state.is_awaiting_engine_path = true
      state.goal = ctx.goal
      if AD_sensors and AD_sensors.thought and AD_sensors.thought.request_state then
        AD_sensors.thought.request_state(state, "repath", 60)
      end

      state.arrived = nil
      state.cleanup_after_tick = nil
      common_path.remove_path_rendering(state)
      state.path = nil

      mod.vehicles[state.id] = state
      mod.path_requests[req_id] = state.id
      mod.path_request_modes = mod.path_request_modes or {}
      mod.path_request_modes[req_id] = mode
      mod.path_request_generations = mod.path_request_generations or {}
      mod.path_request_generations[req_id] = state.order_generation

      AD_vehicle.notify(state, {"AUTODRIVE-messages.pathing"})
      common_path.render_target(state)
      return req_id
    else
      common_path.handle_path_failure_with_rescue(state)
      return nil
    end
  end

  
  
  
  local function tag_initial_path_waypoints(state, path)
    if not (state and path and #path > 0) then return end
    if state.is_patrol then
      if state.in_patrol_approach and #path > 1 then
        for k = 1, #path - 1 do
          path[k].is_patrol_approach = true
        end
      end
      path[#path].is_loop_waypoint = true
      path[#path].waypoint_idx = state.loop_index or 1
      path[#path].waypoint_id = state.target_waypoint_id
    else
      path[#path].is_queue_waypoint = true
    end
  end

  common_path.request_path_flying = function(state)
    local vehicle = state and state.entity
    local goal = state and state.goal
    if not (vehicle and vehicle.valid and goal) then return end

    local pdata = AD_vehicle and AD_vehicle.master_get_prototype_data and AD_vehicle.master_get_prototype_data(vehicle, state)
    local is_airplane = (pdata and pdata.is_airplane) or (vehicle.name and vehicle.name:find("raven2") ~= nil)

    local flight_target = { x = goal.x, y = goal.y }
    local landing_start = nil
    local start_angle = is_airplane and common_path.orientation_to_angle(vehicle.orientation) or nil
    if is_airplane and common_path.plan_airplane_landing_strip then
      landing_start = common_path.plan_airplane_landing_strip(
        vehicle, state, vehicle.position, flight_target, nil, true, true, start_angle
      )
      if landing_start then
        state.landing_start = landing_start
        state.locked_airplane_route = true
        flight_target = landing_start
      else
        state.landing_start = nil
        state.locked_airplane_route = nil
      end
    else
      state.landing_start = nil
      state.locked_airplane_route = nil
    end

    local raw
    if is_airplane and common_path.build_airplane_flight_segment then
      raw = common_path.build_airplane_flight_segment(
        vehicle, state, { x = vehicle.position.x, y = vehicle.position.y }, start_angle, landing_start, goal
      )
    else
      raw = {
        { position = { x = vehicle.position.x, y = vehicle.position.y } },
        { position = flight_target }
      }
      if common_path.subdivide_long_segments then
        local seg_len = common_path.get_flying_segment_length and common_path.get_flying_segment_length(vehicle, state) or 40.0
        raw = common_path.subdivide_long_segments(raw, seg_len)
      end
    end
    if landing_start then
      local last_pt = raw[#raw] and raw[#raw].position
      if not last_pt or math.abs(last_pt.x - goal.x) > 0.25 or math.abs(last_pt.y - goal.y) > 0.25 then
        table.insert(raw, { position = { x = goal.x, y = goal.y } })
      end
    end
    tag_initial_path_waypoints(state, raw)
    state.path_render_suppressed = nil
    if common_path.replace_vehicle_path then
      common_path.replace_vehicle_path(state, raw)
    else
      common_path.remove_path_rendering(state)
      state.path = raw
      common_path.render_path(state)
    end
    state.departed = game.tick
    state.arrived = nil
    if vehicle and vehicle.valid and vehicle.type == "car" and AD_vehicle and AD_vehicle.restore_base_friction then
      AD_vehicle.restore_base_friction(vehicle, state)
    end
    state.is_driving = true
    state.active_destination = state.goal
    common_path.render_target(state)
    if state.is_patrol and state.patrol_finalized and common_path.replenish_patrol_buffer then
      state.patrol_tail_idx = state.loop_index or 1
      common_path.replenish_patrol_buffer(state, vehicle)
    end
    AD_vehicle.notify(state, {"AUTODRIVE-messages.driving"})
    common_path.advance_group_launch_queue(state)
  end

  common_path.request_path = function(state, bounding_box, avoid_rocks, avoid_trees)

    local vehicle = state and state.entity
    local goal = state and state.goal

    if not (vehicle and vehicle.valid and goal) then
      return
    end

    
    common_path.cancel_active_vehicle_path_requests(state)
    state.is_awaiting_engine_path = nil
    state.is_awaiting_queue = nil
    state.path_request = nil
    state.path_request_tick = nil
    state.tried_ignore_vehicles = nil
    if state.status == "waiting_path" then
      state.status = nil
    end

    local v_mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle) or "ground"

    
    
    if v_mtype == "water" then
      state.shore_departure_grace_until = game.tick + 60
      state.water_order_tick = game.tick
      state.water_stuck = nil
      state.last_water_goal_check = nil
      state.hot_aura_ticks = nil
      state.aura_override_ticks = nil
      state.rescue_ticks = nil
      state.rescue_target = nil
      state.stuck_points = 0
      state.stuck_ticks = 0
      state.unstick_attempts = 0
      state.severe_stuck = nil
      state.riding_state = nil
    end

    if not (state.is_rescue_routing or (state.hot_aura_ticks and state.hot_aura_ticks > 0)) then
      state.aura_override_ticks = nil
      state.riding_state = nil
      state.last_aura_tick = nil
      state.expanded_pickup_until = nil
      if AD_driving and AD_driving.reset_stuck then
        AD_driving.reset_stuck(state, vehicle)
      end

      if not state.is_spider then
        AD_vehicle.brake(state)
      end
    end

    
    if state.drive_mode == "convoy" and state.convoy_status ~= "waiting_entry_path" and state.convoy_status ~= "dispersing" then
      if state.convoy_status == "waiting_master_path" then
        return
      end
      if state.convoy_id and AD_driving and AD_driving.convoy and AD_driving.convoy.reconnect_to_convoy_path then
        local reconnected = AD_driving.convoy.reconnect_to_convoy_path(state)
        if reconnected then
          return
        end
      end
      return
    end

    local ctx = common_path.get_pathing_context(state, bounding_box, avoid_rocks, avoid_trees)
    if not ctx then
      return
    end

    local is_follow = (state.follow ~= nil or state.follow_vehicle_id ~= nil or state.drive_mode == "follow_player" or state.drive_mode == "follow_vehicle")
    if state.drive_mode == "convoy" and state.convoy_slot then
      state.saved_main_goal = state.convoy_slot
    elseif state.is_rescue_routing or state.radial_pairs or state.radial_arr_point or state.radial_dep_point then
      state.saved_main_goal = state.saved_main_goal or ctx.goal
    else
      state.saved_main_goal = nil
      state.radial_pairs = nil
    end
    state.path_cascade_stage = state.path_cascade_stage or "direct"

    
    if state.drive_mode == "convoy" and state.convoy_status == "waiting_entry_path" then
      local entry_target = state.entry_goal or ctx.goal
      local direct_path = {
        { position = { x = vehicle.position.x, y = vehicle.position.y } },
        { position = { x = entry_target.x, y = entry_target.y } }
      }
      local eff_box = bounding_box or ctx.expanded_box
      local eff_rocks = (avoid_rocks ~= nil) and avoid_rocks or (ctx and ctx.avoid_rocks)
      local eff_trees = (avoid_trees ~= nil) and avoid_trees or (ctx and ctx.avoid_trees)

      if common_path.master_validate_direct_path and common_path.master_validate_direct_path(direct_path, vehicle, state, eff_box, eff_rocks, eff_trees) then
        if common_path.subdivide_long_segments then
          direct_path = common_path.subdivide_long_segments(direct_path, 5.0)
        end
        if AD_driving and AD_driving.convoy and AD_driving.convoy.handle_entry_path_finished then
          AD_driving.convoy.handle_entry_path_finished({ path = direct_path }, {
            vehicle_id = state.id,
            convoy_id = state.convoy_id,
            throat_in = entry_target
          })
        end
        return state
      end

      
      common_path.master_request_engine_path(state, ctx, {
        mode = "convoy_entry",
        avoid_rocks = ctx.avoid_rocks,
        avoid_trees = ctx.avoid_trees,
        goal = entry_target,
        radius = math.max(3.0, (ctx.v_size or 2.0) + 1.5),
        extra_data = {
          vehicle_id = state.id,
          convoy_id = state.convoy_id,
          throat_in = entry_target
        }
      })
      return state
    end

    
    if ctx.is_flying then
      if vehicle.type == "spider-vehicle" then
        local direct_flight = {
          { position = { x = vehicle.position.x, y = vehicle.position.y } },
          { position = { x = ctx.goal.x, y = ctx.goal.y } }
        }
        if common_path.subdivide_long_segments then
          local seg_len = common_path.get_flying_segment_length and common_path.get_flying_segment_length(vehicle, state) or 40.0
          direct_flight = common_path.subdivide_long_segments(direct_flight, seg_len)
        end
        state.active_destination = ctx.goal
        common_path.start_driving_path(state, vehicle, direct_flight)
        AD_vehicle.notify(state, {"AUTODRIVE-messages.driving"})
        common_path.advance_group_launch_queue(state)
        return
      else
        return common_path.request_path_flying(state)
      end
    end

    
    if not state.current_candidate_start and not state.is_rescue_routing then
      state.force_airplane_takeoff = nil
      state.airplane_takeoff_attempted = nil
    end
    if common_path.plan_airplane_takeoff and common_path.plan_airplane_takeoff(state, ctx, bounding_box, avoid_rocks, avoid_trees) then
      return state
    end

    
    local can_try_direct = not state.current_candidate_start and not state.skip_direct_path
    state.skip_direct_path = nil
    if can_try_direct and common_path.try_direct_path(state, ctx, bounding_box, avoid_rocks, avoid_trees) then
      return state
    end

    
    local engine_goal = ctx.goal
    if ctx.mtype == "water" and common_path.get_water_approach_goal then
      local approach_goal = common_path.get_water_approach_goal(vehicle.surface, ctx.goal, vehicle)
      if approach_goal and (approach_goal.x ~= ctx.goal.x or approach_goal.y ~= ctx.goal.y) then
        state.water_shore_goal = ctx.goal
        engine_goal = approach_goal
      else
        state.water_shore_goal = nil
      end
    else
      state.water_shore_goal = nil
    end

    local engine_start = state.radial_dep_point or state.current_candidate_start or vehicle.position
    local engine_target = state.radial_arr_point or engine_goal

    common_path.master_request_engine_path(state, ctx, {
      mode = ctx.is_spider and "spider" or "standard",
      avoid_rocks = ctx.avoid_rocks,
      avoid_trees = ctx.avoid_trees,
      start = engine_start,
      goal = engine_target,
    })
    return state
  end

  
  
  
  
  
  
  
  
  
  
  
  common_path.check_delayed_repath = function(state, vehicle)
    if not state.repath_after_tick then return false end

    if state.repath_after_tick <= game.tick then
      
      if (state.touch_push_ticks and state.touch_push_ticks > 0) or
         (state.aura_override_ticks and state.aura_override_ticks > 0) then
        state.repath_after_tick = game.tick + 10
        return true
      end
      
      state.repath_after_tick = nil
      state.initial_departure_delay = nil
      
      local bbox = common_path.master_get_expanded_bounding_box and common_path.master_get_expanded_bounding_box(vehicle, state)
      common_path.request_path(state, bbox)
    else
      
      if not state.is_spider and not (state.hot_aura_ticks and state.hot_aura_ticks > 0) then
        AD_vehicle.brake(state, {allow_other_direction = true})
      end
    end

    return true
  end

  
  
  
  common_path.request_path_for_ground_vehicle = common_path.request_path
  common_path.request_path_for_water_vehicle = common_path.request_path
  common_path.request_path_for_amphibious_vehicle = common_path.request_path
  common_path.request_path_for_spidertron = common_path.request_path
  common_path.request_path_standard = common_path.request_path
  common_path.request_path_ground = common_path.request_path
  common_path.request_path_water = common_path.request_path
  common_path.request_path_amphibious = common_path.request_path
  common_path.request_path_spider = common_path.request_path
  common_path.request_path_fast_direct = common_path.request_path
  common_path.request_path_fast_direct_follow = common_path.request_path
  common_path.request_path_standard_follow = common_path.request_path
  common_path.request_path_water_standard = common_path.request_path
  common_path.request_path_amphibious_standard = common_path.request_path
  common_path.request_path_water_fast_direct = common_path.request_path
  common_path.request_path_amphibious_fast_direct = common_path.request_path

end
