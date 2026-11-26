




return function(common_path)

  
  
  
  
  
  
  
  
  
  
  
  
  
  
  common_path.find_accessible_departure_points = function(vehicle, state, goal_pos, options)
    if not (vehicle and vehicle.valid and vehicle.surface and vehicle.surface.valid) then
      return {}
    end

    local surface = vehicle.surface
    local pos = vehicle.position
    options = options or {}

    
    local base_buf, exp_box, v_size, c_box, auto_rocks, auto_trees
    if AD_vehicle and AD_vehicle.master_get_vehicle_buffer then
      base_buf, exp_box, v_size, c_box, auto_rocks, auto_trees = AD_vehicle.master_get_vehicle_buffer(vehicle, state)
    else
      base_buf = 1.2
      v_size = 2.0
      auto_rocks = true
      auto_trees = true
    end

    local avoid_rocks = (options.avoid_rocks ~= nil) and options.avoid_rocks or auto_rocks
    local avoid_trees = (options.avoid_trees ~= nil) and options.avoid_trees or auto_trees

    
    local scan_radial_ring = function(radius)
      local candidates = {}
      for k = 1, 8 do
        local angle = (k - 1) * (math.pi / 4)
        local cand_pos = {
          x = pos.x + radius * math.cos(angle),
          y = pos.y + radius * math.sin(angle)
        }
        local dist_to_goal = goal_pos and ((cand_pos.x - goal_pos.x)^2 + (cand_pos.y - goal_pos.y)^2) or 0
        table.insert(candidates, {
          pos = cand_pos,
          dist_to_goal = dist_to_goal,
          safe = false,
          idx = k,
        })
      end

      local best_cand = nil
      for _, cand in ipairs(candidates) do
        local cand_pos = cand.pos
        
        local is_valid_point = common_path.master_validate_point and
                               common_path.master_validate_point(surface, cand_pos, vehicle, state, options)

        if is_valid_point then
          
          local dx = cand_pos.x - pos.x
          local dy = cand_pos.y - pos.y
          local dist = math.sqrt(dx * dx + dy * dy)
          local is_clear_corridor = true
          local dep_options = nil

          if dist >= 0.5 and common_path.master_validate_direct_path then
            dep_options = {
              is_departure = true,
              departure_pos = { x = pos.x, y = pos.y },
              departure_dir = { x = dx / dist, y = dy / dist }
            }
            local test_segment = {
              { position = { x = pos.x, y = pos.y } },
              { position = cand_pos }
            }
            is_clear_corridor = common_path.master_validate_direct_path(
              test_segment, vehicle, state, exp_box, avoid_rocks, avoid_trees, dep_options
            )
          end

          if is_clear_corridor then
            cand.safe = true
            cand.has_close_obstacle = dep_options and dep_options.has_close_obstacle
            cand.nudge_vec = { x = dx / dist, y = dy / dist }
            if not best_cand or (goal_pos and cand.dist_to_goal < best_cand.dist_to_goal) then
              best_cand = cand
            end
          end
        end
      end

      
      local safe_candidates = {}
      for _, cand in ipairs(candidates) do
        if cand.safe then
          table.insert(safe_candidates, cand)
        end
      end
      table.sort(safe_candidates, function(a, b)
        return a.dist_to_goal < b.dist_to_goal
      end)

      local selected_points = {}
      for _, cand in ipairs(safe_candidates) do
        table.insert(selected_points, {
          x = cand.pos.x,
          y = cand.pos.y,
          has_close_obstacle = cand.has_close_obstacle,
          nudge_vec = cand.nudge_vec,
        })
      end

      
      if AD_sensors and AD_sensors.thought and AD_sensors.thought.draw_radial_scanner then
        AD_sensors.thought.draw_radial_scanner(vehicle, state, pos, candidates, best_cand and best_cand.pos, "departure", 90)
      end

      return selected_points
    end

    
    local r1 = 1.0 * (v_size or 2.0)
    local near_points = scan_radial_ring(r1)
    if near_points and #near_points > 0 then
      return near_points
    end

    
    local r2 = (2.0 * (v_size or 2.0)) + 2.0
    return scan_radial_ring(r2)
  end

  common_path.find_accessible_departure_point = function(vehicle, state, goal_pos, options)
    local pts = common_path.find_accessible_departure_points(vehicle, state, goal_pos, options)
    return pts and pts[1] or nil
  end

  
  
  
  
  
  
  
  
  
  
  
  
  
  
  common_path.find_accessible_arrival_points = function(vehicle, state, goal_pos, options)
    if not (vehicle and vehicle.valid and vehicle.surface and vehicle.surface.valid and goal_pos and goal_pos.x and goal_pos.y) then
      return {}
    end

    local surface = vehicle.surface
    local v_pos = vehicle.position
    options = options or {}

    
    local base_buf, exp_box, v_size
    if AD_vehicle and AD_vehicle.master_get_vehicle_buffer then
      base_buf, exp_box, v_size = AD_vehicle.master_get_vehicle_buffer(vehicle, state)
    else
      base_buf = 1.2
      v_size = 2.0
    end

    local v_radius = (v_size or 2.0) / 2.0
    local r = math.max(1.8, v_radius + (base_buf or 1.2) + 0.4)

    
    local candidates = {}
    for k = 1, 8 do
      local angle = (k - 1) * (math.pi / 4)
      local cand_pos = {
        x = goal_pos.x + r * math.cos(angle),
        y = goal_pos.y + r * math.sin(angle)
      }
      
      local dist_to_veh = (cand_pos.x - v_pos.x)^2 + (cand_pos.y - v_pos.y)^2
      table.insert(candidates, {
        pos = cand_pos,
        dist_to_veh = dist_to_veh,
        safe = false,
        idx = k,
      })
    end

    
    local best_cand = nil
    for _, cand in ipairs(candidates) do
      local cand_pos = cand.pos
      local is_valid_point = common_path.master_validate_point and
                             common_path.master_validate_point(surface, cand_pos, vehicle, state, options)
      if is_valid_point then
        cand.safe = true
        if not best_cand or cand.dist_to_veh < best_cand.dist_to_veh then
          best_cand = cand
        end
      end
    end

    
    local selected_points = {}
    local selected_set = {}

    if best_cand then
      local base_k = best_cand.idx
      
      for step = 0, 6, 2 do
        local target_k = ((base_k - 1 + step) % 8) + 1
        for _, cand in ipairs(candidates) do
          if cand.idx == target_k and cand.safe and not selected_set[target_k] then
            table.insert(selected_points, cand.pos)
            selected_set[target_k] = true
            break
          end
        end
      end

      
      if #selected_points < 4 then
        local remaining = {}
        for _, cand in ipairs(candidates) do
          if cand.safe and not selected_set[cand.idx] then
            table.insert(remaining, cand)
          end
        end
        table.sort(remaining, function(a, b) return a.dist_to_veh < b.dist_to_veh end)
        for _, cand in ipairs(remaining) do
          if #selected_points >= 4 then break end
          table.insert(selected_points, cand.pos)
          selected_set[cand.idx] = true
        end
      end
    end

    
    if AD_sensors and AD_sensors.thought and AD_sensors.thought.draw_radial_scanner then
      AD_sensors.thought.draw_radial_scanner(vehicle, state, goal_pos, candidates, best_cand and best_cand.pos, "arrival", 90)
    end

    return selected_points
  end

  common_path.find_accessible_arrival_point = function(vehicle, state, goal_pos, options)
    local pts = common_path.find_accessible_arrival_points(vehicle, state, goal_pos, options)
    return pts and pts[1] or nil
  end

end
