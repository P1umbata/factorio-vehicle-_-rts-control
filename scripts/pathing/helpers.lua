return function(common_path)

  local function is_water_tile_near(surface, px, py, r)
    return AD_collision.is_water_tile_near(surface, px, py, r)
  end

  
  local function is_segment_water_safe(surface, p1, p2, vehicle)
    if not (surface and p1 and p2 and vehicle and vehicle.valid) then return true end

    local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle) or "ground"
    if mtype ~= "ground" then return true end

    local c_box = vehicle.prototype and vehicle.prototype.collision_box or vehicle.collision_box
    local v_w = (c_box and c_box.right_bottom and c_box.left_top) and math.abs(c_box.right_bottom.x - c_box.left_top.x) or 3.0
    local v_h = (c_box and c_box.right_bottom and c_box.left_top) and math.abs(c_box.right_bottom.y - c_box.left_top.y) or 3.0
    local v_r = math.sqrt((v_w/2)^2 + (v_h/2)^2) + 1.8

    local dx = p2.x - p1.x
    local dy = p2.y - p1.y
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist < 0.01 then return true end

    local step_size = 0.25
    local steps = math.ceil(dist / step_size)

    for s = 0, steps do
      local ratio = s / steps
      local px = p1.x + dx * ratio
      local py = p1.y + dy * ratio

      local ok, c_count = pcall(function()
        return surface.count_tiles_filtered{
          position = {px, py},
          radius = v_r,
          collision_mask = {"water_tile"}
        }
      end)
      if ok and c_count and c_count > 0 then
        return false
      end

      local check_r = math.ceil(v_r)
      for ry = -check_r, check_r do
        for rx = -check_r, check_r do
          if (rx * rx + ry * ry) <= (v_r * v_r) then
            local tile = surface.get_tile(px + rx, py + ry)
            if not tile or not tile.valid then return false end

            local mask = tile.prototype and tile.prototype.collision_mask
            if mask then
              local layers = mask.layers or mask
              if layers["water_tile"] or not layers["ground_tile"] then
                return false
              end
            end

            local tname = tile.name
            if string.find(tname, "water") or string.find(tname, "ocean") or string.find(tname, "river") or
               string.find(tname, "lake") or string.find(tname, "sea") or string.find(tname, "pond") or
               string.find(tname, "lava") or string.find(tname, "submerged") or string.find(tname, "acid") or
               string.find(tname, "mud") or string.find(tname, "wet") or string.find(tname, "swamp") or
               string.find(tname, "marsh") or string.find(tname, "pool") or string.find(tname, "void") then
              return false
            end
          end
        end
      end
    end

    return true
  end

  
  
  local function simplify_collinear_path(path, tolerance)
    if not (path and #path > 2) then return path end

    tolerance = tolerance or 0.05
    local simplified = { path[1] }

    for i = 2, #path - 1 do
      local p_prev = simplified[#simplified].position or simplified[#simplified]
      local p_curr = path[i].position or path[i]
      local p_next = path[i + 1].position or path[i + 1]

      local dx1 = p_curr.x - p_prev.x
      local dy1 = p_curr.y - p_prev.y
      local dx2 = p_next.x - p_curr.x
      local dy2 = p_next.y - p_curr.y

      local d1 = math.sqrt(dx1 * dx1 + dy1 * dy1)
      local d2 = math.sqrt(dx2 * dx2 + dy2 * dy2)

      local is_collinear = false
      if d1 > 0.001 and d2 > 0.001 then
        local cross = (dx1 * dy2 - dy1 * dx2) / (d1 * d2)
        local dot   = (dx1 * dx2 + dy1 * dy2) / (d1 * d2)
        if math.abs(cross) < tolerance and dot > 0.98 then
          is_collinear = true
        end
      end

      if not is_collinear then
        table.insert(simplified, path[i])
      end
    end

    table.insert(simplified, path[#path])
    return simplified
  end
  common_path.simplify_collinear_path = simplify_collinear_path

  
  
  common_path.FLYING_DRIFT_TOLERANCE_MULT = 0.5
  
  common_path.FLYING_POINT_RADIUS_MULT = 0.5

  
  common_path.get_flying_segment_length = function(vehicle, state)
    local proto = vehicle and vehicle.valid and vehicle.prototype
    local rot_speed = (proto and (proto.rotation_speed or proto.torso_rotation_speed)) or 0.015
    local cur_spd = (vehicle and vehicle.valid and vehicle.speed and math.abs(vehicle.speed)) or 0
    local top_spd = (state and state.top_speed) or cur_spd
    local v_ref = math.max(0.6, top_spd, cur_spd)
    local r_turn = v_ref / (rot_speed * 6.283)
    local mult = common_path.FLYING_DRIFT_TOLERANCE_MULT or 0.5
    local seg_len = (2.0 * r_turn + (v_ref * 20.0)) * mult
    return math.max(15.0 * mult, math.min(100.0 * mult, seg_len))
  end

  
  common_path.compress_path = function(path, vehicle, state)
    AD.entered_function({path, vehicle})

    if not (path and #path > 1) then
      AD.entered_function("leave")
      return path
    end

    local straightened = simplify_collinear_path(path)
    if common_path.smooth_path and vehicle and vehicle.valid then
      straightened = common_path.smooth_path(straightened, vehicle, state)
    end
    local is_flying = vehicle and (AD_vehicle and AD_vehicle.is_flying_vehicle and AD_vehicle.is_flying_vehicle(vehicle))
    local seg_len = is_flying and common_path.get_flying_segment_length(vehicle) or 5.0
    local result = common_path.subdivide_long_segments(straightened, seg_len)
    AD.entered_function("leave")
    return result
  end

  
  
  common_path.subdivide_long_segments = function(path, target_length)
    if not (path and #path > 1) then return path end

    local step = target_length or 5.0
    local new_path = { path[1] }
    for i = 1, #path - 1 do
      local p1 = path[i].position or path[i]
      local p2 = path[i + 1].position or path[i + 1]
      local dx = p2.x - p1.x
      local dy = p2.y - p1.y
      local dist = math.sqrt(dx * dx + dy * dy)

      
      if dist > step then
        local current_dist = 0
        while current_dist < (dist - 3.0) do
          current_dist = current_dist + step

          if current_dist < (dist - 1.5) then
            local ratio = current_dist / dist
            table.insert(new_path, {
              position = {
                x = p1.x + dx * ratio,
                y = p1.y + dy * ratio
              }
            })
          else
            break
          end
        end
      end
      table.insert(new_path, path[i + 1])
    end

    return new_path
  end

  
  common_path.get_chunk_data = function(s, x, y, create)
    AD.entered_function({s, x, y, create})

    AD.assert(s, "number", "surface index")
    AD.assert(x, "number", "x-coordinate")
    AD.assert(y, "number", "y-coordinate")

    if create then
      if not mod.generate_chunks then
        mod.generate_chunks = {}
      end
      if not mod.generate_chunks[s] then
        mod.generate_chunks[s] = {}
      end
      if not mod.generate_chunks[s][x] then
        mod.generate_chunks[s][x] = {}
      end
      if not mod.generate_chunks[s][x][y] then
        mod.generate_chunks[s][x][y] = {}
      end
    end

    AD.entered_function("leave")
    return mod.generate_chunks and mod.generate_chunks[s] and
                                    mod.generate_chunks[s][x] and
                                    mod.generate_chunks[s][x][y]
  end

  
  
  
  
  
  
  common_path.prune_path_to_nearest_waypoint = function(path, vehicle, state)
    if not (path and #path > 1 and vehicle and vehicle.valid) then
      return path
    end

    
    if state and state.is_patrol and not state.in_patrol_approach then
      return path
    end

    
    local first_pt = path[1]
    if first_pt and first_pt.wait_seconds and first_pt.wait_seconds > 0 then
      return path
    end

    local validate_direct = common_path.master_validate_direct_path
    local v_pos = vehicle.position
    local total_pts = #path
    local max_scan = math.min(total_pts, 5)

    
    local min_dist_sq = nil
    local closest_idx = 1
    for i = 1, max_scan do
      local pt = path[i].position or path[i]
      if pt and pt.x and pt.y then
        local dx = pt.x - v_pos.x
        local dy = pt.y - v_pos.y
        local d_sq = dx * dx + dy * dy
        if not min_dist_sq or d_sq < min_dist_sq then
          min_dist_sq = d_sq
          closest_idx = i
        end
      end
    end

    local best_target_idx = 1

    
    if closest_idx > 2 and validate_direct then
      local has_mandatory = false
      for m = 1, closest_idx - 1 do
        if path[m] and path[m].wait_seconds and path[m].wait_seconds > 0 then
          has_mandatory = true
          break
        end
      end
      if not has_mandatory then
        local target_pt = path[closest_idx]
        local p_target = target_pt.position or target_pt
        local test_seg = { { position = { x = v_pos.x, y = v_pos.y } }, { position = { x = p_target.x, y = p_target.y } } }
        if validate_direct(test_seg, vehicle, state) then
          best_target_idx = closest_idx
        end
      end
    end

    
    
    if best_target_idx == 1 and total_pts >= 2 and validate_direct then
      local pt2 = path[2]
      local p_target = pt2.position or pt2
      local test_seg = { { position = { x = v_pos.x, y = v_pos.y } }, { position = { x = p_target.x, y = p_target.y } } }
      if validate_direct(test_seg, vehicle, state) then
        best_target_idx = 2
      end
    end

    
    if best_target_idx > 1 then
      local pruned_count = best_target_idx - 1
      for k = 1, pruned_count do
        table.remove(path, 1)
      end
      if state and state.path == path and state.path_index then
        state.path_index = math.max(2, state.path_index - pruned_count)
      end
      if state and common_path.sync_lead_segment then
        common_path.sync_lead_segment(state)
      end
      
      if best_target_idx >= 3 and state and state.convoy_id and mod.active_convoys then
        local cdata = mod.active_convoys[state.convoy_id]
        if cdata and not cdata.is_patrol and cdata.trunk_segments and cdata.trunk_segments[1] then
          local e1 = cdata.trunk_segments[1]
          local vid = state.id or (state.entity and state.entity.valid and state.entity.unit_number)
          if e1.expected_vehicles and vid and e1.expected_vehicles[vid] then
            e1.expected_vehicles[vid] = nil
            if next(e1.expected_vehicles) == nil and common_path.decrement_trunk_segment then
              common_path.decrement_trunk_segment(cdata, 1)
            end
          end
        end
      end
    end

    return path
  end

  
  common_path.get_ordered_escape_points = function(vehicle, state, goal)
    return {}
  end

  common_path.is_escape_point_reachable = function(vehicle, state, candidate_pt)
    return false
  end
end
