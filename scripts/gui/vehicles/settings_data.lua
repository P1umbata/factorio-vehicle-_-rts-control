


local settings_data = {}

local function deepcopy(orig)
  local orig_type = type(orig)
  local copy
  if orig_type == 'table' then
    copy = {}
    for orig_key, orig_value in next, orig, nil do
      copy[deepcopy(orig_key)] = deepcopy(orig_value)
    end
  else
    copy = orig
  end
  return copy
end


settings_data.defaults = {
  version = 1,
  formations = {
    shape = "circle",
    spacing_mult = 1.0,
    spacing_padding = 2.0,
  },
}


settings_data.get_defaults = function()
  return deepcopy(settings_data.defaults)
end


local function get_mod_setting(s_type, s_name, fallback)
  if s_type == "global" then
    if settings and settings.global and settings.global[s_name] then
      local val = settings.global[s_name].value
      if val ~= nil then return val end
    end
  elseif s_type == "player" then
    
  end
  return fallback
end


settings_data.migrate_player_settings = function(player)
  if not (player and player.valid) then return nil end
  local p = player.index

  mod.player_data = mod.player_data or {}
  mod.player_data[p] = mod.player_data[p] or {}
  local p_data = mod.player_data[p]

  if p_data.gui_settings and p_data.gui_settings.version == 1 then
    p_data.gui_settings.formations = p_data.gui_settings.formations or deepcopy(settings_data.defaults.formations)
    if p_data.gui_settings.formations.shape == nil then
      p_data.gui_settings.formations.shape = settings_data.defaults.formations.shape
    end
    return p_data.gui_settings
  end

  local s = settings_data.get_defaults()

  
  if settings and settings.global then
    if settings.global["autodrive-formation-spacing-mult"] then
      s.formations.spacing_mult = settings.global["autodrive-formation-spacing-mult"].value
    end
    if settings.global["autodrive-formation-spacing-padding"] then
      s.formations.spacing_padding = settings.global["autodrive-formation-spacing-padding"].value
    end
  end

  p_data.gui_settings = s
  return s
end


local function resolve_player(player_or_index)
  if not player_or_index then return nil end
  local t_p = type(player_or_index)
  if t_p == "number" then
    if game and game.players then
      local pl = game.players[player_or_index]
      if pl and pl.valid then return pl end
    end
    return nil
  end
  if t_p == "userdata" then
    if player_or_index.valid and player_or_index.object_name == "LuaPlayer" then
      return player_or_index
    end
    return nil
  end
  if t_p == "table" then
    if player_or_index.valid and player_or_index.object_name == "LuaPlayer" then
      return player_or_index
    end
    
    local p_val = player_or_index.owner or player_or_index.player_index or player_or_index.player or player_or_index.p
    if p_val and p_val ~= player_or_index then
      return resolve_player(p_val)
    end
  end
  return nil
end


local function resolve_vehicle_info(vehicle_or_model)
  if not vehicle_or_model then return nil, nil end
  if type(vehicle_or_model) == "string" then
    local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle_or_model)
    return vehicle_or_model, mtype
  end
  local t_v = type(vehicle_or_model)
  if t_v == "userdata" then
    if vehicle_or_model.valid then
      local v_name = vehicle_or_model.name
      local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle_or_model)
      return v_name, mtype
    end
    return nil, nil
  end
  if t_v == "table" then
    local ent = vehicle_or_model.entity or vehicle_or_model.vehicle
    if ent and ent.valid then
      local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(ent)
      return ent.name, mtype
    end
    if vehicle_or_model.name then
      local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle_or_model.name)
      return vehicle_or_model.name, mtype
    end
  end
  return nil, nil
end


settings_data.get_player_settings = function(player_or_index)
  local player = resolve_player(player_or_index)
  if not (player and player.valid) then
    return settings_data.defaults
  end
  local p = player.index
  local p_data = mod.player_data and mod.player_data[p]
  if p_data and p_data.gui_settings and p_data.gui_settings.version == 1 then
    return p_data.gui_settings
  end
  return settings_data.migrate_player_settings(player)
end


