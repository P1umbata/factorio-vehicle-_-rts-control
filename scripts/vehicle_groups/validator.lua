



local Validator = {}

Validator.master_is_obstacle = AD_collision.master_is_obstacle
Validator.dist_to_bbox = AD_collision.dist_to_bbox
Validator.is_water_tile = AD_collision.is_water_tile

local function find_filtered_colliders(surf, pos, radius)
  local filter_types = AD_collision.get_non_obstacle_filter_types and AD_collision.get_non_obstacle_filter_types(false)
  if filter_types and #filter_types > 0 then
    return surf.find_entities_filtered{
      position = pos,
      radius = radius,
      type = filter_types,
      invert = true,
    }
  end
  return surf.find_entities_filtered{position = pos, radius = radius}
end

local function make_obs_data(ent, include_pos)
  local min_x, max_x, min_y, max_y = AD_collision.master_get_entity_world_bbox(ent)
  local entry = {
    ent = ent,
    min_x = min_x,
    max_x = max_x,
    min_y = min_y,
    max_y = max_y,
  }
  if include_pos then
    entry.pos = { x = ent.position.x, y = ent.position.y }
  end
  return entry
end

local function dist_to_obs_data(pos, obs)
  if obs.min_x and AD_collision.dist_to_bbox_coords then
    return AD_collision.dist_to_bbox_coords(pos.x, pos.y, obs.min_x, obs.max_x, obs.min_y, obs.max_y)
  end
  return Validator.dist_to_bbox(pos, obs.ent)
end


function Validator.is_water_buffer_colliding(surf, pos, radius)
  local ok, w_count = pcall(surf.count_tiles_filtered, {
    area = { { pos.x - radius, pos.y - radius }, { pos.x + radius, pos.y + radius } },
    collision_mask = "water_tile",
    limit = 1
  })
  if ok and w_count == 0 then
    return Validator.is_water_tile(surf, pos)
  end
  return AD_collision.is_water_tile_near(surf, pos.x, pos.y, radius)
end


function Validator.has_clear_entrance(surf, pos, vehicle, selected_ids, v_radius, cached_obstacles, base_buf, avoid_rocks, avoid_trees)
  base_buf = base_buf or 0.5
  local clearance = v_radius + base_buf
  local corridor_clearance = math.max(v_radius + 0.3, clearance - 0.5)
  local probe_dist = 2.5
  local steps = 4

  local obstacles = cached_obstacles
  if not obstacles then
    local colliders = find_filtered_colliders(surf, pos, v_radius + probe_dist + 8.5)
    obstacles = {}
    local obs_opts = {
      selected_ids = selected_ids,
      mtype = "ground",
      avoid_rocks = avoid_rocks,
      avoid_trees = avoid_trees
    }
    for _, ent in ipairs(colliders) do
      if AD_collision.master_is_obstacle(ent, vehicle, obs_opts) then
        table.insert(obstacles, make_obs_data(ent, false))
      end
    end
  end

  for k = 0, 7 do
    local angle = (k / 8.0) * 2 * math.pi
    local start_x = pos.x + math.cos(angle) * probe_dist
    local start_y = pos.y + math.sin(angle) * probe_dist
    local dx = pos.x - start_x
    local dy = pos.y - start_y

    local direction_clear = true
    for s = 0, steps do
      local ratio = s / steps
      local px = start_x + dx * ratio
      local py = start_y + dy * ratio

      if Validator.is_water_tile(surf, {x = px, y = py}) then
        direction_clear = false
        break
      end

      local test_pos = {x = px, y = py}
      for _, obs in ipairs(obstacles) do
        if dist_to_obs_data(test_pos, obs) < corridor_clearance then
          direction_clear = false
          break
        end
      end

      if not direction_clear then
        break
      end
    end

    if direction_clear then
      return true 
    end
  end

  return false 
end



