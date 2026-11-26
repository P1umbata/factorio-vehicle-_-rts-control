return function(common_vehicle)
  
  
  
  common_vehicle.calculate_cornering_target_speed = function(vehicle, state, speed_max)
    if not (vehicle and vehicle.valid and state and speed_max and speed_max > 0) then
      return speed_max or 0
    end

    
    local pdata = (common_vehicle.master_get_prototype_data and common_vehicle.master_get_prototype_data(vehicle, state))
    local mtype = (pdata and pdata.mtype) or (common_vehicle.master_get_vehicle_movement_type and common_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground"
    if mtype == "flying" or (pdata and pdata.is_spider) or state.is_spider or vehicle.type == "spider-vehicle" then
      return speed_max
    end

    local path = state.path
    local path_idx = 1

    
    if not (path and #path >= 1) then
      return speed_max
    end

    local p0 = vehicle.position
    local target_wpt = path[1]
    local p1 = target_wpt and (target_wpt.position or target_wpt)
    if not p1 then return speed_max end

    
    local u_x = p1.x - p0.x
    local u_y = p1.y - p0.y
    local len_u = math.sqrt(u_x * u_x + u_y * u_y)

    if len_u < 0.1 then
      return speed_max
    end

    
    local rot_speed = (pdata and pdata.rotation_speed) or 0.015
    local weight = (pdata and pdata.weight) or 1000.0
    local rot_factor = (pdata and pdata.rot_factor) or math.min(1.0, rot_speed / 0.025)

    
    local min_turn_speed = math.max(5.0 / 216.0, speed_max * rot_factor * 0.05)

    
    
    local orient_rad = (vehicle.orientation or 0) * 2 * math.pi
    local h_x = math.sin(orient_rad)
    local h_y = -math.cos(orient_rad)
    local dot_heading = (h_x * u_x + h_y * u_y) / len_u
    dot_heading = math.max(-1.0, math.min(1.0, dot_heading))
    local norm_heading = math.max(0.0, dot_heading)
    local k_heading = 0.1 + 0.9 * (norm_heading * norm_heading)

    local d_to_turn = AD_calc and AD_calc.get_distance and AD_calc.get_distance(p0, p1) or len_u
    local entry_speed = speed_max

    
    local target_wpt = path[path_idx]
    if target_wpt and target_wpt.turn_factor == nil and AD_path and AD_path.annotate_path_curvature then
      AD_path.annotate_path_curvature(path, vehicle, state)
    end

    local current_speed = (vehicle.speed >= 0) and vehicle.speed or math.abs(vehicle.speed)
    local min_ahead_limit = speed_max

    
    local pdata = (common_vehicle.master_get_prototype_data and common_vehicle.master_get_prototype_data(vehicle, state))
    local hull_half = (pdata and (pdata.height or pdata.size) and ((pdata.height or pdata.size) * 0.5)) or 1.5

    local function get_wpt_margin(wpt)
      if wpt and wpt.is_gate_zone then
        return math.max(4.0, current_speed * 25.0) + hull_half
      end
      return 0.0
    end

    local is_in_braking = false

    
    local max_lookahead, v_max_fuel = 15.0, speed_max
    if AD_driving and AD_driving.master_get_fixed_lookahead_distance then
      max_lookahead, v_max_fuel = AD_driving.master_get_fixed_lookahead_distance(vehicle, state)
    end
    local max_gate_margin = math.max(4.0, (v_max_fuel or speed_max) * 25.0) + hull_half
    local scan_limit = max_lookahead + max_gate_margin

    local function apply_waypoint_speed_limit(wpt, dist_wpt, v_end)
      if not v_end then return end
      local margin = get_wpt_margin(wpt)
      local v_target, in_braking_zone = (AD_driving and AD_driving.master_calculate_deceleration_limit
        and AD_driving.master_calculate_deceleration_limit(vehicle, current_speed, dist_wpt, v_end, margin, nil, max_lookahead))
      if in_braking_zone and v_target then
        local capped_limit = math.max(v_end, v_target)
        if capped_limit < min_ahead_limit then
          min_ahead_limit = capped_limit
          if capped_limit < speed_max - 0.005 then
            is_in_braking = true
          end
        end
      elseif dist_wpt <= margin then
        min_ahead_limit = math.min(min_ahead_limit, v_end)
      end
    end

    if target_wpt and not target_wpt.is_straight and target_wpt.turn_factor then
      local k_turn = target_wpt.turn_factor
      local v_vertex = min_turn_speed + (speed_max - min_turn_speed) * k_turn
      if target_wpt.speed_cap then
        v_vertex = math.min(v_vertex, target_wpt.speed_cap)
      end

      
      apply_waypoint_speed_limit(target_wpt, d_to_turn, v_vertex)

      
      if target_wpt.speed_cap then
        min_ahead_limit = math.min(min_ahead_limit, target_wpt.speed_cap)
      end
    elseif target_wpt and target_wpt.speed_cap then
      
      min_ahead_limit = math.min(min_ahead_limit, target_wpt.speed_cap)
    end

    
    local cum_dist = d_to_turn
    local prev_pos = p1
    for i = 2, #path do
      local ahead_wpt = path[i]
      local apos = ahead_wpt and (ahead_wpt.position or ahead_wpt)
      if apos and prev_pos then
        local seg_d = math.sqrt((apos.x - prev_pos.x)^2 + (apos.y - prev_pos.y)^2)
        cum_dist = cum_dist + seg_d
        prev_pos = apos

        if cum_dist > scan_limit then
          break
        end

        if ahead_wpt.speed_cap then
          apply_waypoint_speed_limit(ahead_wpt, cum_dist, ahead_wpt.speed_cap)
        end
      end
    end

    entry_speed = math.min(speed_max, min_ahead_limit)

    
    local exit_recovery_speed = speed_max
    local prev_wpt = state.last_passed_wpt
    if prev_wpt then
      local p_prev = prev_wpt.position or prev_wpt
      if p_prev and not prev_wpt.is_straight and prev_wpt.turn_factor_exit then
        local d_from_prev = math.sqrt((p0.x - p_prev.x)^2 + (p0.y - p_prev.y)^2)
        local v_prev_vertex = min_turn_speed + (speed_max - min_turn_speed) * prev_wpt.turn_factor_exit

        
        local a_decel = (AD_driving and AD_driving.master_get_vehicle_deceleration and AD_driving.master_get_vehicle_deceleration(vehicle)) or 0.0015
        local v_recovery_sq = v_prev_vertex * v_prev_vertex + 2.0 * a_decel * d_from_prev
        local v_recovery = math.sqrt(math.max(0, v_recovery_sq))
        exit_recovery_speed = math.min(speed_max, math.max(v_prev_vertex, v_recovery))
      end
    end

    if state then
      state.is_cornering_braking = is_in_braking
    end

    local path_speed = math.min(entry_speed, exit_recovery_speed)
    local heading_speed = math.max(min_turn_speed, path_speed * k_heading)
    return math.min(path_speed, heading_speed)
  end
end
