log("Entered file " .. debug.getinfo(1).source)
require("util")

local common = {}


common.name = "vehicle-_-rts-control"
common.mod_name = "vehicle-_-rts-control"
common.modName = "vehicle-_-rts-control"
common.modRoot = "__vehicle-_-rts-control__"
common.shortname = "AD"
common.EMPTY_TAB = {}
common.MAX_ESCORT_VEHICLES = 20
common.formation_preview_surface_name = "autodrive_formation_preview"


common.hide_formation_preview_surface = function(surf, target_force)
  if not (game and game.surfaces) then return end
  surf = surf or game.surfaces[common.formation_preview_surface_name]
  if not (surf and surf.valid) then return end

  local function hide_for_force(force)
    if force and force.valid and force.set_surface_hidden then
      if not (force.get_surface_hidden and force.get_surface_hidden(surf)) then
        force.set_surface_hidden(surf, true)
      end
    end
  end

  if target_force then
    hide_for_force(target_force)
  elseif game.forces then
    for _, force in pairs(game.forces) do
      hide_for_force(force)
    end
  end
end


common.clear_formation_preview_entities = function(surf)
  if mod and mod.formation_preview_markers then
    for _, ent in pairs(mod.formation_preview_markers) do
      if ent and ent.valid then
        ent.destroy({ raise_destroy = false })
      end
    end
    mod.formation_preview_markers = {}
  elseif mod then
    mod.formation_preview_markers = {}
  end

  if game and game.surfaces then
    surf = surf or game.surfaces[common.formation_preview_surface_name]
    if surf and surf.valid then
      for _, ent in ipairs(surf.find_entities()) do
        if ent and ent.valid then
          ent.destroy({ raise_destroy = false })
        end
      end
    end
  end
end


AD = common

common.enquote = function(text)
  return (text ~= nil) and ('"' .. tostring(text) .. '"') or nil
end
common.is_valid = function(obj)
  return (obj and obj.valid) == true
end
common.normalize_position = function(position)
  if type(position) == "table" then
    local x = position.x or position[1]
    local y = position.y or position[2]
    if x and y then
      return { x = x, y = y }
    end
  end
  return position
end
common.is_same_position = function(pos_a, pos_b)
  if not (pos_a and pos_b) then return false end
  local ax = pos_a.x or pos_a[1]
  local ay = pos_a.y or pos_a[2]
  local bx = pos_b.x or pos_b[1]
  local by = pos_b.y or pos_b[2]
  return ax == bx and ay == by
end
common.get_chunk_pos = function(pos)
  if not pos then return { x = 0, y = 0 } end
  local x = pos.x or pos[1] or 0
  local y = pos.y or pos[2] or 0
  return { x = math.floor(x / 32), y = math.floor(y / 32) }
