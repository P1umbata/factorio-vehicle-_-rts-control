



local circle = {
  id = "circle",
  locale_key = "AD-GUI.formation-shape-circle",
  tooltip_key = "AD-GUI.formation-shape-circle-tt",
}










local function get_semicircle_plan(n_vehicles, spacing, max_layers)
  local L = math.max(1, math.min(n_vehicles, math.floor(max_layers)))
  if n_vehicles <= 1 then
    return 0, { 1 }, 0.0
  end

  local function arc_cap(R)
    if R <= spacing * 0.5 + 1e-9 then
      return 2
    end
    local ratio = math.min(1.0, spacing / (2.0 * R))
    return math.floor(math.pi / (2.0 * math.asin(ratio))) + 1
  end

  local lo = spacing * 0.5
  local hi = math.max(lo, (n_vehicles * spacing) / math.pi + spacing)
  for _ = 1, 32 do
    local mid = 0.5 * (lo + hi)
    local total = 0
    for r = 1, L do
      total = total + arc_cap(mid + (r - 1) * spacing)
    end
    if total >= n_vehicles then
      hi = mid
    else
      lo = mid
    end
  end

  local R1 = hi
  local caps = {}
  local alloc = {}
  for r = 1, L do
    caps[r] = arc_cap(R1 + (r - 1) * spacing)
    alloc[r] = 1
  end

  local rem = n_vehicles - L
  if rem > 0 then
    local extra_caps = {}
    local sum_extra = 0
    for r = 1, L do
      local ec = math.max(0, caps[r] - 1)
      extra_caps[r] = ec
      sum_extra = sum_extra + ec
    end
    if sum_extra > 0 then
      local raw_adds = {}
      local adds = {}
      local used = 0
      for r = 1, L do
        raw_adds[r] = rem * (extra_caps[r] / sum_extra)
        adds[r] = math.min(extra_caps[r], math.floor(raw_adds[r]))
        alloc[r] = alloc[r] + adds[r]
        used = used + adds[r]
      end
      local leftover = rem - used
      if leftover > 0 then
        local order = {}
        for r = 1, L do order[r] = r end
        table.sort(order, function(a, b)
          return (raw_adds[a] - adds[a]) > (raw_adds[b] - adds[b])
        end)
        for _, r in ipairs(order) do
          if leftover <= 0 then break end
          if alloc[r] < caps[r] then
            alloc[r] = alloc[r] + 1
            leftover = leftover - 1
          end
        end
      end
    end
  end

  return L, alloc, R1
end




function circle.get_default_layer_count(n_vehicles)
  if not (n_vehicles and n_vehicles >= 2) then return 1 end
  local full_rings = circle.get_base_ring_count(n_vehicles, nil)
  return math.max(2, math.min(math.ceil(n_vehicles / 2), full_rings + 2))
end




function circle.get_base_ring_count(n_vehicles, context)
  
  if n_vehicles <= 1 then return 0 end
  local max_layers = context and context.max_layers
  if max_layers and max_layers >= 1 then
    return math.max(1, math.min(n_vehicles, math.floor(max_layers)))
  end
  
  if n_vehicles <= 9 then return 1 end
  
  local rem = (n_vehicles >= 19) and (n_vehicles - 1) or n_vehicles
  local r = 1
  
  while rem > 0 do
    rem = rem - (r * 6)
    if rem > 0 then r = r + 1 end
  end
  return r
end











function circle.get_bounds(n_vehicles, spacing, context)
  
  local base_ring = circle.get_base_ring_count(n_vehicles, context)
  
  local initial_rings = base_ring + 2
  
  local max_expansion = base_ring + 30
  
  local est_max = initial_rings + 2
  
  local search_radius = est_max * spacing + 15.0
  local max_layers = context and context.max_layers
  if max_layers and max_layers >= 1 and n_vehicles >= 2 then
    local outer_r = circle.get_ring_radius(base_ring, n_vehicles, spacing, base_ring, context)
    search_radius = math.max(search_radius, outer_r + 4 * spacing + 15.0)
  end
  return {
    base_layer = base_ring,
    initial_layers = initial_rings,
    base_ring = base_ring,
    initial_rings = initial_rings,
    max_expansion = max_expansion,
    search_radius = search_radius,
  }
end













function circle.get_ring_radius(r, n_vehicles, spacing, base_ring, context)
  local ring_step = 1.0
  
  if n_vehicles == 1 then
    return r * ring_step
  end

  local max_layers = context and context.max_layers
  if max_layers and max_layers >= 1 then
    local _, _, R1 = get_semicircle_plan(n_vehicles, spacing, max_layers)
    return R1 + (r - 1) * spacing
  end
  
  if n_vehicles >= 2 and n_vehicles <= 9 then
    local single_radius = spacing / (2 * math.sin(math.pi / n_vehicles))
    return (r == 1) and single_radius or (single_radius + (r - 1) * ring_step)
  end

  
  base_ring = base_ring or circle.get_base_ring_count(n_vehicles, context)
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

  local max_layers = context and context.max_layers
  local is_semicircle = (max_layers and max_layers >= 1) and true or false
  local base_ring = circle.get_base_ring_count(n_vehicles, context)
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
    if n_vehicles == 1 or (not is_semicircle and n_vehicles >= 19) then
      table.insert(spots, { x = target.x, y = target.y, ring = 0, layer = 0 })
    end
  end

  local semi_L, semi_alloc, semi_R1
  if is_semicircle and n_vehicles >= 2 then
    semi_L, semi_alloc, semi_R1 = get_semicircle_plan(n_vehicles, spacing, max_layers)
  end

  
  local start_r = math.max(1, from_layer)
  for r = start_r, to_layer do
    if is_semicircle then
      local ring_radius = (n_vehicles == 1) and (r * spacing) or (semi_R1 + (r - 1) * spacing)
      local count_on_arc
      if n_vehicles >= 2 and r <= semi_L then
        count_on_arc = semi_alloc[r]
      else
        count_on_arc = math.max(2, math.floor((math.pi * ring_radius) / spacing) + 1)
      end

      local function add_arc_slot(offset_idx, step)
        local angle = base_angle + offset_idx * step
        table.insert(spots, {
          x = target.x + math.cos(angle) * ring_radius,
          y = target.y + math.sin(angle) * ring_radius,
          ring = r,
          layer = r,
        })
      end

      if count_on_arc <= 1 then
        add_arc_slot(0, 0)
      else
        local step = math.pi / (count_on_arc - 1)
        local half = math.floor(count_on_arc / 2)
        if (count_on_arc % 2) == 1 then
          add_arc_slot(0, step)
          for k = 1, half do
            add_arc_slot(k, step)
            add_arc_slot(-k, step)
          end
        else
          for k = 0, half - 1 do
            add_arc_slot(k + 0.5, step)
            add_arc_slot(-(k + 0.5), step)
          end
        end
      end
    elseif r == 1 and n_vehicles >= 2 and n_vehicles <= 9 then
      local single_radius = circle.get_ring_radius(1, n_vehicles, spacing, base_ring, context)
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
      local ring_radius = circle.get_ring_radius(r, n_vehicles, spacing, base_ring, context)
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