settings_data.get_effective_formation_settings = function(player_or_index, model_or_vehicle, type_name)
  local player = resolve_player(player_or_index)
  local model_name = model_or_vehicle
  local t_m = type(model_or_vehicle)
  if t_m == "table" or t_m == "userdata" then
    local v_name, v_type = resolve_vehicle_info(model_or_vehicle)
    model_name = v_name or model_name
    type_name = type_name or v_type
  end

  local base = (player and settings_data.get_player_settings(player).formations) or settings_data.defaults.formations
  if not (player and player.valid) then return base end

  local p = player.index
  local p_data = mod.player_data and mod.player_data[p]
  if not p_data then return base end

  local shape = base.shape or "circle"
  local mult = base.spacing_mult
  local pad = base.spacing_padding
  local custom_tiles = nil
  local buf = (mod and mod.settings and mod.settings.obstacle_clearance_buffer)
           or (settings and settings.global and settings.global["autodrive-obstacle-clearance-buffer"] and settings.global["autodrive-obstacle-clearance-buffer"].value)
           or 2.0

  if type_name and p_data.formation_settings_types and p_data.formation_settings_types[type_name] then
    local t_set = p_data.formation_settings_types[type_name]
    if t_set.shape ~= nil then shape = t_set.shape end
    if t_set.spacing_mult ~= nil then mult = t_set.spacing_mult end
    if t_set.spacing_padding ~= nil then pad = t_set.spacing_padding end
  end

  if model_name and p_data.formation_settings_models and p_data.formation_settings_models[model_name] then
    local m_set = p_data.formation_settings_models[model_name]
    if m_set.shape ~= nil then shape = m_set.shape end
    if m_set.spacing_mult ~= nil then mult = m_set.spacing_mult end
    if m_set.spacing_padding ~= nil then pad = m_set.spacing_padding end
    if m_set.spacing_tiles ~= nil then custom_tiles = m_set.spacing_tiles end
  end

  return {
    shape = shape,
    spacing_mult = mult,
    spacing_padding = pad,
    spacing_tiles = custom_tiles,
    clearance_buffer = buf,
  }
end


settings_data.get_vehicle_size = function(model_or_vehicle, player_or_index)
  local v_size = 3.0
  if AD_vehicle and AD_vehicle.master_get_vehicle_metrics then
    local m = AD_vehicle.master_get_vehicle_metrics(model_or_vehicle, nil, { player = resolve_player(player_or_index) })
    if m and m.size then return m.size end
  end
  local proto
  if type(model_or_vehicle) == "string" then
    proto = prototypes and prototypes.entity and prototypes.entity[model_or_vehicle]
  elseif model_or_vehicle and type(model_or_vehicle) == "userdata" and model_or_vehicle.valid then
    proto = model_or_vehicle.prototype
  end
  if proto and proto.valid and proto.collision_box then
    local cb = proto.collision_box
    local w = math.abs(cb.right_bottom.x - cb.left_top.x)
    local h = math.abs(cb.right_bottom.y - cb.left_top.y)
    v_size = math.max(w, h)
  end
  return v_size
end


settings_data.compute_spacing = function(v_size, eff)
  v_size = v_size or 3.0
  if eff and eff.spacing_tiles ~= nil then
    return math.max(v_size + 0.4, eff.spacing_tiles)
  end
  local mult = (eff and eff.spacing_mult) or 1.0
  local pad = (eff and eff.spacing_padding) or 2.0
  return math.max(v_size + 0.4, v_size * (1.0 + mult) + pad)
end


