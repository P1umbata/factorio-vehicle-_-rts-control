


local settings_data = require("scripts.gui.vehicles.settings_data")

local SHAPES = {
  circle = require("scripts.vehicle_groups.shapes.circle"),
  square = require("scripts.vehicle_groups.shapes.square"),
  triangle = require("scripts.vehicle_groups.shapes.triangle"),
}
local SHAPE_ORDER = { "circle", "square", "triangle" }

local Layout = {}










function Layout.get_shape(shape_id)
  if shape_id and SHAPES[shape_id] then
    return SHAPES[shape_id]
  end
  return SHAPES.circle
end







function Layout.get_available_shapes()
  local list = {}
  for _, sid in ipairs(SHAPE_ORDER) do
    local mod_shape = SHAPES[sid]
    if mod_shape then
      table.insert(list, {
        id = mod_shape.id,
        locale_key = mod_shape.locale_key,
        tooltip_key = mod_shape.tooltip_key,
      })
    end
  end
  return list
end




function Layout.resolve_drag_layers(dist, min_dist, spacing, n_vehicles, shape_id)
  if not (n_vehicles and n_vehicles > 1) then
    return nil
  end
  local threshold = min_dist or 2.0
  local extra = math.max(0, (dist or threshold) - threshold)
  local step = math.max(2.0, (spacing or 4.0) * 2.0)
  local stage = math.floor(extra / step)

  if stage <= 0 then
    return nil
  end

  local shape = Layout.get_shape(shape_id)
  local max_layers = shape.get_default_layer_count and shape.get_default_layer_count(n_vehicles) or n_vehicles

  if shape.id == "circle" then
    return math.max(1, max_layers - (stage - 1))
  end

  return math.max(1, max_layers - stage)
end











local function dist_sq(p1, p2)
  
  return (p1.x - p2.x)^2 + (p1.y - p2.y)^2
end













