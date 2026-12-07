



local helpers = require("scripts.vehicle_groups.shapes.helpers")

local triangle = {
  id = "triangle",
  locale_key = "AD-GUI.formation-shape-triangle",
  tooltip_key = "AD-GUI.formation-shape-triangle-tt",
}




local function get_triangle_dims(n_vehicles)
  local rows = 1
  local cap = 1
  while cap < n_vehicles do
    rows = rows + 1
    cap = cap + rows
  end
  local core_half = math.max(1, math.ceil(rows / 2))
  return rows, core_half
end




function triangle.get_bounds(n_vehicles, spacing)
  local _, core_half = get_triangle_dims(n_vehicles)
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




function triangle.generate_layer_range(target, spacing, n_vehicles, from_layer, to_layer, context)
  local spots = {}
  if not (target and spacing and n_vehicles and n_vehicles >= 1) then
    return spots
  end

  local ux, uy, rx, ry = helpers.resolve_axes(context)
  local rows, core_half = get_triangle_dims(n_vehicles)
  local SQRT3 = math.sqrt(3)
  local row_step = (n_vehicles == 2) and spacing or (spacing * SQRT3 * 0.5)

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
        local row_cap = r + 1
        local row_count = math.min(row_cap, remaining)
        remaining = remaining - row_count
        local fwd_off = (row_center - r) * row_step
        local full_center = r * 0.5

        if row_count == row_cap then
          for c = 0, r do
            add_spot(fwd_off, (c - full_center) * spacing, 0)
          end
        else
          
          
          local indices = {}
          for c = 0, r do
            table.insert(indices, c)
          end
          table.sort(indices, function(a, b)
            local da = math.abs(a - full_center)
            local db = math.abs(b - full_center)
            if math.abs(da - db) > 1e-6 then
              return da < db
            end
            return a < b
          end)
          local chosen = {}
          for k = 1, row_count do
            table.insert(chosen, indices[k])
          end
          table.sort(chosen)
          for _, c in ipairs(chosen) do
            add_spot(fwd_off, (c - full_center) * spacing, 0)
          end
        end
      end
    end
  end

  
  local apex_fwd_0 = (rows - 1) * 0.5 * row_step
  local rear_fwd_0 = -(rows - 1) * 0.5 * row_step

  local function emit_edge(p1_fwd, p1_lat, p2_fwd, p2_lat, layer_idx)
    local df = p2_fwd - p1_fwd
    local dl = p2_lat - p1_lat
    local edge_len = math.sqrt(df * df + dl * dl)
    local steps = math.max(1, math.floor(edge_len / spacing))
    for k = 0, steps - 1 do
      local t = k / steps
      add_spot(p1_fwd + df * t, p1_lat + dl * t, layer_idx)
    end
  end

  local start_r = math.max(core_half + 1, from_layer)
  for r = start_r, to_layer do
    local shell = r - core_half
    local apex_fwd = apex_fwd_0 + shell * 2.0 * spacing
    local rear_fwd = rear_fwd_0 - shell * 1.0 * spacing
    local rear_half_w = (apex_fwd - rear_fwd) / SQRT3

    emit_edge(apex_fwd, 0, rear_fwd, rear_half_w, r)
    emit_edge(rear_fwd, rear_half_w, rear_fwd, -rear_half_w, r)
    emit_edge(rear_fwd, -rear_half_w, apex_fwd, 0, r)
  end

  return spots
end




function triangle.get_preview_slots(spacing, dir)
  local all_spots = triangle.generate_layer_range({ x = 0, y = 0 }, spacing, 10, 0, 0, {
    dir = dir or { x = 0, y = -1 },
    is_preview = true,
  })
  local leader = all_spots[1] or { x = 0, y = 0 }
  local followers = {}
  for i = 2, #all_spots do
    table.insert(followers, all_spots[i])
  end
  return {
    leader = leader,
    followers = followers,
  }
end

return triangle