settings_data.get = function(category, key, player_or_index, vehicle_or_model, fallback)
  if key == "clearance_buffer" then
    return (mod and mod.settings and mod.settings.obstacle_clearance_buffer)
        or (settings and settings.global and settings.global["autodrive-obstacle-clearance-buffer"] and settings.global["autodrive-obstacle-clearance-buffer"].value)
        or fallback
        or 2.0
  end
  local player = resolve_player(player_or_index)
  local t_vm = type(vehicle_or_model)
  if not player and (t_vm == "table" or t_vm == "userdata") then
    local ent = (vehicle_or_model.object_name and vehicle_or_model) or vehicle_or_model.entity or vehicle_or_model.vehicle
    local u_num = ent and ent.valid and ent.unit_number
    local v_state = (u_num and mod and mod.vehicles and mod.vehicles[u_num]) or (not ent and vehicle_or_model)
    if v_state and v_state.owner then
      player = resolve_player(v_state.owner)
    end
  end

  
  if category == "formations" and vehicle_or_model then
    local v_name, v_type = resolve_vehicle_info(vehicle_or_model)
    local eff = settings_data.get_effective_formation_settings(player, v_name, v_type)
    if eff and eff[key] ~= nil then
      return eff[key]
    end
  end

  
  if player then
    local ps = settings_data.get_player_settings(player)
    if ps and ps[category] and ps[category][key] ~= nil then
      return ps[category][key]
    end
  end

  
  if mod and mod.settings then
    local ms = mod.settings
    if category == "visuals" then
      if key == "path_show" and ms.path_show ~= nil then return ms.path_show end
      if key == "follow_path_require_remote" and ms.follow_path_require_remote ~= nil then return ms.follow_path_require_remote end
      if key == "patrol_path_show" and ms.patrol_path_show ~= nil then return ms.patrol_path_show end
      if key == "patrol_path_transparency_without_remote" and ms.patrol_path_transparency_without_remote ~= nil then return ms.patrol_path_transparency_without_remote end
      if key == "path_line_thickness" and ms.path_line_width ~= nil then return ms.path_line_width end
      if key == "show_status_ring" and ms.visual_show_status_ring ~= nil then return ms.visual_show_status_ring end
      if key == "show_stuck_arcs" and ms.visual_show_stuck_arcs ~= nil then return ms.visual_show_stuck_arcs end
      if key == "vehicle_recolor" and ms.vehicle_recolor ~= nil then return ms.vehicle_recolor end
      if key == "show_scanner_safe" and ms.visual_show_scanner_safe ~= nil then return ms.visual_show_scanner_safe end
      if key == "show_scanner_blocked" and ms.visual_show_scanner_blocked ~= nil then return ms.visual_show_scanner_blocked end
      if key == "show_scanner_target" and ms.visual_show_scanner_target ~= nil then return ms.visual_show_scanner_target end
    elseif category == "formations" then
      if key == "shape" and ms.formation_shape ~= nil then return ms.formation_shape end
      if key == "spacing_mult" and ms.formation_spacing_mult ~= nil then return ms.formation_spacing_mult end
      if key == "spacing_padding" and ms.formation_spacing_padding ~= nil then return ms.formation_spacing_padding end
      if key == "clearance_buffer" and ms.obstacle_clearance_buffer ~= nil then return ms.obstacle_clearance_buffer end
    elseif category == "convoy" then
      if key == "distance" and ms.convoy_distance ~= nil then return ms.convoy_distance end
      if key == "min_vehicles" and ms.convoy_min_vehicles ~= nil then return ms.convoy_min_vehicles end
      if key == "enable_spidertrons" and ms.convoy_enable_spidertrons ~= nil then return ms.convoy_enable_spidertrons end
      if key == "enable_aircraft" and ms.convoy_enable_aircraft ~= nil then return ms.convoy_enable_aircraft end
      if key == "max_speed" and ms.convoy_max_speed ~= nil then return ms.convoy_max_speed end
      if key == "vehicle_max_speed" and ms.vehicle_max_speed ~= nil then return ms.vehicle_max_speed end
    elseif category == "per_user" then
      if key == "render_names" and ms.render_names ~= nil then return ms.render_names end
      if key == "follow_proximity" and ms.follow_proximity ~= nil then return ms.follow_proximity end
    end
    if ms[key] ~= nil then
      return ms[key]
    end
  end

  
  local def = settings_data.defaults
  if def and def[category] and def[category][key] ~= nil then
    return def[category][key]
  end

  return fallback
end


settings_data.get_visual = function(key, player_or_index, fallback)
  return settings_data.get("visuals", key, player_or_index, nil, fallback)
end

settings_data.get_convoy = function(key, player_or_index, fallback)
  return settings_data.get("convoy", key, player_or_index, nil, fallback)
end

settings_data.get_formation = function(key, player_or_index, vehicle_or_model, fallback)
  return settings_data.get("formations", key, player_or_index, vehicle_or_model, fallback)
end

settings_data.get_user = function(key, player_or_index, fallback)
  return settings_data.get("per_user", key, player_or_index, nil, fallback)
end


settings_data.set_setting_value = function(player, section, key, value)
  local s = settings_data.get_player_settings(player)
  if s and s[section] then
    s[section][key] = value

    
    mod.settings = mod.settings or {}
    if section == "formations" then
      if key == "shape" then mod.settings.formation_shape = value end
      if key == "spacing_mult" then mod.settings.formation_spacing_mult = value end
      if key == "spacing_padding" then mod.settings.formation_spacing_padding = value end
      if key == "clearance_buffer" then mod.settings.obstacle_clearance_buffer = value end
    end
  end
end


settings_data.reset_to_defaults = function(player)
  if not (player and player.valid) then return end
  local p = player.index
  mod.player_data = mod.player_data or {}
  mod.player_data[p] = mod.player_data[p] or {}
  mod.player_data[p].gui_settings = settings_data.get_defaults()
end

AD.settings_data = settings_data

return settings_data
