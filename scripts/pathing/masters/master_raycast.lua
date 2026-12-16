



local Collision = require("scripts.pathing.collision_helpers")

return function(common_path)

  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  common_path.master_validate_direct_path = function(path, vehicle, state, bounding_box, avoid_rocks, avoid_trees, options)
    
    if not (path and #path > 0 and vehicle and vehicle.valid) then return false end

    state = state or (vehicle and vehicle.valid and mod.vehicles and mod.vehicles[vehicle.unit_number])

    
    if type(bounding_box) == "boolean" then
      local actual_avoid_rocks = bounding_box
      local actual_avoid_trees = avoid_rocks
      local actual_bounding_box = avoid_trees
      avoid_rocks = actual_avoid_rocks
      avoid_trees = actual_avoid_trees
      bounding_box = actual_bounding_box
    end

    
    local override_mtype = options and options.override_mtype
    local mtype = override_mtype or (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground"

    
    
    if mtype == "flying" or (not override_mtype and AD_vehicle and AD_vehicle.is_flying_vehicle and AD_vehicle.is_flying_vehicle(vehicle)) then
      return true
    end

    
    local is_spider = (mtype == "spider" or vehicle.type == "spider-vehicle")

    
    local surface = vehicle.surface

    
    local metrics = (AD_vehicle and AD_vehicle.master_get_vehicle_metrics and AD_vehicle.master_get_vehicle_metrics(vehicle, state))
    local base_buf = metrics and metrics.base_buf or 1.2
    local auto_rocks = metrics and metrics.avoid_rocks
    local auto_trees = metrics and metrics.avoid_trees
    local v_w = metrics and metrics.width or 2.0
    local v_h = metrics and metrics.height or 2.0
    local v_size = metrics and metrics.size or math.max(v_w, v_h)
    local c_box = metrics and metrics.collision_box

    
    if avoid_rocks == nil then
      avoid_rocks = (not override_mtype and auto_rocks ~= nil) and auto_rocks or (not is_spider and mtype ~= "water")
    end
    if avoid_trees == nil then
      avoid_trees = (not override_mtype and auto_trees ~= nil) and auto_trees or (not is_spider and mtype ~= "water")
    end

    
    local v_half_w, v_half_h
    if bounding_box and bounding_box.left_top and bounding_box.right_bottom then
      
      local box_w = math.abs(bounding_box.right_bottom.x - bounding_box.left_top.x)
      local box_h = math.abs(bounding_box.right_bottom.y - bounding_box.left_top.y)
      v_half_w = box_w / 2
      v_half_h = box_h / 2
      local custom_buf = math.max(v_half_w - (v_size / 2), v_half_h - (v_size / 2))
      if custom_buf > 0 then base_buf = custom_buf end
    elseif type(bounding_box) == "number" then
      
      base_buf = bounding_box
      v_half_w = (v_size / 2) + base_buf
      v_half_h = (v_size / 2) + base_buf
    else
      
      v_half_w = (v_size / 2) + base_buf
      v_half_h = (v_size / 2) + base_buf
    end

    
    local v_mask = metrics and metrics.collision_mask
    local v_layers = (options and options.override_mask_layers) or (metrics and metrics.mask_layers)
    if not v_layers and vehicle and vehicle.valid then
      local v_proto = vehicle.prototype
      v_mask = v_proto and v_proto.collision_mask
      v_layers = v_mask and (v_mask.layers or v_mask)
    end
    if override_mtype == "amphibious" and v_layers then
      
      local amph_layers = {}
      for layer_name, enabled in pairs(v_layers) do
        if enabled and layer_name ~= "water_tile" and layer_name ~= "player" then
          amph_layers[layer_name] = true
        end
      end
      v_layers = amph_layers
    end

    
    
    
    local tile_coord_cache = {}
    local function is_impassable_tile(surf, px, py)
      local tx = math.floor(px)
      local ty = math.floor(py)
      local key = (ty + 1000000) * 2000001 + (tx + 1000000)
      local cached = tile_coord_cache[key]
      if cached ~= nil then return cached end

      local tile = surf.get_tile(tx, ty)
      if not tile or not tile.valid then
        tile_coord_cache[key] = true
        return true
      end

      
      local res = Collision.master_is_tile_impassable(tile, mtype, v_layers)
      tile_coord_cache[key] = res
      return res
    end

    
    local base_v_half = v_size * 0.5
    local v_size_safe = v_size

    
    local is_dep = (options and options.is_departure)
    local dep_pos = is_dep and (options.departure_pos or (vehicle and vehicle.valid and vehicle.position))
    local hull_half_w = (c_box and c_box.left_top and c_box.right_bottom) and (math.abs(c_box.right_bottom.x - c_box.left_top.x) / 2) or (v_w / 2)
    local hull_half_h = (c_box and c_box.left_top and c_box.right_bottom) and (math.abs(c_box.right_bottom.y - c_box.left_top.y) / 2) or (v_h / 2)

    
    local dep_dir_x, dep_dir_y
    if is_dep then
      if options.departure_dir and options.departure_dir.x and options.departure_dir.y then
        dep_dir_x = options.departure_dir.x
        dep_dir_y = options.departure_dir.y
      elseif #path >= 2 then
        local p_start = path[1].position or path[1]
        local p_end = path[#path].position or path[#path]
        local pdx = p_end.x - p_start.x
        local pdy = p_end.y - p_start.y
        local plen = math.sqrt(pdx * pdx + pdy * pdy)
        if plen > 0.001 then
          dep_dir_x = pdx / plen
          dep_dir_y = pdy / plen
        end
      end
    end

    
    local dep_hull_rear = (is_dep and dep_dir_x and dep_dir_y) and
      (- (math.abs(dep_dir_x) * hull_half_w + math.abs(dep_dir_y) * hull_half_h)) or nil

    
    
    
    local function is_tile_buffer_colliding(surf, px, py, r, cur_step_dist)
      local r_int = math.ceil(r)
      local r_sq = r * r
      
      for dy = -r_int, r_int do
        for dx = -r_int, r_int do
          
          if (dx * dx + dy * dy) <= r_sq then
            local check_tile = true
            
            if is_dep and cur_step_dist and cur_step_dist <= (v_size_safe + 1.0) and dep_pos and dep_dir_x and dep_dir_y then
              local tox = (dep_dir_x > 0) and (px + dx + 1.0 - dep_pos.x) or (px + dx - dep_pos.x)
              local toy = (dep_dir_y > 0) and (py + dy + 1.0 - dep_pos.y) or (py + dy - dep_pos.y)
              local tile_front = tox * dep_dir_x + toy * dep_dir_y
              local ignore_tile = false

              
              if dep_hull_rear and tile_front <= (dep_hull_rear + 0.1) then
                ignore_tile = true
              else
                
                local tcx = px + dx + 0.5
                local tcy = py + dy + 0.5
                local vtx = tcx - dep_pos.x
                local vty = tcy - dep_pos.y
                local tile_proj = vtx * dep_dir_x + vty * dep_dir_y
                if tile_proj <= 0.1 then
                  local init_dist_sq = vtx * vtx + vty * vty
                  local cur_vtx = tcx - px
                  local cur_vty = tcy - py
                  local cur_dist_sq = cur_vtx * cur_vtx + cur_vty * cur_vty
                  if cur_dist_sq >= (init_dist_sq - 0.05) then
                    ignore_tile = true
                  end
                end
              end

              if ignore_tile then
                check_tile = false
                if options then
                  options.has_close_obstacle = true
                end
              end
            end
            
            if check_tile and is_impassable_tile(surf, px + dx, py + dy) then
              return true
            end
          end
        end
      end
      return false
    end

    local full_base_buf = base_buf or 1.0
    local cumulative_dist = 0
    local collect_gates = (options and options.collect_gates) and true or false
    local ignore_all_vehicles = (options and options.ignore_all_vehicles) and true or false
    local filter_types = (not collect_gates and not is_spider and Collision.get_non_obstacle_filter_types)
                      and Collision.get_non_obstacle_filter_types(ignore_all_vehicles)
                      or nil

    local same_group_set = nil
    if state and not ignore_all_vehicles and not collect_gates then
      if state.owner and mod.player_data and mod.player_data[state.owner] then
        local p_data = mod.player_data[state.owner]
        if p_data.last_selected_units then
          same_group_set = same_group_set or {}
          for uid in pairs(p_data.last_selected_units) do
            same_group_set[uid] = true
          end
        end
        if state.id and p_data.squads then
          for _, sq in pairs(p_data.squads) do
            if sq and sq[state.id] then
              same_group_set = same_group_set or {}
              for uid in pairs(sq) do
                same_group_set[uid] = true
              end
            end
          end
        end
      end
      if state.launch_group_id and mod.group_launches then
        local gdata = mod.group_launches[state.launch_group_id]
        if gdata and gdata.queue then
          same_group_set = same_group_set or {}
          for _, q_item in ipairs(gdata.queue) do
            if q_item.vehicle_id then
              same_group_set[q_item.vehicle_id] = true
            elseif q_item.sv and q_item.sv.vehicle and q_item.sv.vehicle.valid then
              same_group_set[q_item.sv.vehicle.unit_number] = true
            end
          end
        end
      end
      if state.convoy_id and mod.active_convoys then
        local cdata = mod.active_convoys[state.convoy_id]
        if cdata and cdata.vehicles then
          same_group_set = same_group_set or {}
          for _, cv in ipairs(cdata.vehicles) do
            local cv_uid = (type(cv) == "table" and ((cv.entity and cv.entity.valid and cv.entity.unit_number) or cv.unit_number or cv.id)) or (type(cv) == "number" and cv)
            if cv_uid then
              same_group_set[cv_uid] = true
            end
          end
        end
      end
    end

    
    for i = 1, #path - 1 do
      local p1 = path[i].position or path[i]
      local p2 = path[i + 1].position or path[i + 1]
      local dx = p2.x - p1.x
      local dy = p2.y - p1.y
      local dist = math.sqrt(dx * dx + dy * dy)

      
      if dist > 0.05 then
        
        local max_step_radius = base_v_half + full_base_buf + 8.5
        local seg_min_x = (p1.x < p2.x and p1.x or p2.x) - max_step_radius
        local seg_max_x = (p1.x > p2.x and p1.x or p2.x) + max_step_radius
        local seg_min_y = (p1.y < p2.y and p1.y or p2.y) - max_step_radius
        local seg_max_y = (p1.y > p2.y and p1.y or p2.y) + max_step_radius

        
        local segment_colliders = nil
        if collect_gates then
          segment_colliders = surface.find_entities_filtered{
            area = { { seg_min_x, seg_min_y }, { seg_max_x, seg_max_y } },
            type = "gate"
          }
        elseif not is_spider then
          if filter_types and #filter_types > 0 then
            segment_colliders = surface.find_entities_filtered{
              area = { { seg_min_x, seg_min_y }, { seg_max_x, seg_max_y } },
              type = filter_types,
              invert = true,
            }
          else
            segment_colliders = surface.find_entities_filtered{
              area = { { seg_min_x, seg_min_y }, { seg_max_x, seg_max_y } }
            }
          end
        end

        local ux = dx / dist
        local uy = dy / dist

        
        if segment_colliders and #segment_colliders > 0 then
          local seg_eff_min_x = (p1.x < p2.x and p1.x or p2.x) - (base_v_half + full_base_buf)
          local seg_eff_max_x = (p1.x > p2.x and p1.x or p2.x) + (base_v_half + full_base_buf)
          local seg_eff_min_y = (p1.y < p2.y and p1.y or p2.y) - (base_v_half + full_base_buf)
          local seg_eff_max_y = (p1.y > p2.y and p1.y or p2.y) + (base_v_half + full_base_buf)

          if options and options.collect_gates then
            for _, ent in ipairs(segment_colliders) do
              if ent and ent.valid then
                local v_force = (vehicle and vehicle.valid and vehicle.force) or (state and state.force)
                local is_friendly_or_neutral = not v_force or ent.force == v_force or ent.force.name == "neutral" or (v_force.is_friend and v_force.is_friend(ent.force))
                if is_friendly_or_neutral then
                  local min_x, max_x, min_y, max_y = Collision.master_get_entity_world_bbox(ent)
                  if min_x and not (max_x < seg_eff_min_x or min_x > seg_eff_max_x or max_y < seg_eff_min_y or min_y > seg_eff_max_y) then
                    local bcx = (min_x + max_x) * 0.5
                    local bcy = (min_y + max_y) * 0.5
                    local t1 = (bcx - p1.x) * ux + (bcy - p1.y) * uy
                    local cl_t1 = math.max(0, math.min(dist, t1))
                    local px1 = p1.x + cl_t1 * ux
                    local py1 = p1.y + cl_t1 * uy

                    local cx1 = math.max(min_x, math.min(max_x, px1))
                    local cy1 = math.max(min_y, math.min(max_y, py1))
                    local t2 = (cx1 - p1.x) * ux + (cy1 - p1.y) * uy
                    local cl_t2 = math.max(0, math.min(dist, t2))
                    local px2 = p1.x + cl_t2 * ux
                    local py2 = p1.y + cl_t2 * uy

                    local cx2 = math.max(min_x, math.min(max_x, px2))
                    local cy2 = math.max(min_y, math.min(max_y, py2))
                    local d_sq = (px2 - cx2) * (px2 - cx2) + (py2 - cy2) * (py2 - cy2)
                    local eff_r = base_v_half + full_base_buf

                    if d_sq < (eff_r * eff_r) then
                      options.detected_gates = options.detected_gates or {}
                      local uid = ent.unit_number or (ent.position and (tostring(ent.position.x) .. "_" .. tostring(ent.position.y)))
                      if uid then
                        local existing = options.detected_gates[uid]
                        if not existing or d_sq < existing.d_sq then
                          options.detected_gates[uid] = {
                            entity = ent,
                            position = { x = ent.position.x, y = ent.position.y },
                            segment_idx = i,
                            d_sq = d_sq
                          }
                        end
                      end
                    end
                  end
                end
              end
            end
          else
            local obs_options = {
              mtype = mtype,
              avoid_trees = avoid_trees,
              avoid_rocks = avoid_rocks,
              ignore_vehicles = false,
              v_mask_layers = v_layers
            }

            local first_obs = nil
            local first_obs_dist = 999999

            for _, ent in ipairs(segment_colliders) do
              if ent.valid and ent ~= vehicle and not (options and options.ignored_entity and ent == options.ignored_entity) and not (options and options.ignored_obstacle_id and ent.unit_number and ent.unit_number == options.ignored_obstacle_id) then
                local is_same_group_vehicle = false
                if ent.type == "car" or ent.type == "spider-vehicle" then
                  if options and options.ignore_all_vehicles then
                    is_same_group_vehicle = true
                  else
                    local ent_uid = ent.unit_number
                    local other_state = mod.vehicles and ent_uid and mod.vehicles[ent_uid]
                    if other_state and state then
                      if (state.launch_group_id and other_state.launch_group_id and state.launch_group_id == other_state.launch_group_id) or
                         (state.group and other_state.group and state.group == other_state.group) or
                         (state.convoy_id and other_state.convoy_id and state.convoy_id == other_state.convoy_id) or
                         (state.convoy_group_id and other_state.convoy_group_id and state.convoy_group_id == other_state.convoy_group_id) or
                         (state.user_order_tick and other_state.user_order_tick and state.user_order_tick == other_state.user_order_tick) or
                         (state.owner and other_state.owner and state.owner == other_state.owner) then
                        is_same_group_vehicle = true
                      end
                    end

                    
                    if not is_same_group_vehicle and same_group_set and ent_uid and same_group_set[ent_uid] then
                      is_same_group_vehicle = true
                    end
                  end
                end

                obs_options.ignore_vehicles = is_same_group_vehicle

                if AD_collision and AD_collision.master_is_obstacle and AD_collision.master_is_obstacle(ent, vehicle, obs_options) then
                  local min_x, max_x, min_y, max_y = Collision.master_get_entity_world_bbox(ent)
                  if min_x then
                    
                    if not (max_x < seg_eff_min_x or min_x > seg_eff_max_x or max_y < seg_eff_min_y or min_y > seg_eff_max_y) then
                      local bcx = (min_x + max_x) * 0.5
                      local bcy = (min_y + max_y) * 0.5

                      
                      local t1 = (bcx - p1.x) * ux + (bcy - p1.y) * uy
                      local cl_t1 = math.max(0, math.min(dist, t1))
                      local px1 = p1.x + cl_t1 * ux
                      local py1 = p1.y + cl_t1 * uy

                      local cx1 = math.max(min_x, math.min(max_x, px1))
                      local cy1 = math.max(min_y, math.min(max_y, py1))
                      local t2 = (cx1 - p1.x) * ux + (cy1 - p1.y) * uy
                      local cl_t2 = math.max(0, math.min(dist, t2))
                      local px2 = p1.x + cl_t2 * ux
                      local py2 = p1.y + cl_t2 * uy

                      local cx2 = math.max(min_x, math.min(max_x, px2))
                      local cy2 = math.max(min_y, math.min(max_y, py2))
                      local d_sq = (px2 - cx2) * (px2 - cx2) + (py2 - cy2) * (py2 - cy2)

                      
                      local step_dist = cumulative_dist + cl_t2
                      local curr_buf = full_base_buf
                      if not (options and options.full_buffer) and step_dist < v_size_safe then
                        local t = math.max(0, step_dist / v_size_safe)
                        curr_buf = 0.1 + t * (full_base_buf - 0.1)
                      end
                      local eff_r = base_v_half + curr_buf

                      if d_sq < (eff_r * eff_r) then
                        
                        local ignore_departing_obs = false
                        if is_dep and step_dist <= (v_size_safe + 1.0) and dep_pos and dep_dir_x and dep_dir_y then
                          local ox = (dep_dir_x > 0) and (max_x - dep_pos.x) or (min_x - dep_pos.x)
                          local oy = (dep_dir_y > 0) and (max_y - dep_pos.y) or (min_y - dep_pos.y)
                          local obs_front = ox * dep_dir_x + oy * dep_dir_y

                          if dep_hull_rear and obs_front <= (dep_hull_rear + 0.1) then
                            ignore_departing_obs = true
                          else
                            local cl_x = math.max(min_x, math.min(max_x, dep_pos.x))
                            local cl_y = math.max(min_y, math.min(max_y, dep_pos.y))
                            local v_obs_x = cl_x - dep_pos.x
                            local v_obs_y = cl_y - dep_pos.y
                            local init_dist_sq = v_obs_x * v_obs_x + v_obs_y * v_obs_y
                            if init_dist_sq < 0.0001 then
                              v_obs_x = bcx - dep_pos.x
                              v_obs_y = bcy - dep_pos.y
                            end
                            local obs_proj = v_obs_x * dep_dir_x + v_obs_y * dep_dir_y
                            if obs_proj <= 0.1 then
                              local cur_cl_x = math.max(min_x, math.min(max_x, px2))
                              local cur_cl_y = math.max(min_y, math.min(max_y, py2))
                              local cur_vx = cur_cl_x - px2
                              local cur_vy = cur_cl_y - py2
                              local cur_dist_sq = cur_vx * cur_vx + cur_vy * cur_vy
                              if cur_dist_sq >= (init_dist_sq - 0.05) then
                                ignore_departing_obs = true
                              end
                            end
                          end

                          if ignore_departing_obs and options then
                            options.has_close_obstacle = true
                          end
                        end

                        if not ignore_departing_obs then
                          local is_foreign_vehicle = not is_same_group_vehicle and (ent.type == "car" or ent.type == "spider-vehicle")
                          if is_foreign_vehicle and options then
                            options.foreign_vehicles = options.foreign_vehicles or {}
                            table.insert(options.foreign_vehicles, ent)
                            if options.check_foreign_vehicles then
                              return false
                            end
                          end

                          if options and options.find_first_obstacle then
                            if cl_t2 < first_obs_dist then
                              first_obs_dist = cl_t2
                              first_obs = {
                                type = "entity",
                                entity = ent,
                                box = { min_x = min_x, max_x = max_x, min_y = min_y, max_y = max_y },
                                hit_pos = { x = px2, y = py2 }
                              }
                            end
                          else
                            return false
                          end
                        end
                      end
                    end
                  end
                end
              end
            end

            if first_obs then
              options.first_obstacle = first_obs
              return false
            end
          end
        end

        
        local need_tile_steps = not (options and options.collect_gates)
        if need_tile_steps and mtype == "ground" then
          local water_clearance_r = (v_size_safe / 2.0) + full_base_buf
          local w_seg_min_x = (p1.x < p2.x and p1.x or p2.x) - water_clearance_r
          local w_seg_max_x = (p1.x > p2.x and p1.x or p2.x) + water_clearance_r
          local w_seg_min_y = (p1.y < p2.y and p1.y or p2.y) - water_clearance_r
          local w_seg_max_y = (p1.y > p2.y and p1.y or p2.y) + water_clearance_r

          local ok, w_count = pcall(surface.count_tiles_filtered, {
            area = { { w_seg_min_x, w_seg_min_y }, { w_seg_max_x, w_seg_max_y } },
            collision_mask = "water_tile",
            limit = 1
          })
          if ok and w_count == 0 then
            
            if is_impassable_tile(surface, p1.x, p1.y) or is_impassable_tile(surface, p2.x, p2.y) then
              if options and options.find_first_obstacle then
                options.first_obstacle = { type = "tile", hit_pos = { x = p1.x, y = p1.y } }
              end
              return false
            end
            need_tile_steps = false
          end
        elseif need_tile_steps and mtype == "water" then
          local land_clearance_r = (options and options.water_center_only) and 0.25 or ((v_size_safe / 2.0) + full_base_buf)
          local g_seg_min_x = (p1.x < p2.x and p1.x or p2.x) - land_clearance_r
          local g_seg_max_x = (p1.x > p2.x and p1.x or p2.x) + land_clearance_r
          local g_seg_min_y = (p1.y < p2.y and p1.y or p2.y) - land_clearance_r
          local g_seg_max_y = (p1.y > p2.y and p1.y or p2.y) + land_clearance_r

          local ok, g_count = pcall(surface.count_tiles_filtered, {
            area = { { g_seg_min_x, g_seg_min_y }, { g_seg_max_x, g_seg_max_y } },
            collision_mask = "ground_tile",
            limit = 1
          })
          if ok and g_count == 0 then
            
            if is_impassable_tile(surface, p1.x, p1.y) or is_impassable_tile(surface, p2.x, p2.y) then
              if options and options.find_first_obstacle then
                options.first_obstacle = { type = "tile", hit_pos = { x = p1.x, y = p1.y } }
              end
              return false
            end
            need_tile_steps = false
          end
        end

        
        if need_tile_steps then
          local use_tile_buffer = (mtype == "ground") or (mtype == "water" and not (options and options.water_center_only))
          local step_size = 0.5
          local steps = math.ceil(dist / step_size)
          for s = 0, steps do
            local ratio = s / steps
            local px = p1.x + dx * ratio
            local py = p1.y + dy * ratio
            local step_dist = cumulative_dist + (dist * ratio)

            local curr_buf = full_base_buf
            if not (options and options.full_buffer) and step_dist < v_size_safe then
              local t = math.max(0, step_dist / v_size_safe)
              curr_buf = 0.1 + t * (full_base_buf - 0.1)
            end
            local tile_clearance_r = (v_size_safe / 2.0) + curr_buf

            local hit_tile = false
            if use_tile_buffer then
              hit_tile = is_tile_buffer_colliding(surface, px, py, tile_clearance_r, step_dist)
            else
              hit_tile = is_impassable_tile(surface, px, py)
            end
            if hit_tile then
              if options and options.find_first_obstacle then
                options.first_obstacle = {
                  type = "tile",
                  hit_pos = { x = px, y = py }
                }
              end
              return false
            end
          end
        end
        
        cumulative_dist = cumulative_dist + dist
      end
    end

    
    return true
  end

end
