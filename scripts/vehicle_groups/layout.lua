


local Layout = {}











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
        local m = AD_vehicle.master_get_vehicle_metrics(v)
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

  
  local mult = (options and options.mult) or (settings.global["autodrive-formation-spacing-mult"] and settings.global["autodrive-formation-spacing-mult"].value) or 1.0
  
  local pad = (options and options.pad) or (settings.global["autodrive-formation-spacing-padding"] and settings.global["autodrive-formation-spacing-padding"].value) or 2.0
  
  local spacing = math.max(max_vehicle_size + 0.4, max_vehicle_size * (1.0 + mult) + pad)

  
  local start_center_x, start_center_y = 0.0, 0.0
  for _, sv in ipairs(sorted_vehicles) do
    if sv.vehicle and sv.vehicle.valid then
      start_center_x = start_center_x + sv.vehicle.position.x
      start_center_y = start_center_y + sv.vehicle.position.y
    end
  end
  start_center_x = start_center_x / #sorted_vehicles
  start_center_y = start_center_y / #sorted_vehicles

  
  local dir_x = target.x - start_center_x
  local dir_y = target.y - start_center_y
  local dir_len = math.sqrt(dir_x * dir_x + dir_y * dir_y)
  
  local unit_dir_x = (dir_len > 0.1) and (dir_x / dir_len) or 1.0
  local unit_dir_y = (dir_len > 0.1) and (dir_y / dir_len) or 0.0

  
  return {
    sorted_vehicles = sorted_vehicles,
    spacing = spacing,
    max_vehicle_size = max_vehicle_size,
    start_center = { x = start_center_x, y = start_center_y },
    unit_dir = { x = unit_dir_x, y = unit_dir_y }
  }
end










function Layout.get_base_ring_count(n_vehicles)
  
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











function Layout.get_search_bounds(n_vehicles, spacing)
  
  local base_ring = Layout.get_base_ring_count(n_vehicles)
  
  local initial_rings = base_ring + 2
  
  local max_expansion = base_ring + 30
  
  local est_max = initial_rings + 2
  
  local search_radius = est_max * spacing + 15.0
  return {
    base_ring = base_ring,
    initial_rings = initial_rings,
    max_expansion = max_expansion,
    search_radius = search_radius
  }
end













function Layout.get_ring_radius(r, n_vehicles, spacing, base_ring)
  local ring_step = 1.0
  
  if n_vehicles == 1 then
    return r * ring_step
  end
  
  if n_vehicles >= 2 and n_vehicles <= 9 then
    local single_radius = spacing / (2 * math.sin(math.pi / n_vehicles))
    return (r == 1) and single_radius or (single_radius + (r - 1) * ring_step)
  end

  
  base_ring = base_ring or Layout.get_base_ring_count(n_vehicles)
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














function Layout.generate_ring_range(target, spacing, n_vehicles, from_ring, to_ring)
  local spots = {}
  
  if not (target and spacing and n_vehicles and n_vehicles >= 1) then
    return spots
  end

  local base_ring = Layout.get_base_ring_count(n_vehicles)

  
  if from_ring == 0 then
    if n_vehicles == 1 or n_vehicles >= 19 then
      table.insert(spots, { x = target.x, y = target.y, ring = 0 })
    end
  end

  
  local start_r = math.max(1, from_ring)
  for r = start_r, to_ring do
    
    if r == 1 and n_vehicles >= 2 and n_vehicles <= 9 then
      local single_radius = Layout.get_ring_radius(1, n_vehicles, spacing, base_ring)
      for i = 0, n_vehicles - 1 do
        
        local angle = (i / n_vehicles) * 2 * math.pi
        table.insert(spots, {
          x = target.x + math.cos(angle) * single_radius,
          y = target.y + math.sin(angle) * single_radius,
          ring = 1
        })
      end
    else
      
      local count_on_ring = r * 6
      local ring_radius = Layout.get_ring_radius(r, n_vehicles, spacing, base_ring)
      for s_idx = 0, count_on_ring - 1 do
        
        local angle = (s_idx / count_on_ring) * 2 * math.pi
        table.insert(spots, {
          x = target.x + math.cos(angle) * ring_radius,
          y = target.y + math.sin(angle) * ring_radius,
          ring = r
        })
      end
    end
  end

  return spots
end

return Layout
