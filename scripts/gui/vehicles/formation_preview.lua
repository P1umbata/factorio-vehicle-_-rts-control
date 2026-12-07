


local Layout = require("scripts.vehicle_groups.layout")
local settings_data = require("scripts.gui.vehicles.settings_data")

return function(M)
  local formation_preview = {}
  local gui_names = M.gui_names
  local PREVIEW_CAM_HEIGHT = 360
  local PREVIEW_SURFACE_NAME = AD.formation_preview_surface_name or "autodrive_formation_preview"

  
  
  
  local function get_or_create_preview_surface()
    local surf = game.surfaces[PREVIEW_SURFACE_NAME]
    local needs_grid = false
    if not (surf and surf.valid) then
      surf = game.create_surface(PREVIEW_SURFACE_NAME, {
        default_enable_all_autoplace_controls = false,
        starting_area = "none",
        width = 128,
        height = 128,
      })
      surf.generate_with_lab_tiles = false
      surf.request_to_generate_chunks({0, 0}, 3)
      surf.force_generate_chunk_requests()
      needs_grid = true
    end

    if not surf.always_day then
      surf.always_day = true
    end
    if surf.daytime ~= 0 then
      surf.daytime = 0
    end
    if surf.show_clouds ~= false then
      surf.show_clouds = false
    end

    if not mod.formation_preview_checker_v2 then
      needs_grid = true
      mod.formation_preview_checker_v2 = true
    end

    if needs_grid then
      local black_tile = "out-of-map"
      local grey_tile = "lab-dark-2"

      local tiles = {}
      for x = -60, 60 do
        for y = -60, 60 do
          local name = ((x + y) % 2 == 0) and black_tile or grey_tile
          tiles[#tiles + 1] = { name = name, position = {x = x, y = y} }
        end
      end
      pcall(function() surf.set_tiles(tiles) end)
    end

    if AD.hide_formation_preview_surface then
      AD.hide_formation_preview_surface(surf)
    end

    return surf
  end

  
  
  
  local function resolve_preview_vehicle_name(player, mode, val, g_type)
    if mode == "model" and val and val ~= "all" then
      if prototypes.entity[val] then
        return val
      end
    end

    local target_type = (mode == "type" and val ~= "all" and val) or g_type

    
    if player and player.valid and player.force and player.force.valid then
      local placed = (M.get_force_placed_vehicles and M.get_force_placed_vehicles(player.force))
                  or (mod.force_data and mod.force_data[player.force.name] and mod.force_data[player.force.name].vehicles)
      if placed then
        local seen, candidates = {}, {}
        for _, v_obj in pairs(placed) do
          local ent = (v_obj and v_obj.object_name ~= "LuaEntity" and v_obj.entity) or v_obj
          if ent and ent.valid and not (AD_vehicle and AD_vehicle.is_excluded_vehicle and AD_vehicle.is_excluded_vehicle(ent)) then
            local mtype = (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(ent)) or "ground"
            if (not target_type or mtype == target_type) and not seen[ent.name] then
              seen[ent.name] = true
              table.insert(candidates, ent.name)
            end
          end
        end
        if #candidates > 0 then
          table.sort(candidates)
          return candidates[1]
        end
      end
    end
    if target_type == "spider" then
      if prototypes.entity["spidertron"] then return "spidertron" end
      for name, proto in pairs(prototypes.entity) do
        if proto.type == "spider-vehicle" and not (AD_vehicle and AD_vehicle.is_excluded_vehicle and AD_vehicle.is_excluded_vehicle(proto)) then
          return name
        end
      end
    elseif target_type == "water" then
      for name, proto in pairs(prototypes.entity) do
        if proto.type == "car"
           and not (AD_vehicle and AD_vehicle.is_excluded_vehicle and AD_vehicle.is_excluded_vehicle(proto))
           and AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(proto) == "water" then
          return name
        end
      end
    elseif target_type == "flying" then
      for name, proto in pairs(prototypes.entity) do
        if proto.type == "car"
           and not (AD_vehicle and AD_vehicle.is_excluded_vehicle and AD_vehicle.is_excluded_vehicle(proto))
           and AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(proto) == "flying" then
          return name
        end
      end
    elseif target_type == "amphibious" then
      for name, proto in pairs(prototypes.entity) do
        if proto.type == "car"
           and not (AD_vehicle and AD_vehicle.is_excluded_vehicle and AD_vehicle.is_excluded_vehicle(proto))
           and AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(proto) == "amphibious" then
          return name
        end
      end
    end

    if prototypes.entity["car"] then
      return "car"
    end
    if prototypes.entity["tank"] then
      return "tank"
    end
    for name, proto in pairs(prototypes.entity) do
      if (proto.type == "car" or proto.type == "spider-vehicle") and not (AD_vehicle and AD_vehicle.is_excluded_vehicle and AD_vehicle.is_excluded_vehicle(proto)) then
        return name
      end
    end
    return "car"
  end

  
  
  
  local function clear_preview_markers(surf)
    if AD.clear_formation_preview_entities then
      AD.clear_formation_preview_entities(surf)
    end
  end

  local function is_preview_active_for_player(player)
    if not (player and player.valid and player.connected) then return false end
    local main_gui = player.gui.screen[gui_names and gui_names.frames and gui_names.frames.main]
    if main_gui and main_gui.valid and main_gui.visible then
      local inner = main_gui["inner-frame"]
      local tabbed_pane = inner and inner.valid and inner["AD_vehicles_tabbed_pane"]
      if tabbed_pane and tabbed_pane.valid and tabbed_pane.selected_tab_index == 3 then
        return true
      end
    end
    local legacy_frame = player.gui.screen["AD_formation_preview_frame"]
    if legacy_frame and legacy_frame.valid and legacy_frame.visible then
      return true
    end
    return false
  end

  local function any_player_viewing_preview(exclude_player_index)
    if not (game and game.connected_players) then return false end
    for _, pl in pairs(game.connected_players) do
      if pl and pl.valid and pl.index ~= exclude_player_index and is_preview_active_for_player(pl) then
        return true
      end
    end
    return false
  end

  
  
  
  local function freeze_preview_entity(ent, color)
    if not (ent and ent.valid) then return end
    pcall(function() ent.operable = false end)
    pcall(function() ent.destructible = false end)
    pcall(function() ent.minable = false end)
    pcall(function() ent.orientation = 0 end)
    pcall(function() ent.energy = 1000000000 end)
    if color then
      pcall(function() ent.color = color end)
    end

    
    local burner = ent.burner
    if burner and burner.valid then
      local fuel_inv = burner.inventory or (ent.get_fuel_inventory and ent.get_fuel_inventory())
      if fuel_inv and fuel_inv.valid then
        local candidates = { "coal", "solid-fuel", "rocket-fuel", "nuclear-fuel", "wood" }
        local chosen_fuel = nil
        for _, name in ipairs(candidates) do
          local ok, can = pcall(function() return fuel_inv.can_insert({ name = name, count = 1 }) end)
          if ok and can then
            chosen_fuel = name
            break
          end
        end
        if not chosen_fuel and prototypes.get_item_filtered then
          local ok, fuel_items = pcall(function() return prototypes.get_item_filtered({ { filter = "fuel" } }) end)
          if ok and fuel_items then
            for name, _ in pairs(fuel_items) do
              local ok_ins, can = pcall(function() return fuel_inv.can_insert({ name = name, count = 1 }) end)
              if ok_ins and can then
                chosen_fuel = name
                break
              end
            end
          end
        end
        if chosen_fuel then
          pcall(function() fuel_inv.insert({ name = chosen_fuel, count = 10 }) end)
          pcall(function()
            burner.currently_burning = chosen_fuel
            burner.remaining_burning_fuel = 1000000000
          end)
        end
      end
    end
  end

  
  
  
  local function find_preview_camera(player)
    if not (player and player.valid) then return nil end
    local main_gui = player.gui.screen[gui_names and gui_names.frames and gui_names.frames.main]
    if main_gui and main_gui.valid then
      local inner = main_gui["inner-frame"]
      local tabbed_pane = inner and inner.valid and inner["AD_vehicles_tabbed_pane"]
      local pane = tabbed_pane and tabbed_pane.valid and tabbed_pane["AD_formation_tab_pane"]
      if pane and pane.valid then
        local card = pane["formation_preview_card"]
        local cam_frame = card and card.valid and card["camera_inner_frame"]
        local cam = cam_frame and cam_frame.valid and cam_frame["AD_formation_preview_camera"]
        if cam and cam.valid then return cam end
      end
    end
    local frame = player.gui.screen["AD_formation_preview_frame"]
    if frame and frame.valid then
      local cam_frame = frame["camera_inner_frame"]
      local cam = cam_frame and cam_frame.valid and cam_frame["AD_formation_preview_camera"]
      if cam and cam.valid then return cam end
    end
    return nil
  end

  
  
  
  formation_preview.update_preview_slots = function(player, force_mode, force_val, force_gtype)
    if not (player and player.valid) then return end
    if not is_preview_active_for_player(player) then
      if not any_player_viewing_preview(player.index) then
        clear_preview_markers()
      end
      return
    end
    local surf = get_or_create_preview_surface()
    if not (surf and surf.valid) then return end

    local p_data = mod.player_data and mod.player_data[player.index]
    local mode = force_mode or (p_data and p_data.formation_cfg_mode) or "type"
    local val = force_val or (p_data and p_data.formation_cfg_val) or "ground"
    if mode == "all" then
      mode = "type"
      val = "ground"
    end
    local g_type = force_gtype or (p_data and p_data.formation_cfg_group_type) or (mode == "type" and val ~= "all" and val) or nil

    if mode == "model" and val ~= "all" and not g_type then
      g_type = (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(val))
            or (AD_sensors and AD_sensors.follow and AD_sensors.follow.get_model_movement_type and AD_sensors.follow.get_model_movement_type(val, player))
            or "ground"
    end

    local eff_model = (mode == "model" and val ~= "all" and val) or nil
    local eff_type = (mode == "type" and val ~= "all" and val) or (mode == "model" and g_type) or nil
    local eff = settings_data.get_effective_formation_settings(player, eff_model, eff_type)
    local shape_id = (eff and eff.shape) or "circle"

    local v_proto_name = resolve_preview_vehicle_name(player, mode, val, g_type)
    local v_size = settings_data.get_vehicle_size(v_proto_name, player)
    local spacing = settings_data.compute_spacing(v_size, eff)

    clear_preview_markers(surf)

    
    local preview_layout = Layout.get_preview_slots(spacing, shape_id, { x = 0, y = -1 })
    local max_dist = 0

    if preview_layout and preview_layout.leader then
      local lp = preview_layout.leader
      local d = math.sqrt(lp.x * lp.x + lp.y * lp.y)
      if d > max_dist then max_dist = d end

      local leader_ent = surf.create_entity({
        name = v_proto_name,
        position = { x = lp.x, y = lp.y },
        force = "neutral",
        create_build_effect_smoke = false,
        raise_built = false,
      })
      if leader_ent and leader_ent.valid then
        freeze_preview_entity(leader_ent, { r = 1.0, g = 0.85, b = 0.2, a = 1.0 })
        table.insert(mod.formation_preview_markers, leader_ent)
      end
    end

    
    for _, pt in ipairs((preview_layout and preview_layout.followers) or {}) do
      local d = math.sqrt(pt.x * pt.x + pt.y * pt.y)
      if d > max_dist then max_dist = d end

      local slot_ent = surf.create_entity({
        name = v_proto_name,
        position = { x = pt.x, y = pt.y },
        force = "neutral",
        create_build_effect_smoke = false,
        raise_built = false,
      })
      if slot_ent and slot_ent.valid then
        freeze_preview_entity(slot_ent, { r = 0.5, g = 0.75, b = 1.0, a = 1.0 })
        table.insert(mod.formation_preview_markers, slot_ent)
      end
    end

    
    local BASE_ZOOM = 0.65
    local MIN_ZOOM = math.max(AD.ZOOM_MIN or 0.25, 0.30)
    local total_radius = max_dist + (v_size * 0.5)
    local bounded_radius = math.max(3.0, total_radius)
    local fit_zoom = (PREVIEW_CAM_HEIGHT * 0.45) / (32 * bounded_radius)
    local target_zoom = math.max(MIN_ZOOM, math.min(BASE_ZOOM, fit_zoom))

    local cam = find_preview_camera(player)
    if cam and cam.valid then
      cam.zoom = target_zoom
      cam.position = { x = 0, y = 0 }
    end
  end

  
  
  
  formation_preview.sync_dock_location = function(player)
    if not (player and player.valid) then return end
    local frame = player.gui.screen["AD_formation_preview_frame"]
    if frame and frame.valid then
      frame.destroy()
    end
  end

  
  
  
  formation_preview.show_preview_frame = function(player, force_mode, force_val, force_gtype)
    if not (player and player.valid) then return end
    local frame = player.gui.screen["AD_formation_preview_frame"]
    if frame and frame.valid then
      frame.destroy()
    end
    formation_preview.update_preview_slots(player, force_mode, force_val, force_gtype)
  end

  
  
  
  formation_preview.hide_preview_frame = function(player)
    local p_idx = nil
    if player and player.valid then
      p_idx = player.index
      local frame = player.gui.screen["AD_formation_preview_frame"]
      if frame and frame.valid then
        frame.destroy()
      end
    end
    if not any_player_viewing_preview(p_idx) then
      clear_preview_markers()
    end
  end

  formation_preview.get_or_create_preview_surface = get_or_create_preview_surface
  M.formation_preview = formation_preview
  if M.player_vehicles then
    M.player_vehicles.formation_preview = formation_preview
  end
  return formation_preview
end
