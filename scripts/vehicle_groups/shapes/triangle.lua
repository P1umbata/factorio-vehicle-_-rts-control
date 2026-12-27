



local helpers = require("scripts.vehicle_groups.shapes.helpers")

local triangle = {
  id = "triangle",
  locale_key = "AD-GUI.formation-shape-triangle",
  tooltip_key = "AD-GUI.formation-shape-triangle-tt",
}




local function get_triangle_dims(n_vehicles, max_layers)
  local rows = 1
  local cap = 1
  local layer_limit = (max_layers and max_layers >= 1) and math.floor(max_layers) or nil
  while cap < n_vehicles do
    rows = rows + 1
    local row_cap = layer_limit and math.min(rows, 2 * layer_limit) or rows
    cap = cap + row_cap
  end
  local core_half = math.max(1, math.ceil(rows / 2))
  return rows, core_half
end




function triangle.get_default_layer_count(n_vehicles)
  if not (n_vehicles and n_vehicles >= 1) then return 1 end
  local full_rows = get_triangle_dims(n_vehicles, nil)
  return math.max(1, math.ceil(full_rows / 2))
end




function triangle.get_bounds(n_vehicles, spacing, context)
  local max_layers = context and context.max_layers
  local _, core_half = get_triangle_dims(n_vehicles, max_layers)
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

  local max_layers = context and context.max_layers
  local layer_limit = (max_layers and max_layers >= 1) and math.floor(max_layers) or nil
  local ux, uy, rx, ry = helpers.resolve_axes(context)
  local rows, core_half = get_triangle_dims(n_vehicles, layer_limit)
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
        local full_row_cap = r + 1
        local row_cap = (r == 0) and 1 or (layer_limit and math.min(full_row_cap, 2 * layer_limit) or full_row_cap)
        local row_count = math.min(row_cap, remaining)
        remaining = remaining - row_count
        local fwd_off = (row_center - r) * row_step
        local full_center = r * 0.5

        if row_count == full_row_cap then
          for c = 0, r do
            add_spot(fwd_off, (c - full_center) * spacing, 0)
          end
        elseif layer_limit then
          local outer_order = {}
          local left_c = 0
          local right_c = r
          while left_c <= right_c do
            table.insert(outer_order, left_c)
            if right_c > left_c then
              table.insert(outer_order, right_c)
            end
            left_c = left_c + 1
            right_c = right_c - 1
          end
          local chosen = {}
          for k = 1, row_count do
            table.insert(chosen, outer_order[k])
          end
          table.sort(chosen)
          for _, c in ipairs(chosen) do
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

  local is_open_wedge = layer_limit and (layer_limit < triangle.get_default_layer_count(n_vehicles))
  local start_r = math.max(core_half + 1, from_layer)
  for r = start_r, to_layer do
    local shell = r - core_half
    local apex_fwd = apex_fwd_0 + shell * 2.0 * spacing
    local rear_fwd = rear_fwd_0 - shell * 1.0 * spacing
    local rear_half_w = (apex_fwd - rear_fwd) / SQRT3

    emit_edge(apex_fwd, 0, rear_fwd, rear_half_w, r)
    if not is_open_wedge then
      emit_edge(rear_fwd, rear_half_w, rear_fwd, -rear_half_w, r)
    end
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
