


local AuraRescue = {}
local Validator = require("scripts.vehicle_groups.validator")

local function is_spider_or_flying(vehicle, mtype, state)
  if state and (state.is_spider or state.movement_type == "flying" or state.movement_type == "spider") then return true end
  if not (vehicle and vehicle.valid) then return false end
  if vehicle.type == "spider-vehicle" then return true end
  if not mtype and AD_vehicle and AD_vehicle.master_get_vehicle_movement_type then
    mtype = AD_vehicle.master_get_vehicle_movement_type(vehicle)
  end
  if mtype == "flying" or mtype == "spider" then return true end
  if AD_vehicle then
    if AD_vehicle.is_flying_vehicle and AD_vehicle.is_flying_vehicle(vehicle) then return true end
    if AD_vehicle.is_spider_vehicle and AD_vehicle.is_spider_vehicle(vehicle) then return true end
    if AD_vehicle.is_walking_spider and AD_vehicle.is_walking_spider(vehicle) then return true end
  end
  return false
end
AuraRescue.is_spider_or_flying = is_spider_or_flying


function AuraRescue.get_hazard_count(vehicle, test_pos, mtype, proximity_buffer, state)
  if not (vehicle and vehicle.valid and test_pos and test_pos.x and test_pos.y) then return 0 end
  state = state or (mod and mod.vehicles and vehicle.unit_number and mod.vehicles[vehicle.unit_number])
  mtype = mtype or (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground"
  if is_spider_or_flying(vehicle, mtype, state) then return 0 end

  local surface = vehicle.surface
  local c_box = vehicle.prototype and vehicle.prototype.collision_box or vehicle.collision_box
  local v_w = (c_box and c_box.right_bottom and c_box.left_top) and math.abs(c_box.right_bottom.x - c_box.left_top.x) or 3.0
  local v_h = (c_box and c_box.right_bottom and c_box.left_top) and math.abs(c_box.right_bottom.y - c_box.left_top.y) or 3.0
  local hw = v_w / 2.0
  local hh = v_h / 2.0
  local buf = proximity_buffer or 0.5
  local buf_hw = hw + buf
  local buf_hh = hh + buf

  local ang = (vehicle.orientation or 0) * 2 * math.pi
  local ca = math.cos(ang)
  local sa = math.sin(ang)

  
  local local_pts = {
    { x = 0, y = 0 },
    
    { x = -hw, y = -hh }, { x = hw, y = -hh }, { x = hw, y = hh }, { x = -hw, y = hh },
    
    { x = 0, y = -hh }, { x = hw, y = 0 }, { x = 0, y = hh }, { x = -hw, y = 0 },
    
    { x = -buf_hw, y = -buf_hh }, { x = buf_hw, y = -buf_hh }, { x = buf_hw, y = buf_hh }, { x = -buf_hw, y = buf_hh },
    
    { x = 0, y = -buf_hh }, { x = buf_hw, y = 0 }, { x = 0, y = buf_hh }, { x = -buf_hw, y = 0 },
  }

  local hazard_pts = 0
  local haz_dx = 0
  local haz_dy = 0
  local tile_cache = {}
  for _, lp in ipairs(local_pts) do
    local pt = {
      x = test_pos.x + (lp.x * ca - lp.y * sa),
      y = test_pos.y + (lp.x * sa + lp.y * ca)
    }
    local tx = math.floor(pt.x)
    local ty = math.floor(pt.y)
    local tkey = tx .. "_" .. ty

    local is_haz = tile_cache[tkey]
    if is_haz == nil then
      local is_water = AD_collision and AD_collision.is_water_tile and AD_collision.is_water_tile(surface, pt)
      local tile = surface.get_tile(pt.x, pt.y)
      local is_lava = tile and tile.valid and string.find(string.lower(tile.name or ""), "lava") ~= nil

      is_haz = false
      if mtype == "water" then
        local is_shore_grace = state and (
          (state.shore_departure_grace_until and game.tick <= state.shore_departure_grace_until) or
          (state.shore_docking_grace_until and game.tick <= state.shore_docking_grace_until) or
          (state.arrived and (game.tick - state.arrived <= 300)) or
          (state.goal and ((test_pos.x - state.goal.x)^2 + (test_pos.y - state.goal.y)^2 <= 25.0))
        )
        if is_shore_grace then
          if is_lava then is_haz = true end
        else
          if (not is_water) or is_lava then is_haz = true end
        end
      elseif mtype == "amphibious" or mtype == "spider" then
        if is_lava then is_haz = true end
      else 
        if is_water or is_lava then is_haz = true end
      end
      tile_cache[tkey] = is_haz
    end

    if is_haz then
      hazard_pts = hazard_pts + 1
      haz_dx = haz_dx + (pt.x - test_pos.x)
      haz_dy = haz_dy + (pt.y - test_pos.y)
    end
  end

  
  local check_radius = math.max(buf_hw, buf_hh) + 0.1
  local ents = surface.find_entities_filtered{
    position = test_pos,
    radius = check_radius,
  }
  local v_proto = vehicle.prototype
  local v_mask = v_proto and v_proto.collision_mask
  local v_mask_layers = v_mask and (v_mask.layers or v_mask)

  for _, ent in pairs(ents) do
    if ent.valid and ent.unit_number ~= vehicle.unit_number then
      local is_obs, cat = AD_collision and AD_collision.master_is_obstacle and AD_collision.master_is_obstacle(ent, vehicle, {
        mtype = mtype,
        ignore_vehicles = true,
        v_mask_layers = v_mask_layers,
      })
      if is_obs then
        local box = ent.prototype and ent.prototype.collision_box
        if box and box.left_top and (box.right_bottom.x - box.left_top.x > 0) then
          local e_pos = ent.position
          local e_min_x = e_pos.x + box.left_top.x
          local e_max_x = e_pos.x + box.right_bottom.x
          local e_min_y = e_pos.y + box.left_top.y
          local e_max_y = e_pos.y + box.right_bottom.y
          if (test_pos.x + buf_hw >= e_min_x and test_pos.x - buf_hw <= e_max_x and
              test_pos.y + buf_hh >= e_min_y and test_pos.y - buf_hh <= e_max_y) then
            hazard_pts = hazard_pts + 1
            haz_dx = haz_dx + (e_pos.x - test_pos.x)
            haz_dy = haz_dy + (e_pos.y - test_pos.y)
          end
        else
          hazard_pts = hazard_pts + 1
          local ep = ent.position
          haz_dx = haz_dx + (ep.x - test_pos.x)
          haz_dy = haz_dy + (ep.y - test_pos.y)
        end
      end
    end
  end

  return hazard_pts, haz_dx, haz_dy
end


function AuraRescue.is_in_hazard(vehicle, state, mtype, proximity_buffer)
  if not (vehicle and vehicle.valid) then return false, 0, 0, 0 end
  state = state or (mod and mod.vehicles and vehicle.unit_number and mod.vehicles[vehicle.unit_number])

  
  if state and state._hazard_cache_tick == game.tick then
    return state._is_in_haz, state._haz_count, state._haz_hx, state._haz_hy
  end

  local cnt, hx, hy = AuraRescue.get_hazard_count(vehicle, vehicle.position, mtype, proximity_buffer or 0.5, state)
  local is_haz = (cnt > 0)
  hx = hx or 0
  hy = hy or 0

  if state then
    state._hazard_cache_tick = game.tick
    state._is_in_haz = is_haz
    state._haz_count = cnt
    state._haz_hx = hx
    state._haz_hy = hy
  end

  return is_haz, cnt, hx, hy
end



function AuraRescue.scan_surroundings(vehicle, state, mode)
  if not (vehicle and vehicle.valid) then return nil end
  mode = "drive"

  local surface = vehicle.surface
  local pos = vehicle.position
  local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle) or "ground"
  if is_spider_or_flying(vehicle, mtype, state) then return nil end

  local is_in_haz, haz_count, hx, hy = AuraRescue.is_in_hazard(vehicle, state, mtype, 0.5)

  local scan_interval = 45

  
  if state and state.cached_drive_safe_pos and state.cached_drive_safe_tick and (game.tick - state.cached_drive_safe_tick < 45) then
    local cpos = state.cached_drive_safe_pos
    local dx = cpos.x - pos.x
    local dy = cpos.y - pos.y
    local d = math.sqrt(dx * dx + dy * dy)
    if d > 0.5 then
      local is_direct = true
      if AD_path and AD_path.master_validate_direct_path then
        local line = { { position = pos }, { position = cpos } }
        is_direct = (AD_path.master_validate_direct_path(line, vehicle, state) == true)
      end
      return {
        is_in_hazard = is_in_haz,
        hazard_count = haz_count,
        safe_pos = cpos,
        pull_vector = (d > 0.001) and { x = dx / d, y = dy / d } or { x = 0, y = 0 },
        distance = d,
        is_direct_clear = is_direct,
      }
    else
      state.cached_drive_safe_pos = nil
      state.cached_drive_safe_tick = nil
    end
  end

  local base_buf, exp_box, v_size, c_box = AD_vehicle.master_get_vehicle_buffer(vehicle, state)
  local veh_radius = (v_size or 3.0) / 2.0
  local orient_rad = (vehicle.orientation or 0) * 2 * math.pi

  
  local nearby_cars = surface.find_entities_filtered{
    position = pos,
    radius = veh_radius + 2.5,
    type = {"car", "spider-vehicle"},
  }
  for _, c_ent in ipairs(nearby_cars) do
    if c_ent.valid and c_ent.unit_number ~= vehicle.unit_number then
      local c_dx = c_ent.position.x - pos.x
      local c_dy = c_ent.position.y - pos.y
      local c_dist = math.sqrt(c_dx * c_dx + c_dy * c_dy)
      if c_dist > 0.001 then
        local weight = math.max(1.0, 3.0 - c_dist)
        hx = (hx or 0) + (c_dx / c_dist) * weight
        hy = (hy or 0) + (c_dy / c_dist) * weight
      end
    end
  end

  
  local base_escape_ang
  if (hx * hx + hy * hy) > 0.001 then
    base_escape_ang = math.atan2(-hy, -hx)
  else
    base_escape_ang = orient_rad + math.pi
  end

  
  local angle_offsets = {
    0,
    math.pi / 6,
    -math.pi / 6,
    math.pi / 3,
    -math.pi / 3,
    math.pi / 2,
    -math.pi / 2,
    2 * math.pi / 3,
    -2 * math.pi / 3,
    5 * math.pi / 6,
    -5 * math.pi / 6,
    math.pi
  }

  local inner_r = math.max(1.8, veh_radius + 0.8) * 2.0
  local rings = { inner_r, inner_r + 2.4, inner_r + 5.0 }

  local spatial_cache = nil
  if Validator and Validator.build_spatial_cache then
    local scan_radius = rings[#rings] + 2.0
    spatial_cache = Validator.build_spatial_cache(surface, pos, scan_radius, vehicle, nil, mtype)
  end

  local check_safe_cache = {}
  local function check_safe(cand_pos)
    local kx = math.floor(cand_pos.x * 4 + 0.5)
    local ky = math.floor(cand_pos.y * 4 + 0.5)
    local key = kx .. "_" .. ky
    local cached = check_safe_cache[key]
    if cached ~= nil then
      return cached
    end

    local is_valid = false
    if Validator and Validator.is_valid_point_for_vehicle then
      is_valid = (Validator.is_valid_point_for_vehicle(surface, cand_pos, vehicle, mtype, nil, spatial_cache) == true)
    end
    check_safe_cache[key] = is_valid
    return is_valid
  end

  local best_cand = nil

  
  local grid = {}
  for r_idx, radius in ipairs(rings) do
    grid[r_idx] = {}
    for a_idx, ang_off in ipairs(angle_offsets) do
      local test_ang = base_escape_ang + ang_off
      local cand_pos = {
        x = pos.x + math.cos(test_ang) * radius,
        y = pos.y + math.sin(test_ang) * radius
      }
      grid[r_idx][a_idx] = {
        pos = cand_pos,
        safe = check_safe(cand_pos)
      }
    end
  end

  local is_bounced = function(cand_pos)
    if not (state and state.bounced_positions) then return false end
    for i = #state.bounced_positions, 1, -1 do
      local b = state.bounced_positions[i]
      if game.tick > b.until_tick then
        table.remove(state.bounced_positions, i)
      else
        local dist_sq = (cand_pos.x - b.x)^2 + (cand_pos.y - b.y)^2
        if dist_sq < 2.25 then 
          return true
        end
      end
    end
    return false
  end

  
  local best_score = -1
  for r_idx = 1, #rings do
    local ring_best_cand = nil
    local ring_best_score = -1
    local ring_has_good_clearance = false

    for a_idx = 1, #angle_offsets do
      local cell = grid[r_idx][a_idx]
      if cell.safe and not is_bounced(cell.pos) then
        local safe_neighbors = 0
        local total_neighbors = 0
        local a_prev = (a_idx == 1) and #angle_offsets or (a_idx - 1)
        local a_next = (a_idx == #angle_offsets) and 1 or (a_idx + 1)

        
        for dr = -1, 1 do
          local nr = r_idx + dr
          if nr >= 1 and nr <= #rings then
            for _, na in ipairs({a_prev, a_idx, a_next}) do
              if not (dr == 0 and na == a_idx) then
                total_neighbors = total_neighbors + 1
                if grid[nr][na] and grid[nr][na].safe then
                  safe_neighbors = safe_neighbors + 1
                end
              end
            end
          end
        end

        
        local clearance_index = (total_neighbors > 0) and (safe_neighbors / total_neighbors) or 0
        local dir_score = (13 - a_idx) * 0.1
        local cand_score = (clearance_index * 10.0) + dir_score

        if clearance_index >= 0.5 then
          ring_has_good_clearance = true
          if cand_score > ring_best_score then
            ring_best_score = cand_score
            ring_best_cand = cell.pos
          end
        end

        
        local overall_score = cand_score + (4 - r_idx) * 2.0
        if overall_score > best_score then
          best_score = overall_score
          best_cand = cell.pos
        end
      end
    end

    
    if ring_has_good_clearance and ring_best_cand then
      best_cand = ring_best_cand
      break
    end
  end

  
  if AD_sensors and AD_sensors.thought and AD_sensors.thought.draw_rescue_scanner then
    AD_sensors.thought.draw_rescue_scanner(vehicle, state, rings, angle_offsets, grid, best_cand, mode, scan_interval)
  end

  if state then
    if best_cand then
      state.cached_drive_safe_pos = best_cand
      state.cached_drive_safe_tick = game.tick
    else
      state.cached_drive_safe_pos = nil
      state.cached_drive_safe_tick = nil
    end
  end

  local pull_vector = nil
  local dist = 0
  if best_cand then
    local dx = best_cand.x - pos.x
    local dy = best_cand.y - pos.y
    dist = math.sqrt(dx * dx + dy * dy)
    if dist > 0.001 then
      pull_vector = { x = dx / dist, y = dy / dist }
    else
      pull_vector = { x = 0, y = 0 }
    end
  end

  local is_direct_clear = true
  if mode == "drive" then
    if best_cand and AD_path and AD_path.master_validate_direct_path then
      local line = { { position = pos }, { position = best_cand } }
      is_direct_clear = (AD_path.master_validate_direct_path(line, vehicle, state) == true)
    else
      is_direct_clear = false
    end
  end

  return {
    is_in_hazard = is_in_haz,
    hazard_count = haz_count,
    safe_pos = best_cand,
    pull_vector = pull_vector,
    distance = dist,
    is_direct_clear = is_direct_clear,
  }
end


function AuraRescue.find_clear_rescue_point(vehicle, state)
  if not (vehicle and vehicle.valid) or is_spider_or_flying(vehicle, nil, state) then return nil end

  
  local has_cache = state and state.cached_drive_safe_pos and state.cached_drive_safe_tick and (game.tick - state.cached_drive_safe_tick < 45)
  if not has_cache then
    if not AuraRescue.can_start_rescue(vehicle, state) then
      return nil
    end
  end

  local scan = AuraRescue.scan_surroundings(vehicle, state, "drive")
  if scan and scan.safe_pos then
    return scan.safe_pos, (scan.is_direct_clear and "direct" or "engine"), scan.pull_vector, scan.distance
  end
  return nil
end
























function AuraRescue.can_start_rescue(vehicle, state)
  if not (vehicle and vehicle.valid and state and mod) or is_spider_or_flying(vehicle, nil, state) then return false end

  
  if state.is_rescue_active then
    return true
  end

  
  if state._rescue_granted_tick == game.tick then
    return true
  end

  
  if mod.rescue_frame_tick ~= game.tick then
    mod.rescue_frame_tick = game.tick
    mod.rescue_frame_count = 0
  end
  mod.rescue_frame_count = mod.rescue_frame_count or 0

  
  if state.last_rescue_attempt_tick and (game.tick - state.last_rescue_attempt_tick < 2) then
    return false
  end

  
  if mod.rescue_frame_count < 2 then
    mod.rescue_frame_count = mod.rescue_frame_count + 1
    state.last_rescue_attempt_tick = game.tick
    state._rescue_granted_tick = game.tick
    return true
  end

  return false
end


function AuraRescue.is_rear_sector_clear(vehicle, state, max_angle_rad)
  if not (vehicle and vehicle.valid) then return false end
  local surface = vehicle.surface
  local pos = vehicle.position
  local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle) or "ground"
  if is_spider_or_flying(vehicle, mtype, state) then return true end

  local orient_rad = (vehicle.orientation or 0) * 2 * math.pi
  local rear_ang = orient_rad + math.pi

  local c_box = vehicle.prototype and vehicle.prototype.collision_box or vehicle.collision_box
  local v_w = (c_box and c_box.right_bottom and c_box.left_top) and math.abs(c_box.right_bottom.x - c_box.left_top.x) or 3.0
  local v_h = (c_box and c_box.right_bottom and c_box.left_top) and math.abs(c_box.right_bottom.y - c_box.left_top.y) or 3.0
  local veh_radius = math.max(v_w, v_h) / 2.0

  local sector_ang = max_angle_rad or (math.pi / 6) 
  local angles = { rear_ang, rear_ang - sector_ang, rear_ang + sector_ang }
  local distances = { veh_radius + 1.2, veh_radius + 2.5, veh_radius + 4.0 }

  local spatial_cache = nil
  if Validator and Validator.build_spatial_cache then
    spatial_cache = Validator.build_spatial_cache(surface, pos, veh_radius + 6.0, vehicle, nil, mtype)
  end

  for _, d in ipairs(distances) do
    for _, a in ipairs(angles) do
      local cand_pos = {
        x = pos.x + math.sin(a) * d,
        y = pos.y - math.cos(a) * d
      }
      if Validator and Validator.is_valid_point_for_vehicle then
        if Validator.is_valid_point_for_vehicle(surface, cand_pos, vehicle, mtype, nil, spatial_cache) == true then
          return true
        end
      end
    end
  end

  return false
end


function AuraRescue.finish_rescue(vehicle, state)
  if not state then return end
  state.is_rescue_active = nil
  state.is_rescue_routing = nil
  state.rescue_routing_start_tick = nil
  state.is_waiting_rescue = nil
  state.waiting_rescue_since = nil
  state.cached_safe_pos = nil
  state.cached_safe_tick = nil
  state.cached_drive_safe_pos = nil
  state.cached_drive_safe_tick = nil
  state._rescue_granted_tick = nil
end


function AuraRescue.request_rescue_slot(vehicle, state)
  return AuraRescue.can_start_rescue(vehicle, state)
end

function AuraRescue.release_rescue_slot(vehicle, state)
  AuraRescue.finish_rescue(vehicle, state)
end

function AuraRescue.update_rescue_slots()
  
end

return AuraRescue
