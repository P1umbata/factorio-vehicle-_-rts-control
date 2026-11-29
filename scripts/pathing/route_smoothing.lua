return function(common_path)

  
  local function is_mandatory_point(pt)
    return pt and (pt.wait_seconds or pt.is_loop_waypoint or pt.waypoint_id or pt.waypoint_idx)
  end

  local SMOOTH_RAY_OPTS = { full_buffer = true }

  
  
  
  
  
  
  
  
  
  
  
  
  common_path.smooth_path = function(path, vehicle, state)
    if not (path and #path > 2 and vehicle and vehicle.valid) then
      return path
    end

    
    local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle) or "ground"
    if mtype == "flying" or mtype == "spider" or (vehicle.type == "spider-vehicle") then
      return path
    end

    local validate_direct = common_path.master_validate_direct_path
    if not validate_direct then
      return path
    end

    state = state or (mod.vehicles and vehicle.unit_number and mod.vehicles[vehicle.unit_number])

    local total_pts = #path
    local smoothed = { path[1] }
    local anchor = 1

    while anchor < total_pts do
      if anchor + 1 == total_pts then
        table.insert(smoothed, path[total_pts])
        break
      end

      
      local max_search = total_pts
      for i = anchor + 1, total_pts do
        if is_mandatory_point(path[i]) then
          max_search = i
          break
        end
      end

      
      if max_search == anchor + 1 then
        table.insert(smoothed, path[anchor + 1])
        anchor = anchor + 1
      else
        local p_anchor = path[anchor]
        local step = 16
        local curr_target = math.min(max_search, anchor + step)
        local last_clear = nil
        local first_blocked = nil

        
        while true do
          local test_segment = { p_anchor, path[curr_target] }
          local is_clear = validate_direct(test_segment, vehicle, state, nil, nil, nil, SMOOTH_RAY_OPTS)

          if is_clear then
            last_clear = curr_target
            if curr_target >= max_search then
              break
            end
            step = step * 2
            curr_target = math.min(max_search, curr_target + step)
          else
            first_blocked = curr_target
            break
          end
        end

        local best_candidate = anchor + 1

        if last_clear and not first_blocked then
          best_candidate = last_clear
        elseif last_clear and first_blocked then
          best_candidate = last_clear
          local low = last_clear + 1
          local high = first_blocked - 1
          while low <= high do
            local mid = math.floor((low + high) / 2)
            local test_segment = { p_anchor, path[mid] }
            if validate_direct(test_segment, vehicle, state, nil, nil, nil, SMOOTH_RAY_OPTS) then
              best_candidate = mid
              low = mid + 1
            else
              high = mid - 1
            end
          end
        else
          
          local low = anchor + 1
          local high = curr_target - 1
          while low <= high do
            local mid = math.floor((low + high) / 2)
            local test_segment = { p_anchor, path[mid] }
            if validate_direct(test_segment, vehicle, state, nil, nil, nil, SMOOTH_RAY_OPTS) then
              best_candidate = mid
              low = mid + 1
            else
              high = mid - 1
            end
          end
        end

        table.insert(smoothed, path[best_candidate])
        anchor = best_candidate
      end
    end

    return smoothed
  end

  
  
  
  
  
  
  
  
  
  common_path.annotate_path_curvature = function(path, vehicle, state)
    if not (path and #path > 0) then return path end
    local n = #path
    if n <= 1 then
      if path[1] then
        path[1].turn_factor = 1.0
        path[1].turn_factor_exit = 1.0
        path[1].is_straight = true
      end
      return path
    end

    local function get_pt_pos(pt)
      return pt and (pt.position or (pt.x and pt))
    end

    
    path[1].turn_factor = 1.0
    path[1].turn_factor_exit = 1.0
    path[1].is_straight = true

    
    for i = 2, n - 1 do
      local p_prev = get_pt_pos(path[i - 1])
      local p_cur = get_pt_pos(path[i])
      local p_next = get_pt_pos(path[i + 1])

      if p_prev and p_cur and p_next then
        local u_x = p_cur.x - p_prev.x
        local u_y = p_cur.y - p_prev.y
        local v_x = p_next.x - p_cur.x
        local v_y = p_next.y - p_cur.y
        local len_u = math.sqrt(u_x * u_x + u_y * u_y)
        local len_v = math.sqrt(v_x * v_x + v_y * v_y)

        if len_u >= 0.1 and len_v >= 0.1 then
          local dot = (u_x * v_x + u_y * v_y) / (len_u * len_v)
          dot = math.max(-1.0, math.min(1.0, dot))

          local norm_dot = (1.0 + dot) / 2.0
          local k_turn = norm_dot * norm_dot * norm_dot * norm_dot * norm_dot
          local k_turn_exit = norm_dot * norm_dot * norm_dot

          path[i].turn_factor = k_turn
          path[i].turn_factor_exit = k_turn_exit
          path[i].is_straight = (dot > 0.98)

          if dot <= 0.0 then
            path[i].speed_cap = 0.04
          elseif dot <= 0.707 then
            path[i].speed_cap = 0.08
          else
            path[i].speed_cap = nil
          end
        else
          path[i].turn_factor = 1.0
          path[i].turn_factor_exit = 1.0
          path[i].is_straight = true
        end
      else
        path[i].turn_factor = 1.0
        path[i].turn_factor_exit = 1.0
        path[i].is_straight = true
      end
    end

    
    path[n].turn_factor = 1.0
    path[n].turn_factor_exit = 1.0
    path[n].is_straight = true

    
    
    vehicle = vehicle or (state and state.entity and state.entity.valid and state.entity)
    if common_path.master_validate_direct_path and vehicle and vehicle.valid then
      local ray_opts = { collect_gates = true, detected_gates = {} }
      common_path.master_validate_direct_path(path, vehicle, state, nil, nil, nil, ray_opts)

      if ray_opts.detected_gates then
        local gate_speed_cap = 0.08 
        local pdata = (AD_vehicle and AD_vehicle.master_get_prototype_data and AD_vehicle.master_get_prototype_data(vehicle, state))
        local v_len = (pdata and (pdata.height or pdata.size)) or 2.5
        local exit_buffer_dist = math.max(6.0, v_len + 3.0)

        for _, g_info in pairs(ray_opts.detected_gates) do
          local seg_idx = g_info.segment_idx
          local g_pos = g_info.position
          if seg_idx and seg_idx >= 1 and seg_idx <= n then
            
            local k_start = math.max(1, seg_idx - 1)
            local k_end = math.min(n, seg_idx + 2)
            for k = k_start, k_end do
              path[k].is_gate_zone = true
              path[k].speed_cap = math.min(path[k].speed_cap or 999, gate_speed_cap)
            end

            
            if g_pos and g_pos.x and g_pos.y then
              for k = 1, n do
                local pt = path[k].position or path[k]
                if pt and pt.x and pt.y then
                  local d_sq = (pt.x - g_pos.x) * (pt.x - g_pos.x) + (pt.y - g_pos.y) * (pt.y - g_pos.y)
                  if d_sq <= (exit_buffer_dist * exit_buffer_dist) then
                    path[k].is_gate_zone = true
                    path[k].speed_cap = math.min(path[k].speed_cap or 999, gate_speed_cap)
                  end
                end
              end
            end
          end
        end
      end
    end

    return path
  end

end