function Validator.build_spatial_cache(surf, center, radius, vehicle, selected_ids, movement_type)
  if not (surf and surf.valid and center and center.x and center.y and radius and radius > 0) then
    return nil
  end

  local search_buffer = 12.0
  local colliders = find_filtered_colliders(surf, center, radius + search_buffer)

  local base_buf, _, _, _, avoid_rocks, avoid_trees = AD_vehicle.master_get_vehicle_buffer(vehicle)
  local mtype = movement_type or (vehicle and AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground"

  local obs_opts = {
    selected_ids = selected_ids,
    mtype = mtype,
    avoid_rocks = avoid_rocks,
    avoid_trees = avoid_trees
  }

  local obstacles = {}
  for _, ent in ipairs(colliders) do
    if ent and ent.valid then
      if AD_collision.master_is_obstacle(ent, vehicle, obs_opts) then
        table.insert(obstacles, make_obs_data(ent, true))
      end
    end
  end

  return {
    surface = surf,
    center = { x = center.x, y = center.y },
    radius = radius,
    search_radius = radius + search_buffer,
    obstacles = obstacles,
    obstacle_count = #obstacles,
    mtype = mtype
  }
end

function Validator.is_valid_ground_pos(surf, pos, vehicle, selected_ids, spatial_cache)
  local _, _, v_size, _, avoid_rocks, avoid_trees = AD_vehicle.master_get_vehicle_buffer(vehicle)
  local v_radius = (v_size or 2.0) / 2.0
  local base_buf = 0.5

  
  local water_buf = v_radius + base_buf
  if Validator.is_water_buffer_colliding(surf, pos, water_buf) then
    return false
  end

  
  local clearance = v_radius + base_buf
  local probe_dist = 2.5
  local search_r = v_radius + probe_dist + 8.5

  local obstacles = {}
  local use_cache = spatial_cache and spatial_cache.obstacles and
                    (((pos.x - spatial_cache.center.x)^2 + (pos.y - spatial_cache.center.y)^2) <= (spatial_cache.radius * spatial_cache.radius))

  if use_cache then
    local cutoff_sq = (search_r + 6.0) * (search_r + 6.0)
    for _, obs_data in ipairs(spatial_cache.obstacles) do
      local ent = obs_data.ent
      if ent and ent.valid then
        local opos = obs_data.pos
        local dx = opos.x - pos.x
        local dy = opos.y - pos.y
        if (dx * dx + dy * dy) <= cutoff_sq then
          if dist_to_obs_data(pos, obs_data) < clearance then
            return false
          end
          table.insert(obstacles, obs_data)
        end
      end
    end
  else
    local colliders = find_filtered_colliders(surf, pos, search_r)
    local obs_opts = {
      selected_ids = selected_ids,
      mtype = "ground",
      avoid_rocks = avoid_rocks,
      avoid_trees = avoid_trees
    }
    for _, ent in ipairs(colliders) do
      if AD_collision.master_is_obstacle(ent, vehicle, obs_opts) then
        local obs_data = make_obs_data(ent, false)
        if dist_to_obs_data(pos, obs_data) < clearance then
          return false
        end
        table.insert(obstacles, obs_data)
      end
    end
  end

  
  if not Validator.has_clear_entrance(surf, pos, vehicle, selected_ids, v_radius, obstacles, base_buf, avoid_rocks, avoid_trees) then
    return false
  end

  return true
end

function Validator.is_valid_water_pos(surf, pos, vehicle, selected_ids, spatial_cache)
  if not Validator.is_water_tile(surf, pos) then
    return false
  end

  local _, _, v_size = AD_vehicle.master_get_vehicle_buffer(vehicle)
  local v_radius = (v_size or 3.0) / 2.0
  local check_radius = v_radius + 0.5

  
  local use_cache = spatial_cache and spatial_cache.obstacles and
                    (((pos.x - spatial_cache.center.x)^2 + (pos.y - spatial_cache.center.y)^2) <= (spatial_cache.radius * spatial_cache.radius))

  if use_cache then
    local cutoff_sq = (check_radius + 4.0) * (check_radius + 4.0)
    for _, obs_data in ipairs(spatial_cache.obstacles) do
      local ent = obs_data.ent
      if ent and ent.valid then
        local opos = obs_data.pos
        local dx = opos.x - pos.x
        local dy = opos.y - pos.y
        if (dx * dx + dy * dy) <= cutoff_sq then
          if dist_to_obs_data(pos, obs_data) < check_radius then
            return false
          end
        end
      end
    end
  else
    local colliders = find_filtered_colliders(surf, pos, check_radius)
    local obs_opts = {selected_ids = selected_ids, mtype = "water"}
    for _, ent in ipairs(colliders) do
      if AD_collision.master_is_obstacle(ent, vehicle, obs_opts) then
        return false
      end
    end
  end

  
  local water_corridors = 0
  local probe_dist = math.max(2.0, check_radius)
  for ang_step = 0, 7 do
    local test_ang = (ang_step / 8) * 2 * math.pi
    local tx = pos.x + math.cos(test_ang) * probe_dist
    local ty = pos.y + math.sin(test_ang) * probe_dist
    if Validator.is_water_tile(surf, {x = tx, y = ty}) then
      water_corridors = water_corridors + 1
    end
  end

  return water_corridors >= 2
end


function Validator.find_nearest_shore_water_pos(surf, target, vehicle, selected_ids, max_search_radius)
  if not (surf and surf.valid and target and target.x and target.y) then return nil end

  
  if Validator.is_valid_water_pos(surf, target, vehicle, selected_ids) then
    return { x = target.x, y = target.y }
  end

  local max_r = max_search_radius or 25.0
  local step = 0.5

  
  for r = step, max_r, step do
    local n_angles = math.max(8, math.ceil(r * 4))
    for i = 0, n_angles - 1 do
      local ang = (i / n_angles) * 2 * math.pi
      local cand = {
        x = target.x + math.cos(ang) * r,
        y = target.y + math.sin(ang) * r,
      }
      if Validator.is_valid_water_pos(surf, cand, vehicle, selected_ids) then
        return cand
      end
    end
  end

  return nil
end

function Validator.is_valid_point_for_vehicle(surf, pos, vehicle, movement_type, selected_ids, spatial_cache)
  if movement_type == "flying" then
    return true
  end

  if movement_type == "spider" or (vehicle and vehicle.valid and vehicle.type == "spider-vehicle") then
    return not Validator.is_water_tile(surf, pos)
  end

  if movement_type == "water" then
    return Validator.is_valid_water_pos(surf, pos, vehicle, selected_ids, spatial_cache)
  end

  if movement_type == "amphibious" then
    local _, _, v_size, _, avoid_rocks, avoid_trees = AD_vehicle.master_get_vehicle_buffer(vehicle)
    local v_radius = (v_size or 2.0) / 2.0
    local clearance = v_radius + 0.5
    local check_radius = v_radius + 8.5

    local use_cache = spatial_cache and spatial_cache.obstacles and
                      (((pos.x - spatial_cache.center.x)^2 + (pos.y - spatial_cache.center.y)^2) <= (spatial_cache.radius * spatial_cache.radius))

    if use_cache then
      local cutoff_sq = (check_radius + 5.0) * (check_radius + 5.0)
      for _, obs_data in ipairs(spatial_cache.obstacles) do
        local ent = obs_data.ent
        if ent and ent.valid then
          local opos = obs_data.pos
          local dx = opos.x - pos.x
          local dy = opos.y - pos.y
          if (dx * dx + dy * dy) <= cutoff_sq then
            if dist_to_obs_data(pos, obs_data) < clearance then
              return false
            end
          end
        end
      end
      return true
    else
      local colliders = find_filtered_colliders(surf, pos, check_radius)
      local obs_opts = {
        selected_ids = selected_ids,
        mtype = "amphibious",
        avoid_rocks = avoid_rocks,
        avoid_trees = avoid_trees
      }
      for _, ent in ipairs(colliders) do
        if AD_collision.master_is_obstacle(ent, vehicle, obs_opts) then
          if Validator.dist_to_bbox(pos, ent) < clearance then
            return false
          end
        end
      end
      return true
    end
  end

  
  return Validator.is_valid_ground_pos(surf, pos, vehicle, selected_ids, spatial_cache)
end


function Validator.filter_candidate_spots(surf, raw_spots, ref_vehicle, movement_type, selected_ids, spatial_cache)
  local valid_pool = {}
  for _, pt in ipairs(raw_spots) do
    if Validator.is_valid_point_for_vehicle(surf, pt, ref_vehicle, movement_type, selected_ids, spatial_cache) then
      table.insert(valid_pool, pt)
    end
  end
  return valid_pool
end










function Validator.is_valid_aura_shift(surf, pos, vehicle, partner_unit_number, movement_type)
  if not (surf and surf.valid and pos and pos.x and pos.y and vehicle and vehicle.valid) then
    return false
  end

  movement_type = movement_type or (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground"

  if movement_type == "flying" then
    return true
  end

  if movement_type == "spider" or vehicle.type == "spider-vehicle" then
    return not Validator.is_water_tile(surf, pos)
  end

  local is_water = Validator.is_water_tile(surf, pos)
  if movement_type == "water" then
    if not is_water then return false end
  elseif movement_type == "ground" then
    if is_water then return false end
  end

  local cbox = vehicle.prototype and vehicle.prototype.collision_box or vehicle.collision_box
  local hw = (cbox and cbox.right_bottom and cbox.left_top) and (math.abs(cbox.right_bottom.x - cbox.left_top.x) / 2.0) or 1.2
  local hh = (cbox and cbox.right_bottom and cbox.left_top) and (math.abs(cbox.right_bottom.y - cbox.left_top.y) / 2.0) or 1.2
  local half_size = math.max(hw, hh) + 0.05

  local v_proto = vehicle.prototype
  local v_mask = v_proto and v_proto.collision_mask
  local v_mask_layers = v_mask and (v_mask.layers or v_mask)

  local colliders = find_filtered_colliders(surf, pos, half_size + 1.0)

  local obs_opts = {
    mtype = movement_type,
    ignore_vehicles = false,
    v_mask_layers = v_mask_layers
  }

  for _, ent in ipairs(colliders) do
    if ent.valid and ent.unit_number ~= vehicle.unit_number and ent.unit_number ~= partner_unit_number then
      if AD_collision and AD_collision.master_is_obstacle and AD_collision.master_is_obstacle(ent, vehicle, obs_opts) then
        if Validator.dist_to_bbox(pos, ent) < half_size then
          return false
        end
      end
    end
  end

  return true
end

return Validator