function Layout.calculate_group_metrics(selected_vehicles, target, options)
  
  if not (selected_vehicles and #selected_vehicles > 0 and target) then
    return nil
  end

  
  local sorted_vehicles = {}
  for _, sv in ipairs(selected_vehicles) do
    if sv.vehicle and sv.vehicle.valid then
      table.insert(sorted_vehicles, sv)
    end
  end
  
  if #sorted_vehicles == 0 then
    return nil
  end

  
  table.sort(sorted_vehicles, function(a, b)
    local pa = (a.vehicle and a.vehicle.valid and a.vehicle.position) or target
    local pb = (b.vehicle and b.vehicle.valid and b.vehicle.position) or target
    return dist_sq(pa, target) < dist_sq(pb, target)
  end)

  
  local max_vehicle_size = 0
  for _, sv in ipairs(sorted_vehicles) do
    local v = sv.vehicle
    if v and v.valid then
      local vsz = 3.0
      
      if AD_vehicle and AD_vehicle.master_get_vehicle_metrics then
        local m = AD_vehicle.master_get_vehicle_metrics(v, sv.state, options)
        vsz = m and m.size or vsz
      else
        
        local c_box = v.prototype and v.prototype.collision_box or v.collision_box
        local v_w = (c_box and c_box.right_bottom and c_box.left_top) and math.abs(c_box.right_bottom.x - c_box.left_top.x) or 3.0
        local v_h = (c_box and c_box.right_bottom and c_box.left_top) and math.abs(c_box.right_bottom.y - c_box.left_top.y) or 3.0
        vsz = math.max(v_w, v_h)
      end
      
      if vsz > max_vehicle_size then max_vehicle_size = vsz end
    end
  end

  
  local player = (options and (options.player or options.player_index or options.p))
              or (selected_vehicles[1] and selected_vehicles[1].state and (selected_vehicles[1].state.owner or selected_vehicles[1].state.player))
  local has_opt_mult = options and options.mult ~= nil
  local has_opt_pad = options and options.pad ~= nil
  local mult = has_opt_mult and options.mult or nil
  local pad = has_opt_pad and options.pad or nil

  
  local lead_shape = options and options.shape
  local custom_tiles_max = 0
  local has_group_veh = false
  for i, sv in ipairs(sorted_vehicles) do
    local v = sv.vehicle
    if v and v.valid then
      local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(v)
      local eff = settings_data.get_effective_formation_settings(player, v.name, mtype)
      if eff and eff.spacing_tiles ~= nil and not (has_opt_mult or has_opt_pad) then
        local vsz = settings_data.get_vehicle_size(v, player)
        local t_spc = settings_data.compute_spacing(vsz, eff)
        if t_spc > custom_tiles_max then
          custom_tiles_max = t_spc
        end
      else
        has_group_veh = true
        if not has_opt_mult and eff and eff.spacing_mult ~= nil then
          if mult == nil or eff.spacing_mult > mult then
            mult = eff.spacing_mult
          end
        end
        if not has_opt_pad and eff and eff.spacing_padding ~= nil then
          if pad == nil or eff.spacing_padding > pad then
            pad = eff.spacing_padding
          end
        end
      end
      
      if i == 1 and not lead_shape and eff and eff.shape then
        lead_shape = eff.shape
      end
    end
  end
  if mult == nil then
    mult = (AD and AD.settings_data and AD.settings_data.get_formation("spacing_mult", player)) or (mod.settings and mod.settings.formation_spacing_mult) or 1.0
  end
  if pad == nil then
    pad = (AD and AD.settings_data and AD.settings_data.get_formation("spacing_padding", player)) or (mod.settings and mod.settings.formation_spacing_padding) or 2.0
  end
  if not (lead_shape and SHAPES[lead_shape]) then
    lead_shape = (AD and AD.settings_data and AD.settings_data.get_formation("shape", player)) or "circle"
  end
  local shape_mod = Layout.get_shape(lead_shape)
  
  local group_spacing = has_group_veh and settings_data.compute_spacing(max_vehicle_size, { spacing_mult = mult, spacing_padding = pad }) or 0
  local spacing = math.max(max_vehicle_size + 0.4, group_spacing, custom_tiles_max)

  
  local start_center_x, start_center_y = 0.0, 0.0
  for _, sv in ipairs(sorted_vehicles) do
    if sv.vehicle and sv.vehicle.valid then
      start_center_x = start_center_x + sv.vehicle.position.x
      start_center_y = start_center_y + sv.vehicle.position.y
    end
  end
  start_center_x = start_center_x / #sorted_vehicles
  start_center_y = start_center_y / #sorted_vehicles

  
  local unit_dir_x, unit_dir_y
  local opt_dir = options and options.dir
  if opt_dir and opt_dir.x and opt_dir.y then
    local od_len = math.sqrt(opt_dir.x * opt_dir.x + opt_dir.y * opt_dir.y)
    if od_len > 0.01 then
      unit_dir_x = opt_dir.x / od_len
      unit_dir_y = opt_dir.y / od_len
    end
  end
  if not unit_dir_x then
    local dir_x = target.x - start_center_x
    local dir_y = target.y - start_center_y
    local dir_len = math.sqrt(dir_x * dir_x + dir_y * dir_y)
    
    unit_dir_x = (dir_len > 0.1) and (dir_x / dir_len) or 1.0
    unit_dir_y = (dir_len > 0.1) and (dir_y / dir_len) or 0.0
  end
  local unit_dir = { x = unit_dir_x, y = unit_dir_y }

  
  return {
    sorted_vehicles = sorted_vehicles,
    spacing = spacing,
    max_vehicle_size = max_vehicle_size,
    start_center = { x = start_center_x, y = start_center_y },
    unit_dir = unit_dir,
    dir = unit_dir,
    shape = shape_mod.id,
    max_layers = options and options.max_layers or nil,
  }
end




function Layout.get_base_ring_count(n_vehicles, shape_id, context)
  local shape = Layout.get_shape(shape_id)
  if shape.get_base_ring_count then
    return shape.get_base_ring_count(n_vehicles, context)
  end
  local bounds = shape.get_bounds and shape.get_bounds(n_vehicles, 4.0, context)
  return (bounds and bounds.base_layer) or 1
end












function Layout.get_search_bounds(n_vehicles, spacing, shape_id, context)
  local shape = Layout.get_shape(shape_id)
  return shape.get_bounds(n_vehicles, spacing, context)
end




function Layout.get_ring_radius(r, n_vehicles, spacing, base_ring, shape_id, context)
  local shape = Layout.get_shape(shape_id)
  if shape.get_ring_radius then
    return shape.get_ring_radius(r, n_vehicles, spacing, base_ring, context)
  end
  return r * spacing
end
















function Layout.generate_spots(target, spacing, n_vehicles, from_layer, to_layer, context, shape_id)
  local shape = Layout.get_shape(shape_id)
  return shape.generate_layer_range(target, spacing, n_vehicles, from_layer, to_layer, context)
end




function Layout.generate_ring_range(target, spacing, n_vehicles, from_ring, to_ring, shape_id, context)
  return Layout.generate_spots(target, spacing, n_vehicles, from_ring, to_ring, context, shape_id)
end




function Layout.get_geometric_slots(target, n_vehicles, spacing, shape_id, dir, options)
  if not (target and n_vehicles and n_vehicles >= 1 and spacing) then
    return {}
  end

  local slots = {}
  local ctx = { dir = dir, max_layers = options and options.max_layers or nil }
  local bounds = Layout.get_search_bounds(n_vehicles, spacing, shape_id, ctx)
  local base_layer = (bounds and (bounds.base_layer or bounds.base_ring)) or 1
  local min_d_sq = (spacing - 1.0) ^ 2

  local function append_filtered(spot_list)
    for _, spot in ipairs(spot_list or {}) do
      local is_ok = true
      for _, chosen in ipairs(slots) do
        local dx = spot.x - chosen.x
        local dy = spot.y - chosen.y
        if (dx * dx + dy * dy) < min_d_sq then
          is_ok = false
          break
        end
      end
      if is_ok then
        table.insert(slots, { x = spot.x, y = spot.y })
        if #slots >= n_vehicles then break end
      end
    end
  end

  append_filtered(Layout.generate_spots(target, spacing, n_vehicles, 0, base_layer, ctx, shape_id))
  if #slots < n_vehicles then
    append_filtered(Layout.generate_spots(target, spacing, n_vehicles, base_layer + 1, base_layer + 2, ctx, shape_id))
  end

  return slots
end




function Layout.get_preview_slots(spacing, shape_id, dir)
  local shape = Layout.get_shape(shape_id)
  if shape.get_preview_slots then
    return shape.get_preview_slots(spacing, dir)
  end
  return {
    leader = { x = 0, y = 0 },
    followers = Layout.generate_spots({ x = 0, y = 0 }, spacing, 10, 1, 2, { dir = dir, is_preview = true }, shape_id),
  }
end

return Layout
