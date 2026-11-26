AD.entered_file()

local follow_shadow = require("scripts.sensors.follow_shadow")

local follow_sensor = {}
follow_sensor.MAX_ESCORT_VEHICLES = 20




local function get_active_escort_vehicles(player, leader_vehicle_id)
  local escort = {}
  local p_surface = nil
  local leader_veh_ent = nil
  if leader_vehicle_id and mod.vehicles and mod.vehicles[leader_vehicle_id] then
    leader_veh_ent = mod.vehicles[leader_vehicle_id].entity
    p_surface = leader_veh_ent and leader_veh_ent.valid and leader_veh_ent.surface
  elseif player and player.valid then
    local char = player.character
    p_surface = (char and char.valid) and char.surface or player.surface
  end
  if not p_surface then return {} end

  local p_index = player and player.valid and player.index
  local p_data = p_index and mod.player_data and mod.player_data[p_index]
  if p_data then
    p_data.follow_settings = p_data.follow_settings or { min_dist = 1, mid_dist = 10, max_dist = 16, vehicle_spacing = 7, layout_mode = "arc", wing_angle_from = 45, wing_angle_to = 150 }
    p_data.follow_settings.layout_mode = "arc"
    if p_data.follow_settings.wing_angle_from == nil then p_data.follow_settings.wing_angle_from = 45 end
    if p_data.follow_settings.wing_angle_to == nil then p_data.follow_settings.wing_angle_to = 150 end
    p_data.escort_order = p_data.escort_order or {}
  end

  if mod.vehicles then
    for v_id, v_state in pairs(mod.vehicles) do
      local matches = false
      if leader_vehicle_id then
        matches = (v_state.follow_vehicle_id == leader_vehicle_id)
      elseif p_index then
        matches = (v_state.follow == p_index)
      end
      if matches then
        local v = v_state.entity
        if v and v.valid and v.surface == p_surface then
          if p_data and not v_state.follow_order and p_data.escort_order[v_id] then
            v_state.follow_order = p_data.escort_order[v_id]
          end
          table.insert(escort, {
            id = v_id,
            state = v_state,
            entity = v
          })
        end
      end
    end
  end

  if #escort == 0 then return escort end

  
  local max_assigned_order = 0
  local has_unassigned = false
  for _, item in ipairs(escort) do
    if item.state.follow_order then
      if item.state.follow_order > max_assigned_order then
        max_assigned_order = item.state.follow_order
      end
    else
      has_unassigned = true
    end
  end

  
  if max_assigned_order == 0 then
    local char = player and player.character
    local ref_pt = (leader_veh_ent and leader_veh_ent.valid and leader_veh_ent.position) or (char and char.valid and char.position) or (player and player.position)

    table.sort(escort, function(a, b)
      local da = (a.entity.position.x - ref_pt.x)^2 + (a.entity.position.y - ref_pt.y)^2
      local db = (b.entity.position.x - ref_pt.x)^2 + (b.entity.position.y - ref_pt.y)^2
      return da < db
    end)
    for idx, item in ipairs(escort) do
      item.state.follow_order = idx
      item.order = idx
      if p_data and p_data.escort_order then
        p_data.escort_order[item.id] = idx
      end
    end
  elseif has_unassigned then
    
    for _, item in ipairs(escort) do
      if not item.state.follow_order then
        max_assigned_order = max_assigned_order + 1
        item.state.follow_order = max_assigned_order
        item.order = max_assigned_order
        if p_data and p_data.escort_order then
          p_data.escort_order[item.id] = max_assigned_order
        end
      else
        item.order = item.state.follow_order
        if p_data and p_data.escort_order then
          p_data.escort_order[item.id] = item.state.follow_order
        end
      end
    end
  else
    
    for _, item in ipairs(escort) do
      item.order = item.state.follow_order
      if p_data and p_data.escort_order then
        p_data.escort_order[item.id] = item.state.follow_order
      end
    end
  end

  
  table.sort(escort, function(a, b)
    return a.order < b.order
  end)

  return escort
end




function follow_sensor.would_exceed_escort_limit(player_or_index, leader_vehicle_id, candidate_vehicle_ids)
  local p_index = nil
  local player = nil
  if type(player_or_index) == "number" then
    p_index = player_or_index
    player = (game and game.get_player and game.get_player(p_index)) or (AD and AD.ascertain_player and AD.ascertain_player(p_index))
  elseif player_or_index and player_or_index.valid then
    player = player_or_index
    p_index = player.index
  end

  local p_veh_id = nil
  if player and player.valid then
    local pv = player.vehicle or (player.character and player.character.vehicle)
    if pv and pv.valid then
      p_veh_id = pv.unit_number
    end
  end

  local leader_driver_p_index = nil
  if leader_vehicle_id and mod.vehicles and mod.vehicles[leader_vehicle_id] then
    local lv_ent = mod.vehicles[leader_vehicle_id].entity
    if lv_ent and lv_ent.valid then
      local driver = lv_ent.get_driver()
      local d_player = driver and (driver.player or (driver.is_player and driver.is_player() and driver))
      if d_player and d_player.valid then
        leader_driver_p_index = d_player.index
      end
    end
  end

  local current_set = {}
  if mod.vehicles then
    for v_id, v_state in pairs(mod.vehicles) do
      local matches = false
      if leader_vehicle_id then
        matches = (v_state.follow_vehicle_id == leader_vehicle_id)
        if not matches and leader_driver_p_index then
          matches = (v_state.follow == leader_driver_p_index)
        end
      elseif p_index then
        matches = (v_state.follow == p_index)
        if not matches and p_veh_id then
          matches = (v_state.follow_vehicle_id == p_veh_id)
        end
      end
      if matches then
        local v = v_state.entity
        if v and v.valid then
          current_set[v_id] = true
        end
      end
    end
  end

  if candidate_vehicle_ids then
    for _, cand in ipairs(candidate_vehicle_ids) do
      local cand_id = type(cand) == "number" and cand or (cand and (cand.id or (cand.valid and cand.unit_number)))
      if cand_id and (not leader_vehicle_id or cand_id ~= leader_vehicle_id) and (not p_veh_id or cand_id ~= p_veh_id) then
        current_set[cand_id] = true
      end
    end
  end

  local total = 0
  for _ in pairs(current_set) do
    total = total + 1
  end

  local limit = follow_sensor.MAX_ESCORT_VEHICLES or 20
  return (total > limit), total, limit
end




local function get_model_movement_type(model_name, player)
  if not model_name then return "ground" end
  local proto = prototypes.entity and prototypes.entity[model_name]
  if proto and proto.valid and AD_vehicle and AD_vehicle.master_get_vehicle_movement_type then
    return AD_vehicle.master_get_vehicle_movement_type(proto)
  end
  return "ground"
end
follow_sensor.get_model_movement_type = get_model_movement_type





