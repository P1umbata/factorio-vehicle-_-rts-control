return function(common_path)
  
  
  
  common_path.sanitize_goal_for_type = function(mtype, surface, goal)
    if not (surface and surface.valid and goal) then return goal end

    local tile = surface.get_tile(goal.x, goal.y)
    if not (tile and tile.valid) then return goal end

    local tname = tile.name or ""
    local mask = tile.prototype and tile.prototype.collision_mask
    local layers = mask and (mask.layers or mask)

    local is_water = (layers and layers["water_tile"]) or
      string.find(tname, "water") or string.find(tname, "ocean") or string.find(tname, "river") or
      string.find(tname, "lake") or string.find(tname, "sea") or string.find(tname, "pond") or
      string.find(tname, "lava") or string.find(tname, "submerged") or string.find(tname, "acid") or
      string.find(tname, "void") or string.find(tname, "out-of-map") or string.find(tname, "deep")

    if mtype == "ground" or mtype == "spider" then
      if is_water then
        for r = 1, 10 do
          for dx = -r, r do
            for dy = -r, r do
              local test_pos = { x = goal.x + dx, y = goal.y + dy }
              local stile = surface.get_tile(test_pos.x, test_pos.y)
              if stile and stile.valid then
                local stname = stile.name or ""
                local smask = stile.prototype and stile.prototype.collision_mask
                local slay = smask and (smask.layers or smask)
                local s_water = (slay and slay["water_tile"]) or
                  string.find(stname, "water") or string.find(stname, "ocean") or string.find(stname, "river") or
                  string.find(stname, "lake") or string.find(stname, "sea") or string.find(stname, "pond") or
                  string.find(stname, "lava") or string.find(stname, "submerged") or string.find(stname, "acid") or
                  string.find(stname, "void") or string.find(stname, "out-of-map") or string.find(stname, "deep")
                if not s_water then
                  return test_pos
                end
              end
            end
          end
        end
      end
    elseif mtype == "water" then
      if not is_water then
        local best_pt = nil
        local best_d_sq = 999999
        for r = 1, 15 do
          for dx = -r, r do
            for dy = -r, r do
              local test_pos = { x = goal.x + dx, y = goal.y + dy }
              local stile = surface.get_tile(test_pos.x, test_pos.y)
              if stile and stile.valid then
                local stname = stile.name or ""
                local smask = stile.prototype and stile.prototype.collision_mask
                local slay = smask and (smask.layers or smask)
                local s_water = (slay and slay["water_tile"]) or
                  string.find(stname, "water") or string.find(stname, "ocean") or string.find(stname, "river") or
                  string.find(stname, "lake") or string.find(stname, "sea") or string.find(stname, "pond")
                if s_water then
                  local d_sq = dx * dx + dy * dy
                  if d_sq < best_d_sq then
                    best_d_sq = d_sq
                    best_pt = { x = math.floor(test_pos.x) + 0.5, y = math.floor(test_pos.y) + 0.5 }
                  end
                end
              end
            end
          end
          if best_pt then
            return best_pt
          end
        end
      end
    end

    return goal
  end

  
  
  
  common_path.is_land_near_point = function(surface, pos, radius)
    if not (surface and surface.valid and pos) then return false end
    local r_int = math.ceil(radius)
    local r_sq = radius * radius
    for dy = -r_int, r_int do
      for dx = -r_int, r_int do
        if (dx * dx + dy * dy) <= r_sq then
          local tile = surface.get_tile(pos.x + dx, pos.y + dy)
          if tile and tile.valid then
            local tname = tile.name or ""
            local mask = tile.prototype and tile.prototype.collision_mask
            local layers = mask and (mask.layers or mask)
            local is_water = (layers and layers["water_tile"]) or
              string.find(tname, "water") or string.find(tname, "ocean") or string.find(tname, "river") or
              string.find(tname, "lake") or string.find(tname, "sea") or string.find(tname, "pond")
            if not is_water then
              return true
            end
          end
        end
      end
    end
    return false
  end

  common_path.get_water_approach_goal = function(surface, goal, vehicle)
    if not (surface and surface.valid and goal) then return goal end

    
    if not common_path.is_land_near_point(surface, goal, 3.0) then
      return goal
    end

    
    for dist = 2.5, 5.5, 0.5 do
      for k = 0, 15 do
        local angle = (k / 16.0) * 2 * math.pi
        local cand_x = goal.x + math.cos(angle) * dist
        local cand_y = goal.y + math.sin(angle) * dist
        local cand = { x = cand_x, y = cand_y }

        
        if not common_path.is_land_near_point(surface, cand, 2.0) then
          
          local path_to_goal = { {position = cand}, {position = goal} }
          local line_clear = common_path.master_validate_direct_path and
                             common_path.master_validate_direct_path(path_to_goal, vehicle, nil, nil, false, false, { water_center_only = true })
          if line_clear then
            return cand
          end
        end
      end
    end

    return goal
  end



  
  
  
  common_path.try_bypass_obstacle_path = function(state, ctx, start_pos, goal_pos, obstacle, eff_box, eff_rocks, eff_trees)
    if not (start_pos and goal_pos and obstacle and obstacle.box and ctx and ctx.vehicle and ctx.vehicle.valid) then
      return false
    end

    local dx = goal_pos.x - start_pos.x
    local dy = goal_pos.y - start_pos.y
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist < 2.0 then return false end

    
    local ux = dx / dist
    local uy = dy / dist
    local nx = -uy
    local ny = ux

    
    local metrics = AD_vehicle and AD_vehicle.master_get_vehicle_metrics and AD_vehicle.master_get_vehicle_metrics(ctx.vehicle, state)
    local base_buf = metrics and metrics.base_buf or 1.2
    local v_w = metrics and metrics.width or 2.0
    local v_h = metrics and metrics.height or 2.0
    local v_size = metrics and metrics.size or math.max(v_w, v_h)
    local eff_half = (v_size * 0.5) + base_buf
    local safety_margin = 0.8
    local clear_dist = eff_half + safety_margin
    local lead_margin = eff_half + safety_margin

    
    local box = obstacle.box
    local corners = {
      { x = box.min_x, y = box.min_y },
      { x = box.min_x, y = box.max_y },
      { x = box.max_x, y = box.min_y },
      { x = box.max_x, y = box.max_y }
    }
    local u_min, u_max = 999999, -999999
    local n_min, n_max = 999999, -999999
    for _, c in ipairs(corners) do
      local cx = c.x - start_pos.x
      local cy = c.y - start_pos.y
      local pu = cx * ux + cy * uy
      local pn = cx * nx + cy * ny
      if pu < u_min then u_min = pu end
      if pu > u_max then u_max = pu end
      if pn < n_min then n_min = pn end
      if pn > n_max then n_max = pn end
    end

    
    
    local u_entry = math.max(0.4, u_min - lead_margin)
    local u_exit = math.min(dist - 0.4, u_max + lead_margin)

    
    if (u_min <= 0.6) or (u_max >= (dist - 0.6)) or (u_entry >= u_exit) then return false end

    
    if (u_max - u_min) > 20.0 or (n_max - n_min) > 20.0 then return false end

    
    local n_left = n_max + clear_dist
    local p1_left = { x = start_pos.x + u_entry * ux + n_left * nx, y = start_pos.y + u_entry * uy + n_left * ny }
    local p2_left = { x = start_pos.x + u_exit * ux + n_left * nx, y = start_pos.y + u_exit * uy + n_left * ny }

    
    local n_right = n_min - clear_dist
    local p1_right = { x = start_pos.x + u_entry * ux + n_right * nx, y = start_pos.y + u_entry * uy + n_right * ny }
    local p2_right = { x = start_pos.x + u_exit * ux + n_right * nx, y = start_pos.y + u_exit * uy + n_right * ny }

    
    local n_center = (n_min + n_max) * 0.5
    local candidates = {}
    if n_center >= 0 then
      table.insert(candidates, { side = "right", p1 = p1_right, p2 = p2_right })
      table.insert(candidates, { side = "left", p1 = p1_left, p2 = p2_left })
    else
      table.insert(candidates, { side = "left", p1 = p1_left, p2 = p2_left })
      table.insert(candidates, { side = "right", p1 = p1_right, p2 = p2_right })
    end

    for _, cand in ipairs(candidates) do
      local cand_path = {
        { position = { x = start_pos.x, y = start_pos.y } },
        { position = { x = cand.p1.x, y = cand.p1.y } },
        { position = { x = cand.p2.x, y = cand.p2.y } },
        { position = { x = goal_pos.x, y = goal_pos.y } }
      }

      local val_opts = {
        ignored_obstacle_id = (obstacle.entity and obstacle.entity.valid and obstacle.entity.unit_number) or nil,
        ignored_entity = (obstacle.entity and obstacle.entity.valid and obstacle.entity) or nil
      }

      if common_path.master_validate_direct_path(cand_path, ctx.vehicle, state, eff_box, eff_rocks, eff_trees, val_opts) then
        AD.writeDebug("0-tick direct 4-point detour approved (%s side) around obstacle for vehicle %s!", {cand.side, state.id})
        state.goal = ctx.goal
        common_path.render_target(state)
        common_path.start_driving_path(state, ctx.vehicle, cand_path)
        return true
      end
    end

    return false
  end

  
  
  
  common_path.try_direct_path = function(state, ctx, bounding_box, avoid_rocks, avoid_trees)
    if not (state and ctx and ctx.vehicle and ctx.vehicle.valid and ctx.goal) then return false end

    if ctx.is_flying then
      common_path.request_path_flying(state)
      return true
    end

    local direct_path = {
      { position = { x = ctx.vehicle.position.x, y = ctx.vehicle.position.y } },
      { position = { x = ctx.goal.x, y = ctx.goal.y } }
    }

    local eff_box = bounding_box or ctx.expanded_box
    local eff_rocks = (avoid_rocks ~= nil) and avoid_rocks or (ctx and ctx.avoid_rocks)
    local eff_trees = (avoid_trees ~= nil) and avoid_trees or (ctx and ctx.avoid_trees)

    local ray_opts = { find_first_obstacle = true }
    if common_path.master_validate_direct_path and common_path.master_validate_direct_path(direct_path, ctx.vehicle, state, eff_box, eff_rocks, eff_trees, ray_opts) then
      AD.writeDebug("0-tick direct 2-point path approved for %s! Starting motion immediately.", {ctx.mtype})
      state.goal = ctx.goal
      common_path.render_target(state)
      common_path.start_driving_path(state, ctx.vehicle, direct_path)
      return true
    end

    
    if ray_opts.first_obstacle and ray_opts.first_obstacle.type == "entity" and common_path.try_bypass_obstacle_path then
      if common_path.try_bypass_obstacle_path(state, ctx, direct_path[1].position, direct_path[2].position, ray_opts.first_obstacle, eff_box, eff_rocks, eff_trees) then
        return true
      end
    end

    return false
  end
end
