



local helpers = require("scripts.vehicle_groups.shapes.helpers")

local square = {
  id = "square",
  locale_key = "AD-GUI.formation-shape-square",
  tooltip_key = "AD-GUI.formation-shape-square-tt",
}




local function get_grid_dims(n_vehicles, max_layers)
  local cols, rows
  if max_layers and max_layers >= 1 then
    rows = math.min(n_vehicles, math.max(1, math.floor(max_layers)))
    cols = math.max(1, math.ceil(n_vehicles / rows))
  else
    cols = math.max(1, math.ceil(math.sqrt(n_vehicles)))
    rows = math.max(1, math.ceil(n_vehicles / cols))
  end
  local core_half = math.ceil(math.max(cols, rows) / 2)
  return cols, rows, core_half
end




function square.get_default_layer_count(n_vehicles)
  if not (n_vehicles and n_vehicles >= 1) then return 1 end
  local _, rows = get_grid_dims(n_vehicles, nil)
  return rows
end




function square.get_bounds(n_vehicles, spacing, context)
  local max_layers = context and context.max_layers
  local _, _, core_half = get_grid_dims(n_vehicles, max_layers)
  local base_layer = core_half + 1
  local initial_layers = base_layer + 2
  local max_expansion = base_layer + 30
  local search_radius = (initial_layers + 2) * spacing + 15.0
  return {
    base_layer = base_layer,
    initial_layers = initial_layers,
    base_ring = base_layer,
    initial_rings = initial_layers,
    max_expansion = max_expansion,
    search_radius = search_radius,
  }
end




function square.generate_layer_range(target, spacing, n_vehicles, from_layer, to_layer, context)
  local spots = {}
  if not (target and spacing and n_vehicles and n_vehicles >= 1) then
    return spots
  end

  local max_layers = context and context.max_layers
  local ux, uy, rx, ry = helpers.resolve_axes(context)
  local cols, rows, core_half = get_grid_dims(n_vehicles, max_layers)

  local function add_spot(fwd_off, lat_off, layer_idx)
    table.insert(spots, {
      x = target.x + ux * fwd_off + rx * lat_off,
      y = target.y + uy * fwd_off + ry * lat_off,
      ring = layer_idx,
      layer = layer_idx,
    })
  end

  
  if from_layer <= 0 and to_layer >= 0 then
    if n_vehicles == 1 then
      add_spot(0, 0, 0)
    else
      local row_center = (rows - 1) * 0.5
      local remaining = n_vehicles
      for r = 0, rows - 1 do
        local row_count = math.min(cols, remaining)
        remaining = remaining - row_count
        local fwd_off = (row_center - r) * spacing
        local col_center = (row_count - 1) * 0.5
        for c = 0, row_count - 1 do
          local lat_off = (c - col_center) * spacing
          add_spot(fwd_off, lat_off, 0)
        end
      end
    end
  end

  
  local start_r = math.max(core_half + 1, from_layer)
  for r = start_r, to_layer do
    local shell = r - core_half
    local half_r = (rows - 1) * 0.5 + shell
    local half_c = (cols - 1) * 0.5 + shell
    local n_lat = math.max(1, math.floor(half_c * 2 + 0.5))
    local n_fwd = math.max(1, math.floor(half_r * 2 + 0.5))

    for c = 0, n_lat - 1 do
      local lat_off = (-half_c + (c / n_lat) * (2 * half_c)) * spacing
      add_spot(half_r * spacing, lat_off, r)
    end
    for k = 0, n_fwd - 1 do
      local fwd_off = (half_r - (k / n_fwd) * (2 * half_r)) * spacing
      add_spot(fwd_off, half_c * spacing, r)
    end
    for c = 0, n_lat - 1 do
      local lat_off = (half_c - (c / n_lat) * (2 * half_c)) * spacing
      add_spot(-half_r * spacing, lat_off, r)
    end
    for k = 0, n_fwd - 1 do
      local fwd_off = (-half_r + (k / n_fwd) * (2 * half_r)) * spacing
      add_spot(fwd_off, -half_c * spacing, r)
    end
  end

  return spots
end




function square.get_preview_slots(spacing, dir)
  local all_spots = square.generate_layer_range({ x = 0, y = 0 }, spacing, 9, 0, 0, {
    dir = dir or { x = 0, y = -1 },
    is_preview = true,
  })
  local leader = all_spots[2] or all_spots[1] or { x = 0, y = 0 }
  local followers = {}
  for i, pt in ipairs(all_spots) do
    if i ~= 2 then
      table.insert(followers, pt)
    end
  end
  return {
    leader = leader,
    followers = followers,
  }
end

return square