local function get_commander_min_distance(vehicle_size, spacing)
  local vsz = vehicle_size or 2.5
  local sp = spacing or 7.0
  return math.max(4.0, sp * 0.6 + vsz * 0.5)
end
follow_sensor.get_commander_min_distance = get_commander_min_distance







local DEFAULT_TYPE_SETTINGS = {
  ground = {
    mid_dist = 11,
    max_dist = 15,
    mid_auto = true,
    vehicle_spacing = 8,
    wing_angle_from = 40,
    wing_angle_to = 140,
    layout_mode = "arc",
    arc_side = "behind",
  },
  flying = {
    mid_dist = 10,
    max_dist = 16,
    mid_auto = true,
    vehicle_spacing = 7,
    wing_angle_from = 45,
    wing_angle_to = 180,
    layout_mode = "arc",
    arc_side = "behind",
  },
  spider = {
    mid_dist = 12,
    max_dist = 18,
    mid_auto = true,
    vehicle_spacing = 7,
    wing_angle_from = 0,
    wing_angle_to = 180,
    layout_mode = "arc",
    arc_side = "behind",
  },
}
follow_sensor.DEFAULT_TYPE_SETTINGS = DEFAULT_TYPE_SETTINGS





local function get_effective_settings(p_data, model_name, type_name)
  p_data = p_data or {}
  local mtype = type_name or "ground"
  local base_def = DEFAULT_TYPE_SETTINGS[mtype] or DEFAULT_TYPE_SETTINGS["ground"]

  local type_set = (p_data.follow_settings_types and p_data.follow_settings_types[mtype]) or nil
  local model_set = (model_name and p_data.follow_settings_models and p_data.follow_settings_models[model_name]) or nil

  local effective = {}
  local keys = {
    "min_dist", "mid_dist", "max_dist", "mid_auto", "vehicle_spacing",
    "wing_angle_from", "wing_angle_to", "layout_mode", "arc_side"
  }

  local source = "type_default"
  local source_name = mtype

  for _, k in ipairs(keys) do
    if model_set and model_set[k] ~= nil then
      effective[k] = model_set[k]
      source = "model"
      source_name = model_name
    elseif type_set and type_set[k] ~= nil then
      effective[k] = type_set[k]
      if source ~= "model" then
        source = "type"
        source_name = mtype
      end
    elseif base_def[k] ~= nil then
      effective[k] = base_def[k]
    end
  end

  effective.min_dist = effective.min_dist or 1
  effective.max_dist = effective.max_dist or base_def.max_dist or 16
  effective.vehicle_spacing = effective.vehicle_spacing or base_def.vehicle_spacing or 7
  effective.mid_auto = (effective.mid_auto ~= false)
  local min_comm = get_commander_min_distance(2.5, effective.vehicle_spacing or 7)
  if effective.mid_auto then
    effective.mid_dist = math.floor((min_comm + effective.max_dist) / 2 + 0.5)
  else
    effective.mid_dist = effective.mid_dist or base_def.mid_dist or math.floor((min_comm + effective.max_dist) / 2 + 0.5)
  end
  effective.wing_angle_from = effective.wing_angle_from or base_def.wing_angle_from or 40
  effective.wing_angle_to = effective.wing_angle_to or base_def.wing_angle_to or 140
  effective.layout_mode = "arc"
  effective.arc_side = effective.arc_side or "behind"

  return effective, source, source_name
end
follow_sensor.get_effective_settings = get_effective_settings

