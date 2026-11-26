


local AuraGeometry = {}














function AuraGeometry.get_obb(pos, width, height, orientation, extra_margin)
  
  extra_margin = extra_margin or 0.5
  
  local hw = (width / 2.0) + extra_margin
  
  local hh = (height / 2.0) + extra_margin

  
  local angle = (orientation or 0) * 2 * math.pi
  
  local cos_a = math.cos(angle)
  
  local sin_a = math.sin(angle)

  
  local corners_local = {
    {x = -hw, y = -hh},
    {x =  hw, y = -hh},
    {x =  hw, y =  hh},
    {x = -hw, y =  hh}
  }

  
  local corners_world = {}
  
  for i = 1, 4 do
    local lc = corners_local[i]
    corners_world[i] = {
      x = pos.x + (lc.x * cos_a - lc.y * sin_a),
      y = pos.y + (lc.x * sin_a + lc.y * cos_a)
    }
  end

  
  local axes = {
    {x =  cos_a, y = sin_a},
    {x = -sin_a, y = cos_a}
  }

  
  return {
    center = pos,
    corners = corners_world,
    axes = axes,
    hw = hw,
    hh = hh
  }
end













function AuraGeometry.check_obb_intersection(obb_a, obb_b)
  
  local axes = {
    obb_a.axes[1], obb_a.axes[2],
    obb_b.axes[1], obb_b.axes[2]
  }

  
  local min_overlap = 99999.0
  
  local push_axis = nil

  
  for _, axis in ipairs(axes) do
    
    local min_a, max_a = 99999.0, -99999.0
    
    for _, c in ipairs(obb_a.corners) do
      local proj = c.x * axis.x + c.y * axis.y
      if proj < min_a then min_a = proj end
      if proj > max_a then max_a = proj end
    end

    
    local min_b, max_b = 99999.0, -99999.0
    
    for _, c in ipairs(obb_b.corners) do
      local proj = c.x * axis.x + c.y * axis.y
      if proj < min_b then min_b = proj end
      if proj > max_b then max_b = proj end
    end

    
    local overlap = math.min(max_a, max_b) - math.max(min_a, min_b)
    
    if overlap <= 0 then
      return false, 0.0, nil
    end

    
    if overlap < min_overlap then
      min_overlap = overlap
      
      local d_cx = obb_b.center.x - obb_a.center.x
      local d_cy = obb_b.center.y - obb_a.center.y
      
      local dir_dot = d_cx * axis.x + d_cy * axis.y
      
      if dir_dot < 0 then
        push_axis = {x = -axis.x, y = -axis.y}
      else
        push_axis = {x = axis.x, y = axis.y}
      end
    end
  end

  
  return true, min_overlap, push_axis
end

return AuraGeometry