end
common.prefixed = function(look_in, find_at_start)
  if not (look_in and find_at_start) then return false end
  return look_in:sub(1, #find_at_start) == find_at_start
end
common.is_custom_table_empty = function(tab)
  if not tab then return true end
  for _ in pairs(tab) do return false end
  return true
end


common.get_setting_value = function(setting)
  return setting and setting.value
end
common.get_startup_setting = function(name)
  return name and settings and settings.startup and settings.startup[name] and settings.startup[name].value
end
common.get_global_setting = function(name)
  return name and settings and settings.global and settings.global[name] and settings.global[name].value
end

common.get_gui_setting = function(player, section, key)
  if player and player.valid and mod and mod.player_data and mod.player_data[player.index] then
    local gs = mod.player_data[player.index].gui_settings
    if gs and gs[section] and gs[section][key] ~= nil then
      return gs[section][key]
    end
  end
  return nil
end


common.remote_call = function(interface, func, ...)
  if remote and remote.interfaces and remote.interfaces[interface] and remote.interfaces[interface][func] then
    return { remote.call(interface, func, ...) }
  end
  return common.EMPTY_TAB
end


common.ascertain_player = function(player)
  if not player then return nil end
  local p = type(player)
  if p == "userdata" then
    return (player.object_name == "LuaPlayer") and player or nil
  elseif p == "number" or p == "string" then
    return game and game.get_player(player)
  end
  return nil
end

common.ascertain_force = function(force)
  if not force then return nil end
  local f = type(force)
  if f == "userdata" then
    return (force.object_name == "LuaForce") and force or nil
  elseif f == "number" or f == "string" then
    return game and game.forces and game.forces[force]
  end
  return nil
end

common.ascertain_surface = function(surface)
  if not surface then return nil end
  local s = type(surface)
  if s == "userdata" then
    return (surface.object_name == "LuaSurface") and surface or nil
  elseif s == "number" or s == "string" then
    return game and game.get_surface(surface)
  end
  return nil
end

common.ascertain_technology = function(tech)
  if not tech then return nil end
  local t = type(tech)
  if t == "userdata" then
    return (tech.object_name == "LuaTechnology") and tech or nil
  elseif t == "string" then
    return (prototypes and prototypes.technology and prototypes.technology[tech]) or nil
  end
  return nil
end

common.ascertain_rendering = function(id_or_object)
  if not id_or_object then return nil end
  local t = type(id_or_object)
  if t == "userdata" then
    return (id_or_object.object_name == "LuaRenderObject") and id_or_object or nil
  elseif t == "number" then
    return rendering and rendering.get_object_by_id and rendering.get_object_by_id(id_or_object)
  end
  return nil
end


common.colors = {
  default     = {r = 1.000, g = 0.630, b = 0.259},
  red         = {r = 1.000, g = 0.166, b = 0.141},
  green       = {r = 0.173, g = 0.824, b = 0.250},
  blue        = {r = 0.343, g = 0.683, b = 1.000},
  orange      = {r = 1.000, g = 0.630, b = 0.259},
  yellow      = {r = 1.000, g = 0.828, b = 0.231},
  pink        = {r = 1.000, g = 0.520, b = 0.633},
  purple      = {r = 0.821, g = 0.440, b = 0.998},
  white       = {r = 0.900, g = 0.900, b = 0.900},
  black       = {r = 0.500, g = 0.500, b = 0.500},
  gray        = {r = 0.700, g = 0.700, b = 0.700},
  brown       = {r = 0.757, g = 0.522, b = 0.371},
  cyan        = {r = 0.335, g = 0.918, b = 0.866},
  acid        = {r = 0.708, g = 0.996, b = 0.134},
  no_color    = {r = 0, g = 0, b = 0, a = 0.5},
  selected    = {r = 0.05, g = 0.05, b = 0.05, a = 1.0}
}

common.ascertain_color = function(color)
  if not color then return nil end
  local c = type(color)
  if c == "string" then
    local res = common.colors[color] or (color:match("^#*[0-9a-fA-F]+$") and util.color(color))
    if res then res.a = 1 end
    return res
  elseif c == "table" then
    return {
      r = color.r or color[1] or 0,
      g = color.g or color[2] or 0,
      b = color.b or color[3] or 0,
      a = color.a or color[4] or 1
    }
  end
  return nil
end

common.compare_colors = function(c1, c2)
  c1 = common.ascertain_color(c1)
  c2 = common.ascertain_color(c2)
  if not (c1 and c2) then return false end
  local eps = 0.01
  return math.abs((c1.r or 0) - (c2.r or 0)) < eps
     and math.abs((c1.g or 0) - (c2.g or 0)) < eps
     and math.abs((c1.b or 0) - (c2.b or 0)) < eps
     and math.abs((c1.a or 1) - (c2.a or 1)) < eps
end

common.is_vehicle_recolor_enabled = function(player)
  if AD and AD.settings_data then
    return AD.settings_data.get_visual("vehicle_recolor", player, false) == true
  end
  if mod and mod.settings and mod.settings.vehicle_recolor ~= nil then
    return mod.settings.vehicle_recolor == true
  end
  return false
end


local function make_reverse_list(tbl_name, parent)
  local p = parent or defines
  local list = {}
  if p and p[tbl_name] then
    for k, v in pairs(p[tbl_name]) do
      list[v] = k
    end
  end
  return list
end

if script then
  common.mouse_button_names = make_reverse_list("mouse_button_type")
  common.event_names = make_reverse_list("events")
  common.event_names["on_load"] = "on_load"
  common.event_names["on_init"] = "on_init"
  common.event_names["on_configuration_changed"] = "on_configuration_changed"
  common.event_names["on_nth_tick"] = "on_nth_tick"

  local rs = defines and defines.riding
  common.riding_state = {
    acceleration = rs and make_reverse_list("acceleration", rs) or {},
    direction = rs and make_reverse_list("direction", rs) or {}
  }
else
  common.mouse_button_names = {}
  common.event_names = {}
  common.riding_state = { acceleration = {}, direction = {} }
end

common.remove_player = function(...)
  if AD_player and AD_player.remove_player then
    return AD_player.remove_player(...)
  end
end


common.string_functions = {
  trim_chars = function(s, chars)
    if not s then return s end
    chars = chars or "%s"
    local pattern = "^[" .. chars .. "]*(.-)[" .. chars .. "]*$"
    return string.match(s, pattern) or s
  end
}


common.math_functions = require("__vehicle-_-rts-control__/libs/math_functions")


common.check_mods = function(mod_name)
  if not mod_name then return false end
  if mods then
    return mods[mod_name] ~= nil
  elseif script and script.active_mods then
    return script.active_mods[mod_name] ~= nil
  end
  return false
end



common.mod_data_name = "autodrive-data"



common.vehicle_types = { "car", "spider-vehicle", }



common.tech_name_prefix = "autodriving"



common.tech_name_pattern = common.tech_name_prefix.."-%s-tech"


common.equipment_cat_names = {
  default   = "autodrive-sensors",
  no_ammo   = "autodrive-sensors-no-ammo",
  no_trunk  = "autodrive-sensors-no-trunk",
}



common.VW_hidden_surface_name = "vehicle-wagon-hidden"



common.dummy_passenger_name = "autodrive-passenger"
common.dummy_gate_name      = "autodrive-passenger-gate"
common.dummy_combat_name    = "autodrive-passenger-combat"
common.player_proxy_name    = "autodrive-player-proxy"
common.waypoint_marker_name  = "autodrive-waypoint-marker"
common.brake_sticker_r1_name = "autodrive-brake-sticker-r1"
common.brake_sticker_r2_name = "autodrive-brake-sticker-r2"
common.brake_sticker_r3_name = "autodrive-brake-sticker-r3"

common.is_dummy = function(object)
  if not (object and object.valid) then return false end
  if object.object_name == "LuaPlayer" then return false end
  local n = object.name
  if not (n:find("^autodrive") ~= nil or n:find("dummy") ~= nil or n:find("passenger") ~= nil) then
    return false
  end
  if object.type == "character" then
    if object.player ~= nil or object.associated_player ~= nil then
      return false
    end
  end
  return true
end



common.get_item_fuel_categories = function(item_proto)
  if not item_proto then return nil end
  local ok_cats, res_cats = pcall(function() return item_proto.fuel_categories end)
  if ok_cats and res_cats and next(res_cats) then
    return res_cats
  end
  local ok_cat, res_cat = pcall(function() return item_proto.fuel_category end)
  if ok_cat and res_cat then
    return { res_cat }
  end
  return nil
end



common.remote_control_name = "autodrive-control"

common.remote_control_type = "selection-tool"



common.is_remote_control = function(item_name)
  if not item_name then return false end
  if type(item_name) == "table" then
    item_name = item_name.name
  end
  if item_name == common.remote_control_name then
    return true
  end
  if type(item_name) == "string" and string.match(item_name, "^autodrive%-control%-%d+$") then
    return true
  end
  return false
end

common.get_remote_control_number = function(item_name)
  if not item_name then return nil end
  if type(item_name) == "table" then
    item_name = item_name.name
  end
  if type(item_name) == "string" then
    local num = string.match(item_name, "^autodrive%-control%-(%d+)$")
    if num then
      return tonumber(num)
    end
  end
  return nil
end



common.shortwave_name = "shortwave_fix_limited"
common.shortwave_interface_name = "shortwave_limited"



common.our_link_name = "autodrive-shortwave-link"
common.shortwave_link_name = "SWFL-link"
common.shortwave_port_name = "SWFL-port"
common.shortwave_radio_name = "SWFL-radio"







common.custominput_name_cancel_path = "AD_cancel-path"
common.custominput_name_emergency_stop = "AD_emergency-stop"
common.custominput_name_remote_to_cursor = "AD_RC-to-cursor"



common.shortcut_name_remote_to_cursor = "AD_RC-to-cursor"



common.custom_events = {
  
  
  "on_vehicle_starts_autodriving",
  "on_vehicle_stops_autodriving",
}





common.sensor_name_pattern = data and "autodrive-%s-sensor" or
                                      "autodrive%-[%w%-_]+"


local unlock_tech_map_by_mod = {
  
  ["base"]              = "autodriving",
  ["nullius"]           = "nullius-autodriving",
  ["cargo-ships"]       = "water_transport",
}
common.unlock_tech_map = {}
for mod_name, tech_names in pairs(unlock_tech_map_by_mod) do
  if common.check_mods(mod_name) then
    
    tech_names = type(tech_names) == "table" and tech_names or {tech_names}
    for t, tech_name in pairs(tech_names) do
      
      
      
      
      common.unlock_tech_map[tech_name] = tech_name
    end
  end
end
log("common.unlock_tech_map: "..serpent.block(common.unlock_tech_map))




if script then
  
  common.gui_prefix = "AD_"
  common.gui_vehicles_prefix = common.gui_prefix.."vehicles_"
  common.gui_vehicles_map_prefix = common.gui_prefix.."vehicles-map_"
  common.gui_vehicles_camera_prefix = common.gui_prefix.."vehicles-camera_"

  
  common.ZOOM_DEFAULT = 1
  
  common.ZOOM_MAX = 4
  
  common.ZOOM_MIN = 0.25
  
  common.ZOOM_STEP = 0.05

  
  common.name_offset = {x = 0, y = .5}
  common.selected_offset = {x = 0, y = 0}

  
  common.has_remote_control = function(player_or_index)
    local player = common.ascertain_player(player_or_index)
    if not (player and player.valid) then return false, nil end
    if player.cursor_stack and player.cursor_stack.valid_for_read and common.is_remote_control(player.cursor_stack.name) then
      return true, player.cursor_stack.name
    elseif player.cursor_ghost then
      local gname = player.cursor_ghost.name
      if type(gname) == "table" then gname = gname.name end
      if common.is_remote_control(gname) then
        return true, gname
      end
    end
    return false, nil
  end

  local function resolve_force_and_name(player_or_force)
    if type(player_or_force) == "string" then
      local f = game and game.forces and game.forces[player_or_force]
      return f, player_or_force
    elseif type(player_or_force) == "number" then
      local pl = common.ascertain_player(player_or_force)
      local f = pl and pl.valid and pl.force
      return f, (f and f.valid and f.name or nil)
    elseif type(player_or_force) == "userdata" or type(player_or_force) == "table" then
      if player_or_force.valid then
        if player_or_force.object_name == "LuaPlayer" or player_or_force.object_name == "LuaEntity" then
          local f = player_or_force.force
          return f, (f and f.valid and f.name or nil)
        end
        return player_or_force, player_or_force.name
      end
    end
    return nil, nil
  end

  local function read_visual_setting_raw(visual_key, fallback)
    if common.settings_data and common.settings_data.get_visual then
      local val = common.settings_data.get_visual(visual_key, nil, fallback)
      if val ~= nil then return val end
    elseif mod and mod.settings and mod.settings[visual_key] ~= nil then
      return mod.settings[visual_key]
    end
    return fallback
  end

  local function read_visual_setting(visual_key, fallback)
    return read_visual_setting_raw(visual_key, fallback == true) == true
  end

  common.has_force_remote_control = function(player_or_force)
    if type(player_or_force) == "number" or (type(player_or_force) == "userdata" and player_or_force.valid and player_or_force.object_name == "LuaPlayer") then
      return common.has_remote_control(player_or_force) == true
    end

    local target_force = resolve_force_and_name(player_or_force)
    if game and game.connected_players then
      for _, pl in pairs(game.connected_players) do
        if pl and pl.valid and common.has_remote_control(pl) then
          if not target_force or pl.force == target_force or (pl.force and target_force and pl.force.is_friend and pl.force.is_friend(target_force)) then
            return true
          end
        end
      end
    end
    return false
  end

  
  common.is_remote_visual_allowed = function(visual_key, player_or_force, default_require)
    if not read_visual_setting(visual_key, default_require == true) then
      return true
    end
    return common.has_force_remote_control(player_or_force)
  end

  
  common.get_patrol_visual_alpha_mult = function(player_or_force)
    if common.has_force_remote_control(player_or_force) then
      return 1.0
    end

    local pct = tonumber(read_visual_setting_raw("patrol_path_transparency_without_remote", 70))
    if pct == nil then
      pct = 70
    end
    pct = math.max(0, math.min(100, pct))
    return math.max(0.0, math.min(1.0, (100 - pct) / 100.0))
  end

  
  common.premultiply_color = function(color, alpha_mult, default_alpha)
    if not color then return nil end
    local raw_a = (color.a ~= nil) and color.a or (default_alpha or 1.0)
    local final_a = math.max(0.0, math.min(1.0, raw_a * (alpha_mult or 1.0)))
    return {
      r = (color.r or 1.0) * final_a,
      g = (color.g or 1.0) * final_a,
      b = (color.b or 1.0) * final_a,
      a = final_a,
    }
  end

  common.is_patrol_visual_allowed = function(player_or_force)
    return common.get_patrol_visual_alpha_mult(player_or_force) > 0
  end
end









common.get_startup_settings = function()
  if not (mod and settings and settings.startup) then return end
  mod.settings = mod.settings or {}
  mod.settings.remote_without_research = (common.get_setting_value(settings.startup["autodrive-remote-without-research"]) == true)
end



if script then
  common.get_global_settings = function()

    mod.settings = mod.settings or {}

    local s = settings.global
    local gs = mod.settings
    local s_name

    
    
    
    s_name = "autodrive-vehicle-max-speed"
    gs.vehicle_max_speed = common.get_setting_value(s[s_name]) or 100
    gs.vehicle_max_speed_tiles = gs.vehicle_max_speed / 216.0

    s_name = "autodrive-convoy-max-speed"
    gs.convoy_max_speed = common.get_setting_value(s[s_name]) or 100
    gs.convoy_max_speed_tiles = gs.convoy_max_speed / 216.0

    s_name = "autodrive-convoy-distance"
    gs.convoy_distance = common.get_setting_value(s[s_name]) or 100

    s_name = "autodrive-convoy-min-vehicles"
    gs.convoy_min_vehicles = common.get_setting_value(s[s_name]) or 2

    s_name = "autodrive-convoy-enable-spidertrons"
    gs.convoy_enable_spidertrons = (common.get_setting_value(s[s_name]) == true)

    s_name = "autodrive-convoy-enable-aircraft"
    gs.convoy_enable_aircraft = (common.get_setting_value(s[s_name]) == true)

    s_name = "autodrive-obstacle-clearance-buffer"
    gs.obstacle_clearance_buffer = common.get_setting_value(s[s_name]) or 2.0

    
    s_name = "autodrive-path-line-thickness"
    gs.path_line_width = common.get_setting_value(s[s_name]) or 2.0

    s_name = "autodrive-path-show"
    gs.path_show = (common.get_setting_value(s[s_name]) == true)

    s_name = "autodrive-follow-path-require-remote"
    gs.follow_path_require_remote = (common.get_setting_value(s[s_name]) ~= false)

    s_name = "autodrive-path-color"
    gs.path_line_color = common.get_setting_value(s[s_name]) or {r = 0.15, g = 0.75, b = 0.30}

    s_name = "autodrive-patrol-path-show"
    gs.patrol_path_show = (common.get_setting_value(s[s_name]) == true)

    s_name = "autodrive-patrol-path-transparency-without-remote"
    local raw_patrol_pct = tonumber(common.get_setting_value(s[s_name]))
    gs.patrol_path_transparency_without_remote = math.max(0, math.min(100, raw_patrol_pct ~= nil and raw_patrol_pct or 70))

    s_name = "autodrive-patrol-path-color"
    gs.patrol_path_color = common.get_setting_value(s[s_name]) or {r = 0.75, g = 0.25, b = 0.95}

    
    s_name = "autodrive-visual-show-selection-frame"
    gs.visual_show_selection_frame = (common.get_setting_value(s[s_name]) ~= false)

    s_name = "autodrive-visual-show-status-ring"
    gs.visual_show_status_ring = (common.get_setting_value(s[s_name]) == true)

    s_name = "autodrive-visual-show-stuck-arcs"
    gs.visual_show_stuck_arcs = (common.get_setting_value(s[s_name]) == true)

    s_name = "autodrive-visual-stuck-arcs-color"
    gs.visual_stuck_arcs_color = common.get_setting_value(s[s_name]) or {r = 1.00, g = 0.50, b = 0.00}

    s_name = "autodrive-visual-show-scanner-safe"
    gs.visual_show_scanner_safe = (common.get_setting_value(s[s_name]) == true)

    s_name = "autodrive-visual-scanner-safe-color"
    gs.visual_scanner_safe_color = common.get_setting_value(s[s_name]) or {r = 0.20, g = 0.65, b = 0.80}

    s_name = "autodrive-visual-show-scanner-blocked"
    gs.visual_show_scanner_blocked = (common.get_setting_value(s[s_name]) == true)

    s_name = "autodrive-visual-scanner-blocked-color"
    gs.visual_scanner_blocked_color = common.get_setting_value(s[s_name]) or {r = 0.75, g = 0.20, b = 0.20}

    s_name = "autodrive-visual-show-scanner-target"
    gs.visual_show_scanner_target = (common.get_setting_value(s[s_name]) == true)

    s_name = "autodrive-visual-scanner-target-color"
    gs.visual_scanner_target_color = common.get_setting_value(s[s_name]) or {r = 0.20, g = 0.85, b = 0.35}

    s_name = "autodrive-visual-order-reticle-color"
    gs.visual_order_reticle_color = common.get_setting_value(s[s_name]) or {r = 0.15, g = 0.60, b = 0.30, a = 0.65}

    s_name = "autodrive-vehicle-recolor"
    gs.vehicle_recolor = (common.get_setting_value(s[s_name]) == true)

    
    s_name = "autodrive-enable-segment-subdivision"
    gs.enable_segment_subdivision = (common.get_setting_value(s[s_name]) ~= false)

    s_name = "autodrive-separation-enabled"
    gs.separation_enabled = (common.get_setting_value(s[s_name]) ~= false)
  end
end



common.number_from_string = function(look_in, find_pattern)
  return tonumber(look_in:match(find_pattern))
end




common.states_differ = function(a, b)
  return (not a) ~= (not b)
end




common.table_contains = function(tab, value)
  local ret
  for k, v in pairs(tab or common.EMPTY_TAB) do
    if v == value then
      ret = k
      break
    end
  end
  return ret
end



common.is_negative_number = function(x)
  local n = tonumber(x)
  if n then
    if n < 0 then
      return true
    elseif n == 0 then
      return tostring(x):sub(1, 1) == "-"
    end
  end
  return false
end



common.is_positive_number = function(x)
  local n = tonumber(x)
  if n then
    if n > 0 then
      return true
    elseif n == 0 then
      return tostring(x):sub(1, 1) ~= "-"
    end
  end
  return false
end










  

  
  
  

  
  
  

  
  







common.loc_name = function(entity, flags)

  local ignore_custom_name = flags and flags.ignore_custom_name
  local ignore_unit_number = flags and flags.ignore_unit_number

  
  
  local loc_name = (not entity and "nil") or
                    (not entity.valid and entity.object_name) or
                    (entity.object_name == "LuaEquipment" and
                      entity.prototype.localised_name) or
                    entity.localised_name or entity.name

  
  
  local append

  
  local id = (entity.object_name == "LuaEntity") and
                entity.valid and entity.unit_number

  if id and not (ignore_custom_name and ignore_unit_number) then
    
    if not ignore_custom_name then
      local name_by_id = mod.named_vehicles.by_id[id]
      append = name_by_id and name_by_id.name and common.enquote(name_by_id.name)
    end

    
    if not (append or ignore_unit_number) then
      append = id
    end
  end

  return {"", loc_name, append and " ", append}
end




common.is_same_loc_string = function(text_a, text_b)

  local ret

  
  if type(text_a) == type(text_b) then
    
    if type(text_a) == "table" then
      ret = util.table.compare(text_a, text_b)

    
    else
      ret = (text_a == text_b)
    end
  end

  return ret
end










common.output = function(player, msg, color)

  color = common.ascertain_color(color)
  player = msg and common.ascertain_player(player)
  if player and player.valid then
    
    
    if color then
      player.print({"", msg}, color)
    else
      player.print({"", msg})
    end
  end

end



common.add_to_msg = function(msg, strings)

  for a, add in pairs(strings) do
    table.insert(msg, add)
  end

  return msg
end



common.format_position = function(position)
  position = common.normalize_position(position)
  return string.format("x=%s, y=%s", position.x, position.y)
end



common.format_position_short = function(position)
  position = common.normalize_position(position)
  return position.x..", "..position.y
end




common.swap_args = function(a, b, condition)

  if a and condition and b == nil then
    b, a = a, nil
  end

  return a, b
end


return common