local function get_vehicle_effective_settings(player, vehicle)
  if not (player and player.valid) then
    return get_effective_settings(nil, nil, nil)
  end
  local p_data = mod.player_data and mod.player_data[player.index]
  if not (vehicle and vehicle.valid) then
    return get_effective_settings(p_data, nil, nil)
  end
  local mtype = (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground"
  return get_effective_settings(p_data, vehicle.name, mtype)
end
follow_sensor.get_vehicle_effective_settings = get_vehicle_effective_settings

























follow_sensor.generate_escort_slots = function(p_pos, count, base_mid, wing_from, wing_to, base_heading, vehicle_size, base_min, base_max, custom_spacing, is_ground_or_amphibious)
  local N = count or 1
  local R1 = base_mid or 10.0
  local v_size = vehicle_size or 2.5
  local base_spacing = tonumber(custom_spacing) or 7.0
  local spacing = math.max(base_spacing, v_size * 1.5)
  local radial_spacing = math.max(base_spacing * 0.9, v_size * 1.4)

  local w_from, w_to, heading
  if wing_to == nil or (type(base_heading) == "number" and base_heading > 1.0 and vehicle_size == nil) then
    w_from = 45
    w_to = 150
    heading = wing_to or base_heading or 0
    v_size = vehicle_size or 2.5
  else
    w_from = math.max(0, math.min(180, tonumber(wing_from) or 45))
    w_to = math.max(0, math.min(180, tonumber(wing_to) or 150))
    heading = base_heading or 0
  end

  if w_from > w_to then
    w_from, w_to = w_to, w_from
  end

  local is_ground = (is_ground_or_amphibious == true)

  
  local FRONT_SAFETY_MARGIN_DEG = 55.0
  local effective_w_from = w_from
  if is_ground then
    effective_w_from = math.max(w_from, FRONT_SAFETY_MARGIN_DEG)
    if effective_w_from > w_to then
      effective_w_from = w_to
    end
  end

  local R_comm = get_commander_min_distance(v_size, base_spacing)
  local R_min = base_min and tonumber(base_min) or R_comm
  if R_min < R_comm then R_min = R_comm end
  local R_max = tonumber(base_max) or math.max(R1 + 4.0, R1 * 1.6)
  if R_min > R1 then R_min = R1 end
  if R_max < R1 then R_max = R1 end

  if N <= 1 then
    local chosen_ang = is_ground and w_to or ((w_from + w_to) * 0.5)
    local angle = heading + math.rad(chosen_ang)
    local dx = math.cos(angle) * R1
    local dy = math.sin(angle) * R1
    return {{
      x = p_pos.x + dx,
      y = p_pos.y + dy,
      dx = dx,
      dy = dy,
      angle = angle,
      radius = R1,
      row = 1,
      wing = "right",
      ang_deg = chosen_ang
    }}
  end

  local spots = {}

  
  if math.abs(w_to - w_from) < 1e-3 then
    if w_from < 5.0 or w_from > 175.0 then
      for i = 1, N do
        local dist = R1 + (i - 1) * spacing
        local angle = heading + math.rad(w_from)
        local dx = math.cos(angle) * dist
        local dy = math.sin(angle) * dist
        table.insert(spots, {
          x = p_pos.x + dx,
          y = p_pos.y + dy,
          dx = dx,
          dy = dy,
          angle = angle,
          radius = dist,
          row = i,
          wing = "center"
        })
      end
      return spots
    else
      local n_right = math.ceil(N / 2)
      local n_left = math.floor(N / 2)
      local max_n = math.max(n_right, n_left)
      for i = 1, max_n do
        local dist = R1 + (i - 1) * spacing
        if i <= n_right then
          local angle = heading + math.rad(w_from)
          local dx = math.cos(angle) * dist
          local dy = math.sin(angle) * dist
          table.insert(spots, {
            x = p_pos.x + dx,
            y = p_pos.y + dy,
            dx = dx,
            dy = dy,
            angle = angle,
            radius = dist,
            row = i,
            wing = "right"
          })
        end
        if i <= n_left then
          local angle = heading - math.rad(w_from)
          local dx = math.cos(angle) * dist
          local dy = math.sin(angle) * dist
          table.insert(spots, {
            x = p_pos.x + dx,
            y = p_pos.y + dy,
            dx = dx,
            dy = dy,
            angle = angle,
            radius = dist,
            row = i,
            wing = "left"
          })
        end
      end
      return spots
    end
  end

  
  
  
  local ring_radii = { R1 }
  local max_steps = 30
  local step = 1
  while step <= max_steps do
    local added = false
    
    local r_in = R1 - step * radial_spacing
    if r_in >= R_min and r_in >= R_comm then
      table.insert(ring_radii, r_in)
      added = true
    end
    
    local r_out = R1 + step * radial_spacing
    if r_out <= (R_max + 0.5) then
      table.insert(ring_radii, r_out)
      added = true
    end
    if not added then break end
    step = step + 1
  end

  local function get_ring_radius(idx)
    if idx <= #ring_radii then
      return ring_radii[idx]
    end
    
    local overflow_step = idx - #ring_radii
    local max_r = R1
    for _, r in ipairs(ring_radii) do
      if r > max_r then max_r = r end
    end
    return max_r + overflow_step * radial_spacing
  end

  local ring_idx = 1
  local min_sep_sq = (spacing * 0.85)^2

  while #spots < N and ring_idx <= 50 do
    local current_R = get_ring_radius(ring_idx)

    
    local half_spacing = spacing * 0.5
    local margin_ratio = math.min(0.85, half_spacing / math.max(0.1, current_R))
    local pole_margin_deg = math.deg(math.asin(margin_ratio))

    
    local v_rad = v_size * 0.5
    local pad_ratio = math.min(0.85, v_rad / math.max(0.1, current_R))
    local pad_deg = math.deg(math.asin(pad_ratio))

    local min_safe_deg = math.max(pole_margin_deg, pad_deg)
    local max_safe_deg = math.min(180.0 - pole_margin_deg, 180.0 - pad_deg)
    if min_safe_deg > max_safe_deg then
      min_safe_deg = 90.0
      max_safe_deg = 90.0
    end

    local eff_from = math.max(effective_w_from + pad_deg, min_safe_deg)
    local eff_to = math.min(w_to - pad_deg, max_safe_deg)
    if eff_from > eff_to then
      local mid_clamp = math.max(min_safe_deg, math.min(max_safe_deg, (effective_w_from + w_to) * 0.5))
      eff_from = mid_clamp
      eff_to = mid_clamp
    end

    local eff_span_deg = eff_to - eff_from
    local arc_len = (eff_span_deg > 0.01) and (math.rad(eff_span_deg) * current_R) or 0
    local cap = (eff_span_deg > 0.01) and math.max(1, math.floor(arc_len / spacing) + 1) or 1

    local rem_needed = N - #spots
    local k_r, k_l
    if rem_needed >= 2 * cap then
      k_r = cap
      k_l = cap
    elseif rem_needed == 1 then
      k_r = 1
      k_l = 0
    else
      k_r = math.min(cap, math.ceil(rem_needed / 2))
      k_l = math.min(cap, math.floor(rem_needed / 2))
    end

    local max_k = math.max(k_r, k_l)
    for j = 0, max_k - 1 do
      
      if j < k_r and #spots < N then
        local ang_deg
        if k_r == 1 or eff_span_deg <= 0.01 then
          ang_deg = is_ground and eff_to or ((eff_from + eff_to) * 0.5)
        else
          if is_ground then
            ang_deg = eff_to - j * (eff_span_deg / (k_r - 1))
          else
            ang_deg = eff_from + j * (eff_span_deg / (k_r - 1))
          end
        end
        local angle = heading + math.rad(ang_deg)
        local dx = math.cos(angle) * current_R
        local dy = math.sin(angle) * current_R
        local cand = {
          x = p_pos.x + dx,
          y = p_pos.y + dy,
          dx = dx,
          dy = dy,
          angle = angle,
          radius = current_R,
          row = ring_idx,
          wing = "right",
          ang_deg = ang_deg
        }
        local collides = false
        for _, s in ipairs(spots) do
          local d_sq = (cand.x - s.x)^2 + (cand.y - s.y)^2
          if d_sq < min_sep_sq then
            collides = true
            break
          end
        end
        if not collides then
          table.insert(spots, cand)
        end
      end

      
      if j < k_l and #spots < N then
        local ang_deg
        if k_l == 1 or eff_span_deg <= 0.01 then
          ang_deg = is_ground and eff_to or ((eff_from + eff_to) * 0.5)
        else
          if is_ground then
            ang_deg = eff_to - j * (eff_span_deg / (k_l - 1))
          else
            ang_deg = eff_from + j * (eff_span_deg / (k_l - 1))
          end
        end
        local angle = heading - math.rad(ang_deg)
        local dx = math.cos(angle) * current_R
        local dy = math.sin(angle) * current_R
        local cand = {
          x = p_pos.x + dx,
          y = p_pos.y + dy,
          dx = dx,
          dy = dy,
          angle = angle,
          radius = current_R,
          row = ring_idx,
          wing = "left",
          ang_deg = ang_deg
        }
        local collides = false
        for _, s in ipairs(spots) do
          local d_sq = (cand.x - s.x)^2 + (cand.y - s.y)^2
          if d_sq < min_sep_sq then
            collides = true
            break
          end
        end
        if not collides then
          table.insert(spots, cand)
        end
      end
    end

    ring_idx = ring_idx + 1
  end

  return spots
end




local function calculate_escort_slot(player, vehicle, state, leader_veh_override)
  local leader_veh = leader_veh_override
    or (player and player.vehicle and player.vehicle.valid and player.vehicle)
    or (player and player.character and player.character.valid and player.character.vehicle)

  local char = player and player.character
  local p_pos = (leader_veh and leader_veh.valid and leader_veh.position) or (char and char.valid and char.position)
  if not p_pos then return nil end

  local escort_list = get_active_escort_vehicles(player, state.follow_vehicle_id)
  local N = #escort_list
  if N == 0 then N = 1 end

  local p_data = player and mod.player_data and mod.player_data[player.index]
  local f_set = p_data and p_data.follow_settings or { min_dist = 1, mid_dist = 10, max_dist = 16, vehicle_spacing = 7, layout_mode = "arc", wing_angle_from = 45, wing_angle_to = 150 }
  local base_spacing = f_set.vehicle_spacing or 7
  local base_max = f_set.max_dist or 16.0
  local base_min = get_commander_min_distance(2.5, base_spacing)
  local base_mid = f_set.mid_dist or math.floor((base_min + base_max) * 0.5)
  local layout_mode = "arc"

  local cur_vid = state.id or (vehicle and vehicle.valid and vehicle.unit_number)

  
  local cache_owner = (leader_veh and mod.vehicles and mod.vehicles[leader_veh.unit_number]) or p_data
  if cache_owner and cache_owner._escort_cache and cache_owner._escort_cache.tick == game.tick and cache_owner._escort_cache.slots[cur_vid] then
    return cache_owner._escort_cache.slots[cur_vid]
  end

  
  local max_vehicle_size = 0
  for _, item in ipairs(escort_list) do
    local vsz = (AD_vehicle and AD_vehicle.master_get_vehicle_metrics and AD_vehicle.master_get_vehicle_metrics(item.entity, item.state, "size")) or 2.5
    if vsz > max_vehicle_size then max_vehicle_size = vsz end
  end
  if max_vehicle_size == 0 then max_vehicle_size = 2.5 end

  local spacing = math.max(6.5, max_vehicle_size * 2.0)
  local radial_spacing = math.max(6.0, max_vehicle_size * 1.8)
  local R1 = base_mid

  leader_veh = leader_veh or (player and player.vehicle and player.vehicle.valid and player.vehicle) or (char and char.valid and char.vehicle)
  local is_tank_leader = false
  if leader_veh and leader_veh.valid then
    local proto = leader_veh.prototype
    if proto and (proto.tank_driving or leader_veh.type == "spider-vehicle" or (string.find(leader_veh.name, "tank") ~= nil)) then
      is_tank_leader = true
    end
  end

  local leader_orientation = (leader_veh and leader_veh.valid and leader_veh.orientation) or (char and char.valid and char.orientation) or 0
  local front_angle = (leader_orientation * 2 * math.pi) - (math.pi / 2)
  local behind_angle = front_angle + math.pi

  
  
  
  local sum_x = 0
  local sum_y = 0
  for _, item in ipairs(escort_list) do
    sum_x = sum_x + item.entity.position.x
    sum_y = sum_y + item.entity.position.y
  end
  local center_x = sum_x / N
  local center_y = sum_y / N
  local player_dist_to_center = math.sqrt((p_pos.x - center_x)^2 + (p_pos.y - center_y)^2)

  local heading = front_angle
  if not is_tank_leader and p_data and not p_data.escort_group_moving and p_data.last_arc_heading then
    heading = p_data.last_arc_heading
  else
    if p_data then
      p_data.last_arc_heading = front_angle
    end
  end

  local convoy_id = "follow_convoy_" .. (player and player.index or (leader_veh and leader_veh.unit_number or "0"))
  if mod.active_convoys and mod.active_convoys[convoy_id] then
    mod.active_convoys[convoy_id] = nil
  end

  for _, item in ipairs(escort_list) do
    local st = item.state
    if st.convoy_id == convoy_id then
      st.convoy_id = nil
      st.convoy_index = nil
      st.convoy_leader = nil
      st.convoy_front = nil
      st.convoy_rear = nil
      st.convoy_status = nil
    end
    st.drive_mode = (st.follow_vehicle_id and "follow_vehicle") or "follow_player"
  end

  
  local clusters = {}
  local cluster_order = {}

  for _, item in ipairs(escort_list) do
    local v_ent = item.entity
    local mtype = (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(v_ent)) or "ground"
    local eff_set = get_effective_settings(p_data, v_ent.name, mtype)
    local prof_key = string.format("%d_%d_%d_%d_%d_%d",
      eff_set.min_dist, eff_set.mid_dist, eff_set.max_dist,
      eff_set.wing_angle_from, eff_set.wing_angle_to,
      eff_set.vehicle_spacing or 7)

    if not clusters[prof_key] then
      clusters[prof_key] = {
        key = prof_key,
        settings = eff_set,
        movement_type = mtype,
        items = {},
      }
      table.insert(cluster_order, prof_key)
    end
    table.insert(clusters[prof_key].items, item)
  end

  local pair_items = {}
  local max_rows = 1

  for _, prof_key in ipairs(cluster_order) do
    local c_data = clusters[prof_key]
    local c_items = c_data.items
    local c_set = c_data.settings
    local c_N = #c_items

    local c_vsize = 0
    for _, it in ipairs(c_items) do
      local vsz = (AD_vehicle and AD_vehicle.master_get_vehicle_metrics and AD_vehicle.master_get_vehicle_metrics(it.entity, it.state, "size")) or 2.5
      if vsz > c_vsize then c_vsize = vsz end
    end
    if c_vsize == 0 then c_vsize = 2.5 end

    local c_mid = c_set.mid_dist
    local c_spacing = c_set.vehicle_spacing or 7
    local c_min = get_commander_min_distance(c_vsize, c_spacing)
    local c_max = c_set.max_dist
    local delta_max = math.max(2.0, c_max - c_mid)

    local is_ground_or_amphibious = (c_data.movement_type == "ground" or c_data.movement_type == "amphibious")
    local c_spots = follow_sensor.generate_escort_slots(
      p_pos,
      c_N,
      c_mid,
      c_set.wing_angle_from or 45,
      c_set.wing_angle_to or 150,
      heading,
      c_vsize,
      c_min,
      c_max,
      c_set.vehicle_spacing or 7,
      is_ground_or_amphibious
    )

    for _, sp in ipairs(c_spots) do
      if sp.row and sp.row > max_rows then
        max_rows = sp.row
      end
    end

    
    local available_spots = {}
    for _, sp in ipairs(c_spots) do
      table.insert(available_spots, sp)
    end

    local remaining_items = {}
    for _, it in ipairs(c_items) do
      table.insert(remaining_items, it)
    end

    local c_pairs = {}
    while #remaining_items > 0 and #available_spots > 0 do
      local best_item_idx = 1
      local best_spot_idx = 1
      local min_score = 999999999

      for r_i, it in ipairs(remaining_items) do
        local ep = it.entity and it.entity.valid and it.entity.position
        if ep then
          for s_i, sp in ipairs(available_spots) do
            local dx = ep.x - sp.x
            local dy = ep.y - sp.y
            local d_sq = dx * dx + dy * dy

            local penalty = 0
            if is_ground_or_amphibious and sp.ang_deg and sp.ang_deg < 60.0 then
              penalty = 10000.0 
            end

            local score = d_sq + penalty
            if score < min_score then
              min_score = score
              best_item_idx = r_i
              best_spot_idx = s_i
            end
          end
        end
      end

      local matched_item = table.remove(remaining_items, best_item_idx)
      local matched_spot = table.remove(available_spots, best_spot_idx)

      table.insert(c_pairs, {
        id = matched_item.id,
        entity = matched_item.entity,
        state = matched_item.state,
        slot = matched_spot,
        settings = c_set,
        delta_max = delta_max,
        c_min = c_min,
        c_mid = c_mid,
        c_max = c_max,
      })
    end

    
    for _, rem_it in ipairs(remaining_items) do
      table.insert(c_pairs, {
        id = rem_it.id,
        entity = rem_it.entity,
        state = rem_it.state,
        slot = c_spots[1] or p_pos,
        settings = c_set,
        delta_max = delta_max,
        c_min = c_min,
        c_mid = c_mid,
        c_max = c_max,
      })
    end

    if AD_path and AD_path.master_2opt_uncross and #c_pairs > 1 then
      local blocked_segs = nil
      if is_ground_or_amphibious then
        local forward_len = math.max(20.0, c_max or 20.0)
        local f_dx = math.cos(heading) * forward_len
        local f_dy = math.sin(heading) * forward_len
        blocked_segs = {{
          p1 = { x = p_pos.x, y = p_pos.y },
          p2 = { x = p_pos.x + f_dx, y = p_pos.y + f_dy }
        }}
      end

      c_pairs = AD_path.master_2opt_uncross(c_pairs, {
        get_pos = function(it) return it.entity and it.entity.valid and it.entity.position end,
        get_goal = function(it) return it.slot end,
        set_goal = function(it, g) it.slot = g end,
        max_dist_sq = 2500,
        max_iter = 15,
        blocked_segments = blocked_segs
      })
    end

    for _, it in ipairs(c_pairs) do
      table.insert(pair_items, it)
    end
  end

  p_data = p_data or (mod.player_data and player and mod.player_data[player.index])
  if not p_data then
    local leader_id = (leader_veh and leader_veh.valid and leader_veh.unit_number) or state.follow_vehicle_id
    local leader_state = leader_id and mod.vehicles and mod.vehicles[leader_id]
    if leader_state then
      leader_state._escort_pdata = leader_state._escort_pdata or {}
      p_data = leader_state._escort_pdata
    else
      p_data = {}
    end
  end

  if p_data then
    
    local player_speed = 0.0
    if leader_veh and leader_veh.valid then
      player_speed = math.abs(leader_veh.speed or 0.0)
    elseif player and player.vehicle and player.vehicle.valid then
      player_speed = math.abs(player.vehicle.speed or 0.0)
    elseif char and char.valid then
      local last_pos = p_data._last_char_pos
      local last_tick = p_data._last_char_tick or game.tick
      local dt = game.tick - last_tick
      if dt >= 3 and last_pos then
        local dx = char.position.x - last_pos.x
        local dy = char.position.y - last_pos.y
        local dist_moved = math.sqrt(dx * dx + dy * dy)
        local cur_spd = dist_moved / dt
        p_data._filtered_speed = (p_data._filtered_speed and (p_data._filtered_speed * 0.7 + cur_spd * 0.3)) or cur_spd
        p_data._last_char_pos = { x = char.position.x, y = char.position.y }
        p_data._last_char_tick = game.tick
      elseif not last_pos then
        p_data._last_char_pos = { x = char.position.x, y = char.position.y }
        p_data._last_char_tick = game.tick
        p_data._filtered_speed = 0.0
      end
      player_speed = p_data._filtered_speed or 0.0
    end

    
    if not p_data.escort_anchor_pos then
      p_data.escort_anchor_pos = { x = p_pos.x, y = p_pos.y }
    end
    local anchor_dist = math.sqrt((p_pos.x - p_data.escort_anchor_pos.x)^2 + (p_pos.y - p_data.escort_anchor_pos.y)^2)
    local FAR_MARCH_THRESHOLD = math.max(25.0, (base_max or 16.0) + 5.0)

    local any_near_breached_deadband = false
    local all_near_settled = true

    for _, it in ipairs(pair_items) do
      local v_ent = it.entity
      if v_ent and v_ent.valid then
        local d_p = math.sqrt((p_pos.x - v_ent.position.x)^2 + (p_pos.y - v_ent.position.y)^2)
        local far_thresh = math.max(25.0, (it.c_max or 16.0) + 5.0)
        if d_p <= far_thresh then
          local s_slot = it.slot
          local slot_R = (s_slot and s_slot.radius) or it.c_mid

          
          local v_rad = (AD_vehicle and AD_vehicle.master_get_vehicle_metrics and AD_vehicle.master_get_vehicle_metrics(v_ent, it.state, "radius")) or 1.5

          local eff_D_min = it.c_min
          local eff_D_max = slot_R + it.delta_max
          if d_p < eff_D_min or d_p > eff_D_max then
            any_near_breached_deadband = true
          end
          if s_slot then
            local d_slot = math.sqrt((s_slot.x - v_ent.position.x)^2 + (s_slot.y - v_ent.position.y)^2)
            local in_db = (d_p >= eff_D_min and d_p <= eff_D_max)
            local is_settled
            if p_data.escort_force_reposition then
              is_settled = (d_slot <= 2.0)
            else
              is_settled = ((d_slot <= 3.5 and in_db) or (d_slot <= 2.0))
            end
            if not is_settled then
              all_near_settled = false
            end
          end
        end
      end
    end

    local is_leader_riding = false
    local leader_rotating = false
    local leader_turn_side = nil

    if leader_veh and leader_veh.valid then
      local r_state = (leader_veh.type == "car") and leader_veh.riding_state or nil
      if r_state then
        if r_state.direction == defines.riding.direction.right then
          leader_turn_side = "right"
        elseif r_state.direction == defines.riding.direction.left then
          leader_turn_side = "left"
        end
        if r_state.acceleration == defines.riding.acceleration.accelerating or r_state.acceleration == defines.riding.acceleration.reversing then
          is_leader_riding = true
        end
      end

      local last_l_orient = p_data._last_turn_leader_orient or leader_orientation
      local o_diff = leader_orientation - last_l_orient
      while o_diff > 0.5 do o_diff = o_diff - 1.0 end
      while o_diff < -0.5 do o_diff = o_diff + 1.0 end
      p_data._last_turn_leader_orient = leader_orientation

      if math.abs(o_diff) > 0.002 then
        leader_rotating = true
        if not leader_turn_side then
          leader_turn_side = (o_diff > 0) and "right" or "left"
        end
      end
    end

    local leader_id = (leader_veh and leader_veh.valid and leader_veh.unit_number) or state.follow_vehicle_id
    local leader_state = leader_id and mod.vehicles and mod.vehicles[leader_id]
    local is_mod_moving = leader_state and (
      (leader_state.path and #leader_state.path > 0)
      or (leader_state.goal ~= nil)
      or (leader_state.path_request ~= nil)
      or (leader_state.is_awaiting_engine_path == true)
      or (leader_state.is_awaiting_extension_path == true)
      or (leader_state.is_awaiting_queue == true)
      or (leader_state.status == "waiting_path")
      or (leader_state.is_patrol == true)
      or (leader_state.follow ~= nil)
      or (leader_state.follow_vehicle_id ~= nil)
      or (leader_state.drive_mode == "convoy" or leader_state.convoy_id ~= nil)
      or (leader_state.is_moving == true)
    )

    local is_player_moving = (player_speed > 0.005 or is_leader_riding or anchor_dist > 1.5 or leader_rotating or is_mod_moving)
    local group_moving = p_data.escort_group_moving or false

    if not group_moving then
      local any_slot_drifted = false
      for _, it in ipairs(pair_items) do
        if it.slot then
          local d_slot_sq = (it.slot.x - it.entity.position.x)^2 + (it.slot.y - it.entity.position.y)^2
          if d_slot_sq > (2.5 * 2.5) then
            any_slot_drifted = true
            break
          end
        end
      end

      if is_player_moving or any_near_breached_deadband or any_slot_drifted then
        group_moving = true
        p_data.escort_anchor_pos = { x = p_pos.x, y = p_pos.y }
      else
        p_data.escort_anchor_pos = { x = p_pos.x, y = p_pos.y }
      end
    else
      
      if not is_player_moving and all_near_settled then
        group_moving = false
        p_data.escort_force_reposition = nil
        p_data.escort_anchor_pos = { x = p_pos.x, y = p_pos.y }
      elseif is_player_moving then
        p_data.escort_anchor_pos = { x = p_pos.x, y = p_pos.y }
      end
    end
    p_data.escort_group_moving = group_moving

    local cache_owner = (leader_veh and mod.vehicles and mod.vehicles[leader_veh.unit_number]) or p_data
    if cache_owner then
      cache_owner._escort_cache = {
        tick = game.tick,
        slots = {}
      }
    end

    for idx, it in ipairs(pair_items) do
      local s_slot = it.slot
      local slot_R = (s_slot and s_slot.radius) or it.c_mid

      local v_ent = it.entity
      local v_rad = (v_ent and v_ent.valid and AD_vehicle and AD_vehicle.master_get_vehicle_metrics and AD_vehicle.master_get_vehicle_metrics(v_ent, it.state, "radius")) or 1.5

      local eff_D_min = it.c_min
      local eff_D_mid = slot_R
      local eff_D_max = slot_R + it.delta_max
      local far_thresh = math.max(25.0, (it.c_max or 16.0) + 5.0)

      if cache_owner and cache_owner._escort_cache then
        cache_owner._escort_cache.slots[it.id] = {
        position = s_slot,
        wing = s_slot and s_slot.wing,
        leader_turn_side = leader_turn_side,
        front_angle = front_angle,
        D_min = eff_D_min,
        D_mid = eff_D_mid,
        D_max = eff_D_max,
        max_rows = max_rows,
        escort_count = N,
        slot_index = idx,
        layout_mode = layout_mode,
        spacing = spacing,
        player_dist_to_center = player_dist_to_center,
        player_speed = player_speed,
        is_leader_riding = is_leader_riding,
        group_moving = group_moving,
        FAR_MARCH_THRESHOLD = far_thresh,
        }
      end
    end

    if cache_owner and cache_owner._escort_cache and cache_owner._escort_cache.slots[cur_vid] then
      return cache_owner._escort_cache.slots[cur_vid]
    end
  end

  local my_assigned_slot = pair_items[1] and pair_items[1].slot
  local my_slot_idx = 1
  local my_item = pair_items[1]
  for idx, it in ipairs(pair_items) do
    if it.id == cur_vid then
      my_assigned_slot = it.slot
      my_slot_idx = idx
      my_item = it
      break
    end
  end

  local slot_R = (my_assigned_slot and my_assigned_slot.radius) or (my_item and my_item.c_mid) or 10.0
  local my_v_rad = (vehicle and vehicle.valid and AD_vehicle and AD_vehicle.master_get_vehicle_metrics and AD_vehicle.master_get_vehicle_metrics(vehicle, state, "radius")) or 1.5
  local eff_D_min = ((my_item and my_item.c_min) or 1.0) + my_v_rad
  local eff_D_mid = slot_R
  local eff_D_max = slot_R + ((my_item and my_item.delta_max) or 6.0)

  return {
    position = my_assigned_slot,
    front_angle = front_angle,
    D_min = eff_D_min,
    D_mid = eff_D_mid,
    D_max = eff_D_max,
    max_rows = max_rows,
    escort_count = N,
    slot_index = my_slot_idx,
    layout_mode = layout_mode,
    spacing = spacing,
    player_dist_to_center = player_dist_to_center,
    group_moving = true,
    player_speed = 0.0,
    FAR_MARCH_THRESHOLD = math.max(25.0, (((my_item and my_item.c_max) or 16.0)) + 5.0),
  }
end




follow_sensor.check_follow = function(state)
  AD.entered_function({state})

  if not state then
    AD.entered_function(AD.EMPTY_TAB, "leave", "no state")
    return
  end

  local vehicle = state.entity
  if not (vehicle and vehicle.valid) then
    AD.entered_function(AD.EMPTY_TAB, "leave", "no valid vehicle")
    return
  end

  local function hold_escort_position()
    state.escort_active_move = nil
    state.target_speed = nil
    state.saved_main_goal = nil
    state.escort_path_initial_len = nil
    state.is_shadow_following = nil
    state.small_turn_ticks = nil
    state.short_acceleration_ticks = nil
    if state.path then
      state.path = nil
      if AD_path and AD_path.remove_path_rendering then
        AD_path.remove_path_rendering(state)
      end
    end
    if vehicle.type == "car" then
      AD_vehicle.brake(state)
    elseif vehicle.type == "spider-vehicle" then
      if vehicle.autopilot_destination then
        vehicle.autopilot_destination = nil
      end
    end
    state.stuck_ticks = 0
    state.severe_stuck = nil
    state.pos_10s_check = nil
    state.last_pos_check = nil
    if AD_driving and AD_driving.clear_stuck_gauge then
      AD_driving.clear_stuck_gauge(state)
    end
  end

  local is_veh_escort = (state.follow_vehicle_id ~= nil)
  local leader_veh = nil
  local leader_state = nil
  local player = nil
  local char = nil
  local p_pos = nil

  if is_veh_escort then
    leader_state = mod.vehicles and mod.vehicles[state.follow_vehicle_id]
    leader_veh = leader_state and leader_state.entity
    if not (leader_veh and leader_veh.valid) then
      state.follow_vehicle_id = nil
      state.follow_type = nil
      if state.drive_mode == "follow_vehicle" then
        state.drive_mode = nil
      end
      hold_escort_position()
      AD.entered_function(AD.EMPTY_TAB, "leave", "no valid leader vehicle")
      return
    end

    if vehicle.surface ~= leader_veh.surface then
      state.follow_vehicle_id = nil
      state.follow_type = nil
      if state.drive_mode == "follow_vehicle" then
        state.drive_mode = nil
      end
      hold_escort_position()
      AD.entered_function(AD.EMPTY_TAB, "leave", "different surface from leader vehicle")
      return
    end

    
    
    local get_player_fn = (AD_vehicle and AD_vehicle.get_vehicle_active_player)
    player = get_player_fn and get_player_fn(leader_veh)
    local has_player = (player and player.valid)

    local is_mod_controlled = leader_state and (
      (leader_state.path and #leader_state.path > 0)
      or (leader_state.goal ~= nil)
      or (leader_state.path_request ~= nil)
      or (leader_state.is_awaiting_engine_path == true)
      or (leader_state.is_awaiting_extension_path == true)
      or (leader_state.is_awaiting_queue == true)
      or (leader_state.status == "waiting_path")
      or (leader_state.is_patrol == true)
      or (leader_state.follow ~= nil)
      or (leader_state.follow_vehicle_id ~= nil)
      or (leader_state.drive_mode == "convoy" or leader_state.convoy_id ~= nil)
      or (leader_state.is_moving == true)
      or (math.abs(leader_veh.speed or 0) > 0.001)
      or (leader_veh.type == "spider-vehicle" and (leader_veh.autopilot_destination ~= nil or (leader_veh.autopilot_destinations and #leader_veh.autopilot_destinations > 0)))
    )

    local is_leader_active = has_player or is_mod_controlled or (state.escort_active_move and not state.arrived)

    if not is_leader_active then
      hold_escort_position()
      AD.entered_function(AD.EMPTY_TAB, "leave", "commander vehicle idle: no player driver and not driving")
      return true
    end

    if not has_player then
      local owner_idx = (leader_state and leader_state.owner) or state.owner
      if owner_idx then
        player = AD.ascertain_player(owner_idx)
      end
    end

    char = player and player.character
    p_pos = leader_veh.position
    state.drive_mode = "follow_vehicle"
  else
    player = AD.ascertain_player(state.follow)
    if not (player and player.valid) then
      state.follow = nil
      AD.entered_function(AD.EMPTY_TAB, "leave", "no valid player")
      return
    end

    char = player and player.character
    if not (char and char.valid) then
      AD.entered_function(AD.EMPTY_TAB, "leave", "player has no character")
      return
    end

    if vehicle.surface ~= char.surface then
      AD.writeDebug("Vehicle %s and player character %s are on different surfaces: removing follow mode!",
                    {AD.argprint(vehicle), AD.argprint(player)})
      state.follow = nil
      hold_escort_position()
      if AD_gui and AD_gui.update_guis then
        AD_gui.update_guis(state)
      end
      AD.entered_function(AD.EMPTY_TAB, "leave", "different surface - cancelled follow")
      return
    end

    leader_veh = (char.vehicle and char.vehicle.valid and char.vehicle) or (player.vehicle and player.vehicle.valid and player.vehicle)
    p_pos = (leader_veh and leader_veh.valid and leader_veh.position) or char.position
    state.drive_mode = "follow_player"
  end

  
  if state.path_request then
    AD.entered_function(AD.EMPTY_TAB, "leave", "requesting path")
    return
  end

  local p_data = player and mod.player_data and mod.player_data[player.index]
  local slot_data = calculate_escort_slot(player, vehicle, state, leader_veh)
  if not slot_data then
    AD.entered_function(AD.EMPTY_TAB, "leave", "could not calculate slot")
    return
  end
  local v_pos = vehicle.position
  local slot_pos = slot_data.position
  local D_min = slot_data.D_min
  local D_max = slot_data.D_max
  local layout_mode = slot_data.layout_mode
  local spacing = slot_data.spacing or 7.5
  local player_dist_to_center = slot_data.player_dist_to_center

  local dist_to_player = math.sqrt((p_pos.x - v_pos.x)^2 + (p_pos.y - v_pos.y)^2)
  local dist_to_slot = math.sqrt((slot_pos.x - v_pos.x)^2 + (slot_pos.y - v_pos.y)^2)

  local FAR_MARCH_THRESHOLD = slot_data.FAR_MARCH_THRESHOLD or math.max(25.0, (D_max or 16.0) + 5.0)
  local is_far_march = dist_to_player > FAR_MARCH_THRESHOLD
  local in_deadband = (dist_to_player >= D_min and dist_to_player <= D_max)

  
  local SHADOW_THRESHOLD = 20.0
  if leader_veh and follow_shadow.can_use_shadow_mode(vehicle, leader_veh) then
    if dist_to_slot <= SHADOW_THRESHOLD then
      
      if state.path then
        state.path = nil
        if AD_path and AD_path.remove_path_rendering then
          AD_path.remove_path_rendering(state)
        end
      end
      state.path_request = nil
      state.is_shadow_following = true
      follow_shadow.drive(state, vehicle, leader_veh, slot_pos, slot_data)
      AD.entered_function(AD.EMPTY_TAB, "leave", "shadow follower mode active")
      return true
    else
      
      state.is_shadow_following = nil
    end
  else
    state.is_shadow_following = nil
  end

  
  if is_far_march then
    
    if not state.escort_active_move then
      if in_deadband then
        hold_escort_position()
        AD.entered_function(AD.EMPTY_TAB, "leave", "resting inside deadband (far march)")
        return true
      else
        state.escort_active_move = true
      end
    else
      if (dist_to_slot <= 3.5 and in_deadband) or (dist_to_slot <= 2.0) then
        hold_escort_position()
        AD.entered_function(AD.EMPTY_TAB, "leave", "reached slot, entering deadband rest (far march)")
        return true
      end
    end
  else
    
    local is_at_slot
    if p_data and p_data.escort_force_reposition then
      is_at_slot = (dist_to_slot <= 2.0)
    else
      is_at_slot = ((dist_to_slot <= 3.5 and in_deadband) or (dist_to_slot <= 2.0))
    end

    if not slot_data.group_moving then
      hold_escort_position()
      AD.entered_function(AD.EMPTY_TAB, "leave", "near formation: group resting")
      return true
    elseif is_at_slot and not (slot_data.player_speed and slot_data.player_speed > 0.005) and not (slot_data.is_leader_riding) then
      
      hold_escort_position()
      AD.entered_function(AD.EMPTY_TAB, "leave", "near formation: reached slot, waiting for group")
      return true
    else
      state.escort_active_move = true
    end
  end

  
  local player_speed = slot_data.player_speed or 0.0

  local mtype = (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground"
  local is_ground_or_amphibious = (mtype == "ground" or mtype == "amphibious")

  local l_turn_side = slot_data and slot_data.leader_turn_side
  local is_inner_wing = false
  local is_outer_wing = false
  local close_dist = math.min(10.0, (slot_data and slot_data.D_mid or 10.0))
  if l_turn_side and is_ground_or_amphibious and not is_far_march and dist_to_player <= close_dist then
    local v_dx = v_pos.x - p_pos.x
    local v_dy = v_pos.y - p_pos.y
    local l_orient = (leader_veh and leader_veh.valid and leader_veh.orientation)
      or (char and char.valid and char.orientation)
      or 0
    local front_angle = (slot_data and slot_data.front_angle) or ((l_orient * 2 * math.pi) - (math.pi / 2))
    local l_ux = math.cos(front_angle)
    local l_uy = math.sin(front_angle)
    local cross = l_ux * v_dy - l_uy * v_dx
    local is_on_right = (cross > 0.5) or (slot_data and slot_data.wing == "right")
    local is_on_left = (cross < -0.5) or (slot_data and slot_data.wing == "left")
    is_inner_wing = (l_turn_side == "right" and is_on_right) or (l_turn_side == "left" and is_on_left)
    is_outer_wing = (l_turn_side == "right" and is_on_left) or (l_turn_side == "left" and is_on_right)
  end

  local max_v_spd = (AD_vehicle and AD_vehicle.get_max_speed and AD_vehicle.get_max_speed(vehicle)) or 0.5
  local master_speed_fn = (AD_driving and AD_driving.master_calculate_cruise_speed)
  if master_speed_fn then
    local D_mid = slot_data.D_mid or ((D_min + D_max) * 0.5)
    local target_spd
    if is_inner_wing or is_outer_wing then
      if player_speed > 0.02 then
        target_spd = math.max(0.08, player_speed * 0.5)
      else
        target_spd = master_speed_fn(dist_to_player, player_speed, max_v_spd, D_min, D_mid, D_max)
      end
      local cur_spd = math.abs(vehicle.speed or 0)
      if cur_spd > target_spd + 0.01 and AD_vehicle and AD_vehicle.brake then
        AD_vehicle.brake(state)
      end
    elseif dist_to_player < D_min then
      target_spd = math.min(max_v_spd * 0.6, 0.20)
    else
      target_spd = master_speed_fn(dist_to_player, player_speed, max_v_spd, D_min, D_mid, D_max)
    end

    state.target_speed = target_spd
  end

  
  if state.path and #state.path > 0 then
    if not state.escort_path_initial_len or state.escort_path_initial_len < #state.path then
      state.escort_path_initial_len = #state.path
    end
  else
    state.escort_path_initial_len = nil
  end

  local goal_drift = state.goal and math.sqrt((slot_pos.x - state.goal.x)^2 + (slot_pos.y - state.goal.y)^2) or 999

  
  if state.path and #state.path > 0 then
    if is_far_march then
      
      local initial_len = state.escort_path_initial_len or #state.path
      local cur_len = #state.path
      local traversed_ratio = 1.0 - (cur_len / math.max(1, initial_len))

      
      
      if traversed_ratio < 0.40 and goal_drift <= 30.0 then
        AD.entered_function(AD.EMPTY_TAB, "leave", "far march: driving on active route without repath")
        return true
      end

      
      if goal_drift <= 12.0 then
        AD.entered_function(AD.EMPTY_TAB, "leave", "far march: path goal within drift tolerance")
        return true
      end
    else
      
      local allowed_drift = 2.5
      if goal_drift <= allowed_drift then
        AD.entered_function(AD.EMPTY_TAB, "leave", "actively driving to slot without repath")
        return true
      end
    end
  end

  
  local repath_drift_thresh = is_far_march and 12.0 or 2.0
  if not state.path or goal_drift > repath_drift_thresh then
    if AD_path and AD_path.remove_path_rendering then
      AD_path.remove_path_rendering(state)
    end
    state.saved_main_goal = nil
    state.goal = { x = slot_pos.x, y = slot_pos.y }
    state.radius = 2.5
    state.clearance = nil
    state.escort_path_initial_len = nil

    local bbox = AD_path and AD_path.master_get_expanded_bounding_box and AD_path.master_get_expanded_bounding_box(vehicle, state)
    AD_path.request_path(state, bbox)

    
    local cache_owner = (leader_veh and mod.vehicles and mod.vehicles[leader_veh.unit_number]) or (player and mod.player_data and mod.player_data[player.index])
    if not is_far_march and cache_owner and cache_owner._escort_cache and cache_owner._escort_cache.slots then
      local cur_vid = state.id or (vehicle and vehicle.valid and vehicle.unit_number)
      for vid, sdata in pairs(cache_owner._escort_cache.slots) do
        if vid ~= cur_vid and mod.vehicles and mod.vehicles[vid] then
          local other_state = mod.vehicles[vid]
          local other_veh = other_state.entity
          if other_veh and other_veh.valid and other_veh.surface == vehicle.surface and not other_state.path_request then
            local other_dist = math.sqrt((p_pos.x - other_veh.position.x)^2 + (p_pos.y - other_veh.position.y)^2)
            local o_slot_pos = sdata.position
            local o_dist_slot = math.sqrt((o_slot_pos.x - other_veh.position.x)^2 + (o_slot_pos.y - other_veh.position.y)^2)
            local o_in_db = (other_dist >= sdata.D_min and other_dist <= sdata.D_max)
            local is_other_settled = (o_dist_slot <= 3.5 and o_in_db) or (o_dist_slot <= 2.0)

            if other_dist <= FAR_MARCH_THRESHOLD and (other_state.escort_active_move or slot_data.group_moving) and not is_other_settled then
              other_state.escort_active_move = true
              local o_drift = other_state.goal and math.sqrt((o_slot_pos.x - other_state.goal.x)^2 + (o_slot_pos.y - other_state.goal.y)^2) or 999
              if not other_state.path or o_drift > 2.0 then
                if AD_path and AD_path.remove_path_rendering then
                  AD_path.remove_path_rendering(other_state)
                end
                other_state.saved_main_goal = nil
                other_state.goal = { x = o_slot_pos.x, y = o_slot_pos.y }
                other_state.radius = 2.5
                other_state.clearance = nil
                other_state.escort_path_initial_len = nil
                local o_bbox = AD_path and AD_path.master_get_expanded_bounding_box and AD_path.master_get_expanded_bounding_box(other_veh, other_state)
                AD_path.request_path(other_state, o_bbox)
              end
            end
          end
        end
      end
    end
  end

  AD.entered_function("leave")
  return true
end

follow_sensor.check_spider_following = function(state)
  return
end

AD.entered_file("leave")

return follow_sensor
