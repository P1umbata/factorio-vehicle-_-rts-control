


return function(driving)

  
  
  
  
  
  
  
  
  
  local function get_pos(pos_or_obj)
    
    if not pos_or_obj then return nil end
    
    if pos_or_obj.x and pos_or_obj.y then
      return pos_or_obj
    
    elseif pos_or_obj.position and pos_or_obj.position.x and pos_or_obj.position.y then
      return pos_or_obj.position
    
    elseif pos_or_obj[1] and pos_or_obj[2] then
      return { x = pos_or_obj[1], y = pos_or_obj[2] }
    end
    return nil
  end

  
  
  
  
  
  
  
  
  
  local function safe_distance(pos1, pos2)
    
    local p1 = get_pos(pos1)
    
    local p2 = get_pos(pos2)
    
    if p1 and p2 then
      local dx = p1.x - p2.x
      local dy = p1.y - p2.y
      return math.sqrt(dx * dx + dy * dy)
    end
    return nil
  end

  
  
  
  local function clear_final_ring_state(state, vehicle)
    if state then
      state.active_ring_cap = nil
      state.active_ring_hard_cap = nil
      state.active_ring_r1 = nil
      state.active_ring_r_core = nil
      state.active_ring_overspeed = nil
      state.in_final_docking_ring = nil
      state.final_closest_range = nil
      state.final_ring_ticks = nil
      state.final_ring_had_motion = nil
      state.steering_direction = nil
      state.steering_needs_crawl = nil
      state.is_turning_in_place = nil
    end
    if vehicle and driving.master_clear_spider_ring_stickers then
      driving.master_clear_spider_ring_stickers(vehicle, state)
    end
  end

  
  
  
  
  
  
  
  
  
  
  
  
  
  local function resolve_waypoint(container, wpt_id, fallback_idx, fallback_list)
    
    if not container then return nil end
    
    local net_id = (container.convoy_id and ("c_" .. tostring(container.convoy_id)))
                or (container.id and ("v_" .. tostring(container.id)))
    
    if net_id and wpt_id and AD_path and AD_path.master_get_node then
      local node = AD_path.master_get_node(net_id, wpt_id)
      if node then return node end
    end
    
    if wpt_id and AD_path and AD_path.get_waypoint_by_id then
      local cur = AD_path.get_waypoint_by_id(container, wpt_id)
      if cur then return cur end
    end
    
    if wpt_id and container.waypoints_by_id and container.waypoints_by_id[wpt_id] then
      return container.waypoints_by_id[wpt_id]
    end
    
    if fallback_list and fallback_idx and fallback_list[fallback_idx] then
      return fallback_list[fallback_idx]
    end
    return nil
  end

  
  
  
  local function find_upcoming_wait_waypoint(state, vehicle, scan_limit)
    if not (state and state.is_patrol and scan_limit and vehicle and vehicle.valid) then
      return nil, nil
    end

    local waypoints = state.loop_waypoints or state.patrol_spots
    local cdata = (state.drive_mode == "convoy" and state.convoy_id and mod.active_convoys) and mod.active_convoys[state.convoy_id]
    if cdata then
      waypoints = cdata.patrol_targets or waypoints
    end
    local container = cdata or state

    local path = state.path
    if path and #path > 0 then
      local v_pos = vehicle.position
      local prev_x, prev_y = v_pos.x, v_pos.y
      local cum_d = 0.0
      for i = 1, #path do
        local pt = path[i]
        local pt_pos = pt and (pt.position or pt)
        if pt_pos and pt_pos.x and pt_pos.y then
          local dx = pt_pos.x - prev_x
          local dy = pt_pos.y - prev_y
          cum_d = cum_d + math.sqrt(dx * dx + dy * dy)
          prev_x, prev_y = pt_pos.x, pt_pos.y
          if cum_d > scan_limit then
            break
          end
        end
        if pt and (pt.is_loop_waypoint or pt.waypoint_id or pt.waypoint_idx or pt.target_idx) then
          local cur_wpt = resolve_waypoint(container, pt.waypoint_id, pt.waypoint_idx or pt.target_idx or state.loop_index or 1, waypoints) or pt
          if cur_wpt and cur_wpt.wait_seconds and cur_wpt.wait_seconds > 0 then
            return cur_wpt, cum_d
          end
        end
      end
    end

    local cur_wpt = resolve_waypoint(container, state.target_waypoint_id, state.loop_index or 1, waypoints)
    if cur_wpt and cur_wpt.wait_seconds and cur_wpt.wait_seconds > 0 then
      local straight_w = safe_distance(vehicle.position, cur_wpt) or 0
      if straight_w <= scan_limit then
        local d_w = driving.master_calculate_path_distance
                and driving.master_calculate_path_distance(vehicle.position, path, cur_wpt, scan_limit)
                 or straight_w
        return cur_wpt, d_w
      end
    end

    return nil, nil
  end

  
  
  
  
  local function update_flying_spider_braking_rings(state, vehicle, range)
    local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle) or "ground"
    if mtype ~= "flying" or state.is_taking_off then
      clear_final_ring_state(state, vehicle)
      return
    end

    local rings = driving.master_get_final_approach_rings and driving.master_get_final_approach_rings(vehicle, state, mtype)
    if not rings then
      clear_final_ring_state(state, vehicle)
      return
    end

    local is_final_approach = (not state.is_patrol)
                           and (not state.order_queue or #state.order_queue == 0)
    local wait_target_wpt, dist_to_wait_wpt = find_upcoming_wait_waypoint(state, vehicle, rings.r1 + 6.0)
    local is_approaching_wait_wpt = (wait_target_wpt ~= nil)
    local effective_goal = (state.drive_mode == "convoy" and state.convoy_slot) or state.goal
    local dist_to_goal = safe_distance(vehicle.position, effective_goal) or range

    if (is_final_approach or is_approaching_wait_wpt) and (effective_goal or wait_target_wpt)
       and (is_approaching_wait_wpt or dist_to_goal <= rings.r1) then
      local target_pt = is_approaching_wait_wpt and wait_target_wpt or effective_goal
      local dist_to_tgt = (is_approaching_wait_wpt and dist_to_wait_wpt)
                       or (driving.master_calculate_path_distance and driving.master_calculate_path_distance(vehicle.position, state.path, target_pt, rings.r1))
                       or dist_to_goal
      local cur_spd = math.abs(vehicle.speed or 0)
      local ring_cap, in_inner_ring, is_overspeed, ring_idx = driving.master_evaluate_ring_speed_cap(dist_to_tgt, cur_spd, rings)
      if ring_idx and driving.master_apply_spider_ring_sticker then
        state.active_ring_cap = ring_cap
        state.active_ring_r1 = rings.r1
        state.active_ring_r_core = rings.r_core
        state.active_ring_overspeed = is_overspeed
        state.in_final_docking_ring = in_inner_ring
        driving.master_apply_spider_ring_sticker(vehicle, state, ring_idx)
        return
      end
    end

    clear_final_ring_state(state, vehicle)
  end

  
  
  
  
  local function is_landing_target_clear(state, vehicle, target_pt, pdata)
    if not (vehicle and vehicle.valid and target_pt and target_pt.x and target_pt.y) then
      return true
    end
    pdata = pdata or (AD_vehicle and AD_vehicle.master_get_prototype_data and AD_vehicle.master_get_prototype_data(vehicle, state))
    if not (pdata and pdata.is_airplane) then
      return true
    end
    local mtype = pdata.mtype or (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground"
    if mtype ~= "flying" or (state and state.is_taking_off) then
      return true
    end

    local cache = state and state.landing_spot_check
    if cache and cache.tick and (game.tick - cache.tick) < 20 and cache.x == target_pt.x and cache.y == target_pt.y then
      return cache.valid
    end

    local is_clear = true
    if vehicle.surface and vehicle.surface.valid and AD_path and AD_path.master_validate_point then
      is_clear = AD_path.master_validate_point(vehicle.surface, target_pt, vehicle, state, {
        mtype = "ground",
        avoid_rocks = true,
        avoid_trees = true,
      })
    end
    if state then
      state.landing_spot_check = {
        x = target_pt.x,
        y = target_pt.y,
        tick = game.tick,
        valid = is_clear,
      }
    end
    return is_clear
  end

  
  
  
  
  
  
  
  
  
  
  
  
  
  local function handle_arrival_and_orders(state, vehicle)
    
    local is_follow = (state.follow ~= nil or state.follow_vehicle_id ~= nil or state.drive_mode == "follow_player" or state.drive_mode == "follow_vehicle")
    
    if is_follow then
      state.saved_main_goal = nil
    end

    
    if state.is_rescue_routing and state.saved_main_goal and not is_follow then
      
      local main_goal = state.saved_main_goal
      
      state.saved_main_goal = nil
      state.is_rescue_routing = nil
      state.rescue_routing_start_tick = nil
      state.is_rescue_active = nil
      
      if AD_vehicle and AD_vehicle.finish_rescue then
        AD_vehicle.finish_rescue(vehicle, state)
      end

      
      state.rescue_cycle_count = (state.rescue_cycle_count or 0) + 1
      
      if state.rescue_cycle_count >= 3 then
        
        if AD_path and AD_path.remove_path_rendering then
          AD_path.remove_path_rendering(state)
        end
        state.goal = nil
        state.last_target_goal = nil
        state.path = nil
        state.arrived = true
        state.rescue_cycle_count = nil
        
        if not state.is_spider then
          AD_vehicle.brake(state, {allow_other_direction = true})
        end
        
        if AD_vehicle and AD_vehicle.show_floating_text then
          AD_vehicle.show_floating_text(vehicle, {"AUTODRIVE-messages.no-path"}, { r = 1.0, g = 0.25, b = 0.25 })
        end
        
        AD_vehicle.notify(state, {"AUTODRIVE-messages.no-space"})
        return true
      end

      
      if AD_path and AD_path.remove_path_rendering then
        AD_path.remove_path_rendering(state)
      end
      
      if AD_driving and AD_driving.reset_stuck then
        AD_driving.reset_stuck(state, vehicle)
      end

      
      state.goal = main_goal
      state.last_target_goal = main_goal
      state.path = nil
      state.arrived = nil
      state.hot_aura_ticks = nil
      state.touch_push_ticks = nil
      state.expanded_pickup_until = nil
      state.pos_10s_check = nil
      clear_final_ring_state(state)
      
      state.skip_direct_path = true
      if not state.is_spider then
        AD_vehicle.brake(state, {allow_other_direction = true})
      end
      
      local bbox = AD_path and AD_path.master_get_expanded_bounding_box and AD_path.master_get_expanded_bounding_box(vehicle, state)
      AD_path.request_path(state, bbox)
      return true
    end

    
    local effective_goal = (state.drive_mode == "convoy" and state.convoy_slot) or state.goal
    
    local dist_to_goal = safe_distance(vehicle.position, effective_goal) or 0
    
    local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle) or "ground"
    
    local _, _, v_size = AD_vehicle and AD_vehicle.master_get_vehicle_buffer and AD_vehicle.master_get_vehicle_buffer(vehicle, state)
    local v_radius = (v_size and v_size / 2.0) or (state.radius or 1.5)
    local mult = (AD_path and AD_path.FLYING_POINT_RADIUS_MULT) or 0.5
    
    local goal_radius = (mtype == "water") and math.max(6.0, v_radius + 3.5)
      or (mtype == "flying" and math.max(12.0 * mult, (state.radius or 1.5) + (5.0 * mult)))
      or math.max(4.0, (state.radius or 1.5) + 2.5)

    
    local reached_end = state.has_reached_final_segment
    state.has_reached_final_segment = nil
    
    
    if state.drive_mode ~= "convoy" and effective_goal and dist_to_goal > goal_radius and not reached_end then
      if state.locked_airplane_route and effective_goal.x and effective_goal.y then
        state.path = { { position = { x = effective_goal.x, y = effective_goal.y } } }
        state.repath_after_tick = nil
        if AD_path and AD_path.sync_path_renderings then
          AD_path.sync_path_renderings(state)
        end
        return true
      end
      state.path = nil
      clear_final_ring_state(state)
      
      state.repath_after_tick = game.tick + 30
      if not state.is_spider then
        AD_vehicle.brake(state)
      end
      return true
    end

    if state.drive_mode == "convoy" and state.convoy_status == "dispersing" and effective_goal and dist_to_goal > goal_radius and not state.exit_routed then
      state.exit_routed = true
      state.goal = effective_goal
      local bbox = AD_path and AD_path.master_get_expanded_bounding_box and AD_path.master_get_expanded_bounding_box(vehicle, state)
      AD_path.request_path(state, bbox)
      return true
    end

    
    if state.is_awaiting_extension_path or (state.pending_extensions and #state.pending_extensions > 0) then
      if not state.is_spider then
        
        AD_vehicle.brake(state)
      end
      return true
    end

    
    
    
    if AD_path and AD_path.advance_or_consume_waypoint then
      if AD_path.advance_or_consume_waypoint(state, vehicle) then
        return true
      end
    end

    
    AD_vehicle.notify(state, {"AUTODRIVE-messages.arrived"})
    
    state.arrived = game.tick
    
    if AD_vehicle and AD_vehicle.is_helicopter_entity and AD_vehicle.is_helicopter_entity(vehicle) then
      state.land_not_before_tick = math.max(state.land_not_before_tick or 0, game.tick + 600)
    end
    
    local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle) or "ground"
    
    if mtype == "water" then
      state.shore_docking_grace_until = game.tick + 300 
      state.water_stuck = nil
      state.water_near_goal_since = nil
      state.water_stopped_since = nil
      state.hot_aura_ticks = nil
      state.aura_override_ticks = nil
    end
    
    clear_final_ring_state(state, vehicle)
    local arrival_pt = effective_goal or state.goal or state.last_target_goal
    local is_fly_over = (arrival_pt ~= nil) and (not is_landing_target_clear(state, vehicle, arrival_pt))
    state.last_target_goal = state.goal
    state.goal = nil
    state.is_driving = nil
    state.path = nil
    state.is_queue_order = nil
    state.last_queue_click_tick = nil
    state.fly_over_arrival = is_fly_over or nil

    
    local is_spider = state.is_spider or (vehicle and vehicle.valid and vehicle.type == "spider-vehicle")

    
    AD_vehicle.mark_stop_moving(vehicle)
    
    if not is_spider and vehicle and vehicle.valid and vehicle.type == "car" then
      if is_fly_over then
        if AD_vehicle and AD_vehicle.restore_base_friction then
          AD_vehicle.restore_base_friction(vehicle, state)
        end
        if AD_vehicle and AD_vehicle.coast then
          AD_vehicle.coast(state)
        end
      elseif driving.master_hold_vehicle_stop then
        driving.master_hold_vehicle_stop(state, vehicle, true)
      else
        AD_vehicle.stop(state)
      end
    end

    
    local is_continuing = state.is_patrol or (state.patrol_spots and #state.patrol_spots >= 2) or state.follow or state.follow_vehicle_id or (state.escort_followers and next(state.escort_followers) ~= nil) or (state.order_queue and #state.order_queue > 0)
    if not is_continuing and AD_vehicle and AD_vehicle.release_transport_dummy then
      AD_vehicle.release_transport_dummy(vehicle, state)
    end

    
    local is_following_player = state.follow or state.follow_vehicle_id or (state.escort_followers and next(state.escort_followers) ~= nil) or (is_spider and vehicle.follow_target)

    if is_following_player then
      
      state = AD_vehicle.reset_vehicle(state, {keep_passenger = true, keep_dummy = true, keep_follow = true, skip_stop = is_fly_over or nil}) or state
      state.fly_over_arrival = is_fly_over or nil
    elseif state.drive_mode == "convoy" then
      
      if state.is_patrol or (state.patrol_spots and #state.patrol_spots >= 2) then
        
        if AD_driving and AD_driving.convoy and AD_driving.convoy.handle_convoy_arrival then
          AD_driving.convoy.handle_convoy_arrival(state, vehicle)
        end
        state.is_driving = true
        state.arrived = nil
        state.cleanup_after_tick = nil
      else
        local c_id = state.convoy_id
        
        if AD_driving and AD_driving.convoy and AD_driving.convoy.handle_convoy_arrival then
          AD_driving.convoy.handle_convoy_arrival(state, vehicle)
        end
        
        local is_heli = AD_vehicle and AD_vehicle.is_helicopter_entity and AD_vehicle.is_helicopter_entity(vehicle)
        local idle_ticks = is_heli and 600 or 60
        if is_heli then
          state.land_not_before_tick = math.max(state.land_not_before_tick or 0, game.tick + 600)
        end
        
        state = AD_vehicle.reset_vehicle(state, is_fly_over and {skip_stop = true} or nil) or state
        state.convoy_id = nil
        state.convoy_status = nil
        state.convoy_leader = nil
        state.convoy_front = nil
        state.convoy_rear = nil
        state.convoy_slot = nil
        state.yield_to_vehicle_id = nil
        state.departure_tick = nil
        state.drive_mode = "goto_point"
        
        if mod.vehicles and mod.vehicles[state.id] then
          mod.vehicles[state.id].convoy_id = nil
          mod.vehicles[state.id].convoy_status = nil
          mod.vehicles[state.id].convoy_leader = nil
          mod.vehicles[state.id].convoy_front = nil
          mod.vehicles[state.id].convoy_rear = nil
          mod.vehicles[state.id].convoy_slot = nil
          mod.vehicles[state.id].yield_to_vehicle_id = nil
          mod.vehicles[state.id].departure_tick = nil
          mod.vehicles[state.id].drive_mode = "goto_point"
        end
        
        state.touch_push_ticks = nil
        state.hot_aura_ticks = nil
        state.aura_override_ticks = nil
        state.path = nil
        state.goal = nil
        state.is_driving = false
        state.arrived = game.tick
        state.fly_over_arrival = is_fly_over or nil
        state.cleanup_after_tick = game.tick + idle_ticks
        
        if not is_fly_over and vehicle and vehicle.valid then
          if driving.master_hold_vehicle_stop then
            driving.master_hold_vehicle_stop(state, vehicle, true)
          elseif not is_spider and vehicle.type == "car" then
            vehicle.speed = 0
          end
        end
        
        if AD_path and AD_path.remove_path_rendering then
          AD_path.remove_path_rendering(state)
        end
        if AD_path and AD_path.remove_target_rendering then
          AD_path.remove_target_rendering(state)
        end
        
        if mod.vehicles and mod.vehicles[state.id] then
          local vst = mod.vehicles[state.id]
          vst.touch_push_ticks = nil
          vst.hot_aura_ticks = nil
          vst.aura_override_ticks = nil
          vst.path = nil
          vst.goal = nil
          vst.is_driving = false
          vst.arrived = game.tick
          vst.fly_over_arrival = is_fly_over or nil
          vst.cleanup_after_tick = game.tick + idle_ticks
        end
      end
    elseif state.is_patrol then
      
      state.is_driving = true
    else
      
      local is_heli = AD_vehicle and AD_vehicle.is_helicopter_entity and AD_vehicle.is_helicopter_entity(vehicle)
      local idle_ticks = is_heli and 600 or 60
      if is_heli then
        state.land_not_before_tick = math.max(state.land_not_before_tick or 0, game.tick + 600)
      end
      
      if not is_fly_over and vehicle and vehicle.valid then
        if driving.master_hold_vehicle_stop then
          driving.master_hold_vehicle_stop(state, vehicle, true)
        elseif not is_spider and vehicle.type == "car" then
          vehicle.speed = 0
        end
      end
      
      state = AD_vehicle.reset_vehicle(state, is_fly_over and {skip_stop = true} or nil) or state
      state.fly_over_arrival = is_fly_over or nil
      state.cleanup_after_tick = game.tick + idle_ticks
      if mod.vehicles and mod.vehicles[state.id] then
        mod.vehicles[state.id].fly_over_arrival = is_fly_over or nil
        mod.vehicles[state.id].cleanup_after_tick = game.tick + idle_ticks
      end
    end

    return true
  end

  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  local function calculate_navigation_target_speed(state, vehicle, range)
    
    if state.is_spider then
      update_flying_spider_braking_rings(state, vehicle, range)
      return nil
    end

    
    local speed_max = AD_vehicle.get_max_speed(vehicle) or 0
    
    
    local pdata = AD_vehicle and AD_vehicle.master_get_prototype_data and AD_vehicle.master_get_prototype_data(vehicle, state)
    local mtype = (pdata and pdata.mtype) or (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground"
    local is_airplane_takeoff = (state.is_taking_off == true)
    
    if mtype ~= "spider" and mtype ~= "flying" and not is_airplane_takeoff then
      local cap_tiles
      
      if state.drive_mode == "convoy" then
        cap_tiles = (mod.settings and mod.settings.convoy_max_speed_tiles)
                 or ((mod.settings and mod.settings.convoy_max_speed) and (mod.settings.convoy_max_speed / 216.0))
                 or (100.0 / 216.0)
      else
        cap_tiles = (mod.settings and mod.settings.vehicle_max_speed_tiles)
                 or ((mod.settings and mod.settings.vehicle_max_speed) and (mod.settings.vehicle_max_speed / 216.0))
                 or (100.0 / 216.0)
      end
      speed_max = math.min(speed_max, cap_tiles)
    end

    
    local is_escort = (state.drive_mode == "follow_player" or state.drive_mode == "follow_vehicle") or (state.follow ~= nil or state.follow_vehicle_id ~= nil)
    
    if mtype ~= "flying" and (state.drive_mode == "convoy" or is_escort) then
      local group_key
      if state.drive_mode == "convoy" then
        group_key = state.convoy_id or state.group
      elseif is_escort and state.follow_vehicle_id then
        group_key = "escort_vehicle_" .. tostring(state.follow_vehicle_id)
      elseif is_escort and state.follow then
        group_key = "escort_player_" .. tostring(state.follow)
      end

      
      if group_key then
        mod.group_speed_cache = mod.group_speed_cache or {}
        local cache = mod.group_speed_cache[group_key]
        
        if not cache or cache.tick < game.tick - 30 then
          local slowest = speed_max
          local vehicles = mod.vehicles or {}
          local function check_member_speed(v_state)
            if v_state and v_state.entity and v_state.entity.valid then
              local v_speed = AD_vehicle.get_max_speed(v_state.entity)
              if v_speed and v_speed < slowest then slowest = v_speed end
            end
          end

          local cdata = (not is_escort) and state.convoy_id and mod.active_convoys and mod.active_convoys[state.convoy_id]
          local leader_state = is_escort and state.follow_vehicle_id and vehicles[state.follow_vehicle_id]
          local followers = leader_state and leader_state.escort_followers

          if cdata and cdata.vehicles then
            for _, cv in ipairs(cdata.vehicles) do
              local vid = type(cv) == "table" and ((cv.entity and cv.entity.unit_number) or cv.id or cv.unit_number) or cv
              if vid then check_member_speed(vehicles[vid]) end
            end
          elseif followers then
            for fid in pairs(followers) do
              local v_state = vehicles[fid]
              if v_state and v_state.follow_vehicle_id == state.follow_vehicle_id then
                check_member_speed(v_state)
              end
            end
          else
            
            for _, v_state in pairs(vehicles) do
              if v_state then
                local match = false
                if is_escort then
                  match = (state.follow_vehicle_id and v_state.follow_vehicle_id == state.follow_vehicle_id) or (state.follow and v_state.follow == state.follow)
                else
                  match = (v_state.convoy_id and v_state.convoy_id == group_key) or (v_state.group == group_key)
                end
                if match then check_member_speed(v_state) end
              end
            end
          end
          
          mod.group_speed_cache[group_key] = {speed = slowest, tick = game.tick}
          speed_max = slowest
        else
          
          speed_max = math.min(speed_max, cache.speed or speed_max)
        end
      end
    end
    speed_max = speed_max or 0

    
    local has_fuel = true
    if state.last_fuel_check_tick == nil or ((game.tick + vehicle.unit_number) % 60 == 0) then
      state.last_fuel_check_tick = game.tick
      has_fuel = AD_vehicle.has_fuel(vehicle)
      state.cached_has_fuel = has_fuel
    else
      has_fuel = (state.cached_has_fuel ~= false)
    end

    
    if speed_max == 0 or not has_fuel then
      
      AD_vehicle.notify(state, {"AUTODRIVE-messages.no-fuel"})
      AD_vehicle.mark_stop_moving(vehicle)
      AD_vehicle.remove_vehicle(state)
      return nil, true 
    end

    
    AD_vehicle.mark_start_moving(vehicle)
    
    local effective_goal = (state.drive_mode == "convoy" and state.convoy_slot) or state.goal
    
    local dist_to_goal = safe_distance(vehicle.position, effective_goal) or range
    local speed = speed_max

    
    if not is_airplane_takeoff and AD_vehicle and AD_vehicle.calculate_cornering_target_speed then
      speed = AD_vehicle.calculate_cornering_target_speed(vehicle, state, speed)
    end

    
    local is_final_approach = (not state.is_patrol)
                           and (not state.order_queue or #state.order_queue == 0)
    local fixed_lookahead = (not state.is_taking_off and (state.is_patrol or is_final_approach))
      and ((driving.master_get_fixed_lookahead_distance and driving.master_get_fixed_lookahead_distance(vehicle, state)) or 15.0)
      or nil
    local brake_scan_limit = fixed_lookahead and (fixed_lookahead + 6.0) or nil

    
    local wait_target_wpt, dist_to_wait_wpt = find_upcoming_wait_waypoint(state, vehicle, brake_scan_limit)

    
    local is_approaching_wait_wpt = (wait_target_wpt ~= nil)
    local is_actively_braking = false
    local rings = (not state.is_taking_off and driving.master_get_final_approach_rings)
                and driving.master_get_final_approach_rings(vehicle, state, mtype)
                 or nil
    local ring_horizon = math.max(brake_scan_limit or 0, (rings and rings.r1) or 0)

    
    if not state.is_taking_off and ring_horizon > 0 and (is_final_approach or is_approaching_wait_wpt) and (effective_goal or wait_target_wpt) then
      local target_pt = is_approaching_wait_wpt and wait_target_wpt or effective_goal
      local can_land_here = is_landing_target_clear(state, vehicle, target_pt, pdata)
      if can_land_here and (is_approaching_wait_wpt or dist_to_goal <= ring_horizon) then
        local dist_to_tgt = (is_approaching_wait_wpt and dist_to_wait_wpt)
                         or (driving.master_calculate_path_distance and driving.master_calculate_path_distance(vehicle.position, state.path, target_pt, ring_horizon))
                         or dist_to_goal
        local cur_v_spd = math.abs(vehicle.speed or 0)
        local target_end_spd = 0.0
        local v_decel, in_braking_zone = driving.master_calculate_deceleration_limit(vehicle, cur_v_spd, dist_to_tgt, target_end_spd, 0.0, state, fixed_lookahead)

        local ring_cap, in_inner_ring, is_ring_overspeed, _, hard_cap = nil, false, false, nil, nil
        if rings and driving.master_evaluate_ring_speed_cap then
          ring_cap, in_inner_ring, is_ring_overspeed, _, hard_cap = driving.master_evaluate_ring_speed_cap(dist_to_tgt, cur_v_spd, rings)
          state.active_ring_cap = ring_cap
          state.active_ring_hard_cap = hard_cap
          state.active_ring_r1 = rings.r1
          state.active_ring_r_core = rings.r_core
          state.active_ring_overspeed = is_ring_overspeed
          state.in_final_docking_ring = in_inner_ring
        else
          clear_final_ring_state(state)
        end

        if in_braking_zone and v_decel and (v_decel < speed or dist_to_tgt <= 3.0 or in_inner_ring) then
          is_actively_braking = true
          state.dist_to_stop_target = dist_to_tgt
          
          local min_floor = in_inner_ring and 0.0 or ((mtype ~= "flying") and (5.0 / 216.0) or target_end_spd)
          local arrival_limit = math.max(min_floor, v_decel)
          if ring_cap then
            arrival_limit = math.min(arrival_limit, ring_cap)
          end
          speed = math.min(speed, arrival_limit)
        elseif ring_cap then
          state.dist_to_stop_target = dist_to_tgt
          if is_ring_overspeed or in_inner_ring then
            is_actively_braking = true
          end
          speed = math.min(speed, ring_cap)
        else
          state.dist_to_stop_target = nil
        end
      else
        state.dist_to_stop_target = nil
        clear_final_ring_state(state)
      end
    else
      state.dist_to_stop_target = nil
      clear_final_ring_state(state)
    end

    if state.is_cornering_braking then
      is_actively_braking = true
    end

    
    if not state.is_spider and state.path and state.path[1] then
      local wpt = get_pos(state.path[1])
      if wpt and wpt.x and wpt.y and vehicle and vehicle.valid and vehicle.position then
        local dx = wpt.x - vehicle.position.x
        local dy = wpt.y - vehicle.position.y
        
        local target_orient = (math.atan2(dx, -dy) / (2 * math.pi)) % 1.0
        if state.sep and state.sep.bias and state.sep.tick == game.tick then
          target_orient = (target_orient + state.sep.bias) % 1.0
        end
        local diff = (target_orient - vehicle.orientation + 0.5) % 1.0 - 0.5
        local abs_diff = math.abs(diff)
        
        
        local is_air_or_amph_takeoff = (mtype == "flying") or (mtype == "amphibious" and state.is_taking_off == true)
        if is_air_or_amph_takeoff then
          local is_airplane_ent = (pdata and pdata.is_airplane) or (mtype == "amphibious" and state.is_taking_off == true)
          local air_turn_min = is_airplane_ent
            and ((AD_path and AD_path.get_airplane_min_turn_speed and AD_path.get_airplane_min_turn_speed())
                 or math.max(0.28, ((settings and settings.global and settings.global["raven2-liftoff-speed"] and settings.global["raven2-liftoff-speed"].value / 215.0) or (50.0 / 215.0)) * 1.15))
             or 0.15
          if abs_diff > 0.25 then
            speed = math.min(speed, air_turn_min)
          elseif abs_diff > 0.125 then
            speed = math.min(speed, math.max(air_turn_min, 0.35))
          end

          if mtype == "flying" and driving.master_get_turn_profile then
            local DUBINS_ARC_SPEED_FACTOR = 0.65
            local profile = driving.master_get_turn_profile(vehicle, state, nil, pdata)
            local omega = profile and profile.turn_rate_rad or 0.0
            if omega > 0.0 then
              local cur_spd = math.abs(vehicle.speed or 0.0)
              local wpt_node = state.path[1]
              if wpt_node and wpt_node.is_dubins_arc and wpt_node.arc_radius then
                local v_arc_cap = math.max(air_turn_min, wpt_node.arc_radius * omega * DUBINS_ARC_SPEED_FACTOR)
                speed = math.min(speed, v_arc_cap)
              elseif #state.path > 1 and driving.master_get_braking_distance and driving.master_calculate_deceleration_limit then
                local brake_horizon = driving.master_get_braking_distance(vehicle, cur_spd, air_turn_min, state) + 8.0
                local cum_dist = safe_distance(vehicle.position, wpt) or 0.0
                local prev_pos = wpt
                for i = 2, #state.path do
                  local node = state.path[i]
                  local npos = get_pos(node)
                  if not (npos and prev_pos) then break end
                  cum_dist = cum_dist + (safe_distance(prev_pos, npos) or 0.0)
                  if cum_dist > brake_horizon then
                    break
                  end
                  if node and node.is_dubins_arc and node.arc_radius then
                    local v_arc_cap = math.max(air_turn_min, node.arc_radius * omega * DUBINS_ARC_SPEED_FACTOR)
                    local v_decel, in_zone = driving.master_calculate_deceleration_limit(vehicle, cur_spd, cum_dist, v_arc_cap, 0.0, state, brake_horizon)
                    if in_zone and v_decel then
                      speed = math.min(speed, math.max(v_arc_cap, v_decel))
                    end
                    break
                  end
                  prev_pos = npos
                end
              end
            end
          end
        else
          if abs_diff > 0.25 then
            speed = math.min(speed, 0.05)
          elseif abs_diff > 0.125 then
            speed = math.min(speed, 0.12)
          end
        end
      end
    end

    
    if is_escort and state.target_speed and state.target_speed >= 0 then
      speed = math.min(speed, state.target_speed)
    elseif not is_escort and state.target_speed then
      state.target_speed = nil
    end

    
    local sep = state.sep
    if sep and sep.cap and sep.tick == game.tick and sep.cap < speed then
      speed = sep.cap
    end

    return speed, false, is_actively_braking
  end

  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  local function check_waypoint_advance(state, vehicle, range, waypoint)
    
    local wpt_pos = (waypoint and (waypoint.position or (waypoint.x and waypoint))) or (state.path and state.path[1] and (state.path[1].position or state.path[1]))
    
    local is_follow = (state.drive_mode == "follow_player") or (state.follow ~= nil)
    
    local pdata = AD_vehicle and AD_vehicle.master_get_prototype_data and AD_vehicle.master_get_prototype_data(vehicle, state)
    local mtype = (pdata and pdata.mtype) or (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground"
    local is_spider = state.is_spider or (pdata and pdata.is_spider) or (vehicle and vehicle.valid and vehicle.type == "spider-vehicle")
    local water_dock_timed_out = false
    
    local approach_radius = 1.2
    if mtype == "flying" then
      
      local mult = (AD_path and AD_path.FLYING_POINT_RADIUS_MULT) or 0.5
      if state.path and #state.path == 1 then
        
        local max_final_r = (state.locked_airplane_route and state.landing_start) and 5.5 or 10.0
        approach_radius = math.max(3.5, math.min(max_final_r, (vehicle.speed and math.abs(vehicle.speed) * 8.0) or 4.0))
      else
        local cur_spd = (vehicle and vehicle.valid and vehicle.speed and math.abs(vehicle.speed)) or 0
        state.top_speed = math.max(state.top_speed or 0, cur_spd)
        
        local rot_speed = (pdata and pdata.rotation_speed) or 0.015
        local v_eff = math.max(cur_spd, 0.4)
        
        local r_turn = v_eff / (rot_speed * 6.283)
        local base_pickup = 0.5 * r_turn + (cur_spd * 8.0)
        approach_radius = math.max(5.0 * mult, math.min(20.0 * mult, base_pickup * mult))
      end
    elseif is_spider then
      
      if state.drive_mode == "convoy" and state.path and #state.path == 1 then
        approach_radius = 2.5
      else
        approach_radius = (state.path and #state.path == 1) and 0.5 or 3.0
      end
    elseif mtype == "water" then
      
      local _, _, v_size = AD_vehicle and AD_vehicle.master_get_vehicle_buffer and AD_vehicle.master_get_vehicle_buffer(vehicle, state)
      local v_radius = (v_size and v_size / 2.0) or (state.radius or 1.5)
      local dock_radius = math.max(6.0, v_radius + 3.5)
      local target_goal = (state.drive_mode == "convoy" and state.convoy_slot) or state.goal
      local dist_to_goal = safe_distance(vehicle.position, target_goal) or range

      
      if dist_to_goal <= dock_radius then
        state.water_near_goal_since = state.water_near_goal_since or game.tick
        local is_stopped = math.abs(vehicle.speed or 0) < 0.012
        if is_stopped then
          state.water_stopped_since = state.water_stopped_since or game.tick
        else
          state.water_stopped_since = nil
        end
        local elapsed = game.tick - state.water_near_goal_since
        local stopped_elapsed = state.water_stopped_since and (game.tick - state.water_stopped_since) or 0
        
        if (is_stopped and stopped_elapsed >= 25) or (elapsed >= 180) then
          approach_radius = dock_radius
          water_dock_timed_out = true
        else
          approach_radius = (state.path and #state.path == 1) and ((is_follow or state.is_patrol) and 2.0 or 0.8) or 2.0
        end
      else
        state.water_near_goal_since = nil
        state.water_stopped_since = nil
        approach_radius = (state.path and #state.path == 1) and ((is_follow or state.is_patrol) and 2.0 or 0.8) or 2.0
      end
    elseif state.path and #state.path == 1 then
      
      local is_stopped = math.abs(vehicle.speed or 0) < 0.05
      if state.drive_mode == "convoy" then
        if (is_stopped and range <= 4.0) or range <= 2.2 then
          approach_radius = 4.2
        else
          approach_radius = 1.8
        end
      else
        approach_radius = (is_follow or state.is_patrol) and 2.0 or 1.8
      end
    else
      
      approach_radius = (state.path and #state.path > 1) and math.max(1.8, (vehicle.speed or 0) * 3.0) or 0.8
    end

    
    local is_stuck = (state.stuck_level and state.stuck_level >= 300)
                  or (state.stuck_points and state.stuck_points > 0)
                  or (state.stuck_ticks and state.stuck_ticks > 30)
                  or state.is_rescue_routing
    if is_stuck then
      state.expanded_pickup_until = game.tick + 150
    end

    
    if state.expanded_pickup_until and state.expanded_pickup_until > game.tick then
      if state.path and #state.path > 1 then
        approach_radius = math.max(approach_radius, 4.2)
      else
        approach_radius = math.max(approach_radius, 2.2)
      end
    end

    
    local first_seg = state.path and state.path[1]
    local is_wait_wpt = false
    local wait_target_item = nil
    local waypoints = state.loop_waypoints or state.patrol_spots
    local cdata = nil
    if state.drive_mode == "convoy" and state.convoy_id and mod.active_convoys and mod.active_convoys[state.convoy_id] then
      cdata = mod.active_convoys[state.convoy_id]
      waypoints = cdata.patrol_targets or waypoints
    end
    local container = cdata or state

    
    if state.is_patrol and first_seg and (first_seg.is_loop_waypoint or first_seg.waypoint_id or first_seg.waypoint_idx or first_seg.target_idx) then
      local check_wpt = resolve_waypoint(container, first_seg.waypoint_id, first_seg.waypoint_idx or first_seg.target_idx or state.loop_index or 1, waypoints) or first_seg
      if check_wpt and check_wpt.wait_seconds and check_wpt.wait_seconds > 0 then
        is_wait_wpt = true
        wait_target_item = check_wpt
      end
    end

    
    if not is_wait_wpt and state.is_patrol and state.path and #state.path == 1 then
      local check_wpt = resolve_waypoint(container, state.target_waypoint_id, state.loop_index or 1, waypoints)
      if check_wpt and check_wpt.wait_seconds and check_wpt.wait_seconds > 0 then
        is_wait_wpt = true
        wait_target_item = check_wpt
      end
    end

    
    local is_overshot = false
    local forward_dot = nil
    local max_overshot_dist = (mtype == "flying") and 10.0 or 4.0
    if (mtype == "ground" or mtype == "water") and state.sep and state.sep.tick == game.tick and math.abs(state.sep.bias or 0) > 0.02
       and state.path and #state.path > 1 then
      max_overshot_dist = 9.0
    end
    local allow_spider_rings = is_spider and (mtype == "flying")
    if (not is_spider or allow_spider_rings) and vehicle.orientation and wpt_pos and wpt_pos.x and vehicle.position then
      local rad = vehicle.orientation * 2 * math.pi
      local vx = math.sin(rad)
      local vy = -math.cos(rad)
      if (vehicle.speed or 0) < 0 then
        vx = -vx
        vy = -vy
      end
      local dx = wpt_pos.x - vehicle.position.x
      local dy = wpt_pos.y - vehicle.position.y
      
      forward_dot = dx * vx + dy * vy
    end
    local cur_speed = math.abs(vehicle.speed or 0)
    local has_more_orders = state.order_queue and #state.order_queue > 0
    local is_final_seg = (state.path and #state.path <= 1) and (not state.is_patrol) and (not has_more_orders)
    local has_expanded_pickup = state.expanded_pickup_until and state.expanded_pickup_until > game.tick
    local can_land_at_wpt = is_landing_target_clear(state, vehicle, wpt_pos, pdata)

    if mtype == "flying" then
      
      if pdata and pdata.is_airplane and (is_final_seg or is_wait_wpt) and (can_land_at_wpt or (state.locked_airplane_route and state.landing_start)) then
        state.closest_range = nil
      elseif state.locked_airplane_route and state.landing_start and state.path and #state.path <= 2 then
        state.closest_range = nil
      elseif not state.closest_range or range < state.closest_range then
        state.closest_range = range
      elseif state.closest_range <= 8.0 and range > state.closest_range + 0.6 then
        is_overshot = true
      end
    elseif not is_spider and range < max_overshot_dist and forward_dot ~= nil then
      local overshot_threshold = (state.path and #state.path <= 1 and range <= 2.5) and 0.0 or -0.3
      
      if forward_dot < overshot_threshold then
        is_overshot = true
      end
    end

    
    local should_advance = false
    local rings = ((not is_spider or allow_spider_rings) and not state.is_taking_off and can_land_at_wpt and driving.master_get_final_approach_rings)
                and driving.master_get_final_approach_rings(vehicle, state, mtype)
                 or nil
    local use_final_ring_docking = (rings ~= nil) and (is_final_seg or is_wait_wpt) and (not has_expanded_pickup) and (not water_dock_timed_out)

    if use_final_ring_docking then
      if range <= rings.r3 then
        state.final_ring_ticks = (state.final_ring_ticks or 0) + 1
        if cur_speed > 0.015 then
          state.final_ring_had_motion = true
        end
        if not state.final_closest_range or range < state.final_closest_range then
          state.final_closest_range = range
        end

        local is_perigee = false
        if cur_speed > 0.015 and state.final_ring_ticks >= 2 then
          if (forward_dot ~= nil and forward_dot <= 0.0) or (state.final_closest_range and range > state.final_closest_range + 0.15) then
            is_perigee = true
          end
        end

        if is_wait_wpt then
          if (range <= rings.r_core and cur_speed <= 0.05)
             or (state.final_ring_had_motion and state.final_ring_ticks >= 5 and cur_speed <= 0.05)
             or is_perigee then
            should_advance = true
          end
        else
          if (range <= rings.r_core)
             or (state.final_ring_had_motion and state.final_ring_ticks >= 5 and cur_speed <= 0.015)
             or is_perigee then
            should_advance = true
          end
        end
      else
        state.final_closest_range = nil
        state.final_ring_ticks = nil
        state.final_ring_had_motion = nil
      end
    elseif is_wait_wpt then
      
      local spider_at_stop = is_spider and (range <= 2.0 or range <= approach_radius)
      if ((cur_speed <= 0.05 or is_spider) and (range <= 2.5 or spider_at_stop)) or (not can_land_at_wpt and range < approach_radius) or is_overshot then
        should_advance = true
      end
    else
      
      if range < approach_radius or is_overshot then
        should_advance = true
      end
    end

    
    if should_advance then
      state.closest_range = nil
      state.dist_to_stop_target = nil
      
      if (state.path and #state.path <= 1) or is_wait_wpt then
        clear_final_ring_state(state, vehicle)
        state.water_near_goal_since = nil
        state.water_stopped_since = nil
        if state.path and #state.path <= 1 then
          state.has_reached_final_segment = true
        end
        if can_land_at_wpt and vehicle and vehicle.valid then
          if vehicle.type == "car" then
            vehicle.speed = 0
            cur_speed = 0
          end
          if driving.master_hold_vehicle_stop then
            driving.master_hold_vehicle_stop(state, vehicle, true)
            cur_speed = 0
          end
        end
      end
      
      local popped = AD_path.remove_path_segment(state)
      
      if popped and popped.is_throat_out then
        if state.drive_mode == "convoy" then
          state.convoy_status = "dispersing"
          state.yield_to_vehicle_id = nil
          state.departure_tick = nil
        end
      end
      
      local is_loop_entry = popped and (popped.is_loop_waypoint or popped.is_patrol or popped.is_loop_leg or (popped.waypoint_idx and popped.waypoint_idx >= 1))
      if state.is_patrol and (state.in_patrol_approach or is_loop_entry) then
        local cdata = state.drive_mode == "convoy" and state.convoy_id and mod.active_convoys and mod.active_convoys[state.convoy_id]
        if is_loop_entry then
          state.in_patrol_approach = nil
          
          if state.path and #state.path > 0 then
            local p_idx = 1
            while p_idx <= #state.path do
              if state.path[p_idx] and state.path[p_idx].is_patrol_approach then
                local rem_pt = table.remove(state.path, p_idx)
                if rem_pt and AD_path and AD_path.release_path_point then
                  AD_path.release_path_point(rem_pt, state.id)
                end
              else
                p_idx = p_idx + 1
              end
            end
          end
          
          if cdata then
            local any_approaching = false
            if cdata.vehicles and #cdata.vehicles > 1 then
              for _, vid in ipairs(cdata.vehicles) do
                local vst = mod.vehicles and mod.vehicles[vid]
                if vst and vst.in_patrol_approach then
                  any_approaching = true
                  break
                end
              end
            end
            if not any_approaching then
              cdata.in_patrol_approach = nil
              if AD_path and AD_path.clear_patrol_approach_renderings then
                AD_path.clear_patrol_approach_renderings(cdata)
              end
            end
          else
            if AD_path and AD_path.clear_patrol_approach_renderings then
              AD_path.clear_patrol_approach_renderings(state)
            end
          end
        end
      end
      
      if state.drive_mode ~= "convoy" and state.is_patrol and popped and (popped.is_loop_waypoint or is_wait_wpt) then
        local cur_wpt = wait_target_item or resolve_waypoint(state, popped and popped.waypoint_id, state.loop_index or 1, waypoints)
        
        if cur_wpt and cur_wpt.wait_seconds and cur_wpt.wait_seconds > 0 then
          
          if cur_speed <= 0.05 or is_spider then
            state.waypoint_wait_until_tick = game.tick + (cur_wpt.wait_seconds * 60)
            state.waypoint_waiting_pos = { x = vehicle.position.x, y = vehicle.position.y }
            if driving.master_hold_vehicle_stop then
              driving.master_hold_vehicle_stop(state, vehicle, true)
            elseif not is_spider and vehicle and vehicle.valid and vehicle.type == "car" then
              vehicle.speed = 0
            end
            if is_spider and AD_vehicle and AD_vehicle.sync_spider_autopilot then
              AD_vehicle.sync_spider_autopilot(state, vehicle)
            end
          end
        end
        
        if waypoints and #waypoints > 0 then
          local w_idx = popped.waypoint_idx or state.loop_index or 1
          
          if not state.patrol_finalized and #waypoints >= 2 and w_idx and w_idx >= (#waypoints - 1) then
            state.reached_penultimate_waypoint = true
            if (game.tick - (state.last_patrol_click_tick or 0)) >= 120 then
              if AD_path and AD_path.finalize_patrol then
                AD_path.finalize_patrol(state, vehicle)
              else
                state.patrol_finalized = true
              end
            end
          end

          
          local vid = state.id or (vehicle and vehicle.valid and vehicle.unit_number)
          local next_node_id, next_node = nil, nil
          if vid and AD_path and AD_path.master_advance_vehicle_target then
            next_node_id, next_node = AD_path.master_advance_vehicle_target(vid)
          end

          
          local next_w_idx = (w_idx % #waypoints) + 1
          state.loop_index = next_w_idx
          local next_wpt = next_node or waypoints[next_w_idx]
          if next_wpt then
            state.target_waypoint_id = next_node_id or next_wpt.id
            state.goal = { x = next_wpt.x, y = next_wpt.y }
            state.last_target_goal = state.goal
            state.active_destination = state.goal
            if AD_path and AD_path.render_target then
              AD_path.render_target(state)
            end
          end
        end
        
        if state.patrol_finalized and AD_path and AD_path.replenish_patrol_buffer then
          AD_path.replenish_patrol_buffer(state, vehicle)
        end
      
      elseif state.drive_mode == "convoy" and state.convoy_id and popped and (popped.is_loop_waypoint or is_wait_wpt) then
        local cdata = mod.active_convoys and mod.active_convoys[state.convoy_id]
        if cdata and cdata.is_patrol and (state.id == cdata.leader_id) then
          local targets = cdata.patrol_targets
          local cur_wpt = wait_target_item or resolve_waypoint(cdata, popped and popped.waypoint_id, state.loop_index or 1, targets)
          
          if cur_wpt and cur_wpt.wait_seconds and cur_wpt.wait_seconds > 0 then
            if cur_speed <= 0.05 or is_spider then
              state.waypoint_wait_until_tick = game.tick + (cur_wpt.wait_seconds * 60)
              cdata.waypoint_wait_until_tick = state.waypoint_wait_until_tick
              state.waypoint_waiting_pos = { x = vehicle.position.x, y = vehicle.position.y }
              if not is_spider and vehicle and vehicle.valid then
                vehicle.speed = 0
              end
              driving.master_hold_vehicle_stop(state, vehicle, true)
              if is_spider and AD_vehicle and AD_vehicle.sync_spider_autopilot then
                AD_vehicle.sync_spider_autopilot(state, vehicle)
              end
            end
          end

          
          local next_node_id, next_node = nil, nil
          if AD_path and AD_path.master_advance_convoy_target then
            next_node_id, next_node = AD_path.master_advance_convoy_target(state.convoy_id)
          end

          
          local t_idx = popped.waypoint_idx or popped.target_idx or state.loop_index or 1
          if targets and #targets > 0 then
            local next_t_idx = (t_idx % #targets) + 1
            state.loop_index = next_t_idx
            local next_wpt = next_node or targets[next_t_idx]
            if next_wpt then
              state.target_waypoint_id = next_node_id or next_wpt.id
              cdata.target_waypoint_id = state.target_waypoint_id
            end
          end
          
          if not cdata.patrol_finalized and targets and #targets >= 2 and t_idx and t_idx >= (#targets - 1) then
            cdata.reached_penultimate_waypoint = true
            state.reached_penultimate_waypoint = true
            if (game.tick - (cdata.last_patrol_click_tick or 0)) >= 120 then
              if AD_driving and AD_driving.convoy and AD_driving.convoy.finalize_convoy_patrol then
                AD_driving.convoy.finalize_convoy_patrol(cdata)
              else
                cdata.patrol_finalized = true
              end
            end
          end
          
          if cdata.patrol_finalized and AD_driving and AD_driving.convoy and AD_driving.convoy.replenish_convoy_patrol_buffer then
            AD_driving.convoy.replenish_convoy_patrol_buffer(cdata)
          end
        end
      end
      
      local is_spider_ent = state.is_spider or (vehicle and vehicle.valid and vehicle.type == "spider-vehicle")
      if is_spider_ent and AD_vehicle and AD_vehicle.sync_spider_autopilot then
        AD_vehicle.sync_spider_autopilot(state, vehicle)
      end
      return true
    end

    return false
  end

  
  
  
  
  local function update_steering_orientation(state, vehicle, waypoint, range)
    local target_pos = get_pos(waypoint) or waypoint
    if not (target_pos and target_pos.x and target_pos.y and vehicle and vehicle.valid and vehicle.position) then
      return
    end
    if driving.master_apply_steering then
      driving.master_apply_steering(state, vehicle, target_pos)
    end
  end

  
  
  
  
  
  
  
  
  
  
  
  
  
  
  local function apply_throttle_and_braking(state, vehicle, target_speed, is_braking_to_stop)
    
    if state.is_spider then return end
    
    local pdata = AD_vehicle and AD_vehicle.master_get_prototype_data and AD_vehicle.master_get_prototype_data(vehicle, state)
    local mtype = (pdata and pdata.mtype) or (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground" 
    local speed_max = (AD_vehicle and AD_vehicle.get_max_speed and AD_vehicle.get_max_speed(vehicle)) or 1.0 

    
    local ring_clamped = false
    if not state.is_taking_off and state.active_ring_cap and driving.master_clamp_ring_overspeed then
      ring_clamped = driving.master_clamp_ring_overspeed(vehicle, state, state.active_ring_cap, state.active_ring_hard_cap)
    end

    
    
    
    local speed_floor = (state.in_final_docking_ring and not state.is_taking_off)
                      and 0.0
                       or (is_braking_to_stop and (5.0 / 216.0) or (10.0 / 216.0))
    if state.sep and state.sep.cap and state.sep.tick == game.tick then
      speed_floor = math.min(speed_floor, state.sep.cap)
    end
    if speed_max > 0 then
      speed_floor = math.min(speed_floor, speed_max)
    end
    if target_speed and target_speed > 0 then
      target_speed = math.max(speed_floor, target_speed)
    end

    
    local cur_v_speed = math.abs(vehicle.speed or 0)
    local prev_v_speed = state.last_v_speed or cur_v_speed
    local instant_delta_v = math.max(0, cur_v_speed - prev_v_speed)
    state.last_v_speed = cur_v_speed

    
    if not ring_clamped and vehicle.riding_state and vehicle.riding_state.direction == defines.riding.direction.straight and (vehicle.riding_state.acceleration == defines.riding.acceleration.braking or vehicle.riding_state.acceleration == defines.riding.acceleration.reversing) then
      if prev_v_speed > cur_v_speed and cur_v_speed > 0.03 then
        local sample_decel = prev_v_speed - cur_v_speed
        if sample_decel >= 0.00015 and sample_decel <= 0.015 then
          state.dynamic_decel = state.dynamic_decel and (state.dynamic_decel * 0.90 + sample_decel * 0.10) or sample_decel
        end
      end
    end

    
    local inertia_delta_v = state.inertia_delta_v and (state.inertia_delta_v * 0.65 + instant_delta_v * 0.35) or instant_delta_v
    state.inertia_delta_v = inertia_delta_v

    
    local predicted_speed = cur_v_speed + (inertia_delta_v * 1.5)
    
    local coast_threshold = math.max(0.012, inertia_delta_v * 1.2)

    
    local should_stop_hard = (target_speed and target_speed <= 0.001)
    local dist = state.dist_to_stop_target

    local steer_flags = (state.steering_direction ~= nil) and { direction = state.steering_direction } or nil
    if state.is_turning_in_place then
      state.driving_action = "stop"
      driving.master_hold_vehicle_stop(state, vehicle, true, {
        direction = state.steering_direction,
        keep_steering = true,
      })
      return
    end
    if state.steering_needs_crawl and (not state.dist_to_stop_target or state.dist_to_stop_target > (state.active_ring_r_core or 0.5)) then
      target_speed = math.max(target_speed or 0.0, 0.05)
    end

    local is_grounded_airplane = (pdata and pdata.is_airplane) and (mtype ~= "flying") and (not state.is_taking_off)
    local upper_tol = is_grounded_airplane
                  and 0.005
                   or ((target_speed and target_speed < (speed_max - 0.01)) and 0.01 or 0.05)

    if is_braking_to_stop then
      
      local r_core_stop = state.active_ring_r_core or 1.0
      local should_hold_stop = false
      if state.in_final_docking_ring and not state.is_taking_off then
        should_hold_stop = (dist and dist <= r_core_stop and cur_v_speed <= 0.025)
                        or (cur_v_speed <= 0.005 and target_speed and target_speed <= 0.005)
      else
        should_hold_stop = (cur_v_speed <= 0.025 and dist and dist <= 1.0)
                        or (cur_v_speed <= 0.01 and target_speed and target_speed <= 0.01)
      end
      if should_hold_stop and not state.steering_needs_crawl then
        state.driving_action = "stop"
        driving.master_hold_vehicle_stop(state, vehicle, true)
      elseif cur_v_speed > (target_speed or 0) then
        state.driving_action = "brake"
        driving.master_brake_to_speed(state, vehicle, target_speed, dist, false, steer_flags)
      elseif cur_v_speed < (target_speed or 0) - 0.01 then
        state.driving_action = "accelerate"
        AD_vehicle.accelerate(state, steer_flags)
        if mtype == "flying" and driving.master_restore_flying_friction then
          driving.master_restore_flying_friction(vehicle, state, pdata)
        end
      else
        state.driving_action = "coast"
        AD_vehicle.coast(state, steer_flags)
      end
    
    elseif should_stop_hard then
      state.driving_action = "stop"
      driving.master_brake_to_speed(state, vehicle, 0.0, nil, true, steer_flags)
    
    elseif cur_v_speed > (target_speed + upper_tol) then
      state.driving_action = "brake"
      driving.master_brake_to_speed(state, vehicle, target_speed, dist, false, steer_flags)
    
    elseif predicted_speed >= target_speed or (cur_v_speed >= target_speed - coast_threshold and cur_v_speed <= target_speed + upper_tol) then
      state.driving_action = "coast"
      AD_vehicle.coast(state, steer_flags)
    
    elseif cur_v_speed < target_speed then
      state.driving_action = "accelerate"
      AD_vehicle.accelerate(state, steer_flags)
      if mtype == "flying" and driving.master_restore_flying_friction then
        driving.master_restore_flying_friction(vehicle, state, pdata)
      end
    
    else
      state.driving_action = "coast"
      AD_vehicle.coast(state, steer_flags)
    end
  end

  
  
  
  
  
  
  
  
  
  
  
  
  driving.handle_navigation = function(state, vehicle)
    
    if not next(state.path) then
      return handle_arrival_and_orders(state, vehicle)
    end
    if state.fly_over_arrival then
      state.fly_over_arrival = nil
    end

    
    if state.is_patrol and state.patrol_finalized and AD_path and AD_path.replenish_patrol_buffer then
      if not state.last_patrol_buffer_tick or (game.tick - state.last_patrol_buffer_tick) >= 20 then
        state.last_patrol_buffer_tick = game.tick
        AD_path.replenish_patrol_buffer(state, vehicle)
      end
    end

    
    if state.needs_start_prune then
      state.needs_start_prune = nil
      if state.path and #state.path >= 2 and AD_path and AD_path.prune_path_to_nearest_waypoint then
        state.path = AD_path.prune_path_to_nearest_waypoint(state.path, vehicle, state)
      end
    end

    
    local waypoint = (state.path[1] and state.path[1].position) or state.path[1]
    local range = safe_distance(waypoint, vehicle.position) or 0

    
    local is_spider = state.is_spider or (vehicle and vehicle.valid and vehicle.type == "spider-vehicle")
    if is_spider and AD_vehicle and AD_vehicle.sync_spider_autopilot then
      AD_vehicle.sync_spider_autopilot(state, vehicle)
    end

    
    local nav_mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle) or "ground"
    local is_takeoff = (state.is_taking_off == true)
    if driving.separation and not is_spider and (nav_mtype == "ground" or nav_mtype == "water") and not is_takeoff and waypoint and waypoint.x then
      if driving.separation.update(state, vehicle, waypoint, range) then
        return true
      end
    elseif state.sep then
      state.sep.bias = 0
      state.sep.cap = nil
    end

    
    local target_speed, out_of_fuel, is_approaching_wait_wpt = calculate_navigation_target_speed(state, vehicle, range)
    
    if out_of_fuel then return true end

    state.nav_target_speed = target_speed
    state.is_actively_braking = is_approaching_wait_wpt

    
    if check_waypoint_advance(state, vehicle, range, waypoint) then
      return true
    end

    
    update_steering_orientation(state, vehicle, waypoint, range)

    
    if target_speed then
      apply_throttle_and_braking(state, vehicle, target_speed, is_approaching_wait_wpt)
    end

    return false
  end

end
