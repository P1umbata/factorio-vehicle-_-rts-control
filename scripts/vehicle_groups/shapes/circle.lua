



local circle = {
  id = "circle",
  locale_key = "AD-GUI.formation-shape-circle",
  tooltip_key = "AD-GUI.formation-shape-circle-tt",
}










function circle.get_base_ring_count(n_vehicles)
  
  if n_vehicles <= 1 then return 0 end
  
  if n_vehicles <= 9 then return 1 end
  
  local rem = (n_vehicles >= 19) and (n_vehicles - 1) or n_vehicles
  local r = 1
  
  while rem > 0 do
    rem = rem - (r * 6)
    if rem > 0 then r = r + 1 end
  end
  return r
end











function circle.get_bounds(n_vehicles, spacing)
  
  local base_ring = circle.get_base_ring_count(n_vehicles)
  
  local initial_rings = base_ring + 2
  
  local max_expansion = base_ring + 30
  
  local est_max = initial_rings + 2
  
  local search_radius = est_max * spacing + 15.0
  return {
    base_layer = base_ring,
    initial_layers = initial_rings,
    base_ring = base_ring,
    initial_rings = initial_rings,
    max_expansion = max_expansion,
    search_radius = search_radius,
  }
end













function circle.get_ring_radius(r, n_vehicles, spacing, base_ring)
  local ring_step = 1.0
  
  if n_vehicles == 1 then
    return r * ring_step
  end
  
  if n_vehicles >= 2 and n_vehicles <= 9 then
    local single_radius = spacing / (2 * math.sin(math.pi / n_vehicles))
    return (r == 1) and single_radius or (single_radius + (r - 1) * ring_step)
  end

  
  base_ring = base_ring or circle.get_base_ring_count(n_vehicles)
  local base_count = base_ring * 6
  
  local min_radius_for_base = (base_count * spacing) / (2 * math.pi)
  local max_base_radius = math.max(base_ring * spacing, min_radius_for_base)
  if r <= base_ring then
    local count_on_ring = r * 6
    local min_radius_for_count = (count_on_ring * spacing) / (2 * math.pi)
    local base_ring_radius = r * spacing
    return math.max(base_ring_radius, min_radius_for_count)
  else
    
    return max_base_radius + (r - base_ring) * ring_step
  end
end















function circle.generate_layer_range(target, spacing, n_vehicles, from_layer, to_layer, context)
  local spots = {}
  
  if not (target and spacing and n_vehicles and n_vehicles >= 1) then
    return spots
  end

  local base_ring = circle.get_base_ring_count(n_vehicles)
  local rem_on_base = (n_vehicles >= 19) and (n_vehicles - 1) or n_vehicles
  for rr = 1, base_ring - 1 do
    rem_on_base = rem_on_base - (rr * 6)
  end

  local dir = context and context.dir
  local base_angle = 0
  if dir and dir.x and dir.y and (dir.x ~= 0 or dir.y ~= 0) then
    base_angle = math.atan2(dir.y, dir.x)
  end

  
  if from_layer == 0 then
    if n_vehicles == 1 or n_vehicles >= 19 then
      table.insert(spots, { x = target.x, y = target.y, ring = 0, layer = 0 })
    end
  end

  
  local start_r = math.max(1, from_layer)
  for r = start_r, to_layer do
    
    if r == 1 and n_vehicles >= 2 and n_vehicles <= 9 then
      local single_radius = circle.get_ring_radius(1, n_vehicles, spacing, base_ring)
      for i = 0, n_vehicles - 1 do
        
        local angle = base_angle + (i / n_vehicles) * 2 * math.pi
        table.insert(spots, {
          x = target.x + math.cos(angle) * single_radius,
          y = target.y + math.sin(angle) * single_radius,
          ring = 1,
          layer = 1,
        })
      end
    else
      
      local count_on_ring = r * 6
      local ring_radius = circle.get_ring_radius(r, n_vehicles, spacing, base_ring)
      local step = (2 * math.pi) / count_on_ring
      local half = math.floor(count_on_ring / 2)
      local use_half_shift = (r == base_ring and rem_on_base > 0 and rem_on_base < count_on_ring and (rem_on_base % 2) == 0)

      local function add_ring_slot(offset_idx)
        local angle = base_angle + offset_idx * step
        table.insert(spots, {
          x = target.x + math.cos(angle) * ring_radius,
          y = target.y + math.sin(angle) * ring_radius,
          ring = r,
          layer = r,
        })
      end

      if use_half_shift then
        for k = 0, half - 1 do
          add_ring_slot(k + 0.5)
          add_ring_slot(-(k + 0.5))
        end
      else
        add_ring_slot(0)
        for k = 1, half - 1 do
          add_ring_slot(k)
          add_ring_slot(-k)
        end
        add_ring_slot(half)
      end
    end
  end

  return spots
end











function circle.get_preview_slots(spacing, dir)
  local followers = circle.generate_layer_range({ x = 0, y = 0 }, spacing, 10, 1, 2, {
    dir = dir or { x = 0, y = -1 },
    is_preview = true,
  })
  return {
    leader = { x = 0, y = 0 },
    followers = followers,
  }
end

return circle
