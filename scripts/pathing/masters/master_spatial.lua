



return function(common_path)

  local function orientation(p, q, r)
    local val = (q.y - p.y) * (r.x - q.x) - (q.x - p.x) * (r.y - q.y)
    if math.abs(val) < 1e-7 then return 0 end
    return (val > 0) and 1 or 2
  end

  local function on_segment(p, q, r)
    return (q.x <= math.max(p.x, r.x) and q.x >= math.min(p.x, r.x) and
            q.y <= math.max(p.y, r.y) and q.y >= math.min(p.y, r.y))
  end

  local function dist_sq(a, b)
    local dx = a.x - b.x
    local dy = a.y - b.y
    return dx * dx + dy * dy
  end

  
  
  
  common_path.master_segments_intersect = function(p1, q1, p2, q2)
    if not (p1 and q1 and p2 and q2) then return false end

    local min_x1 = (p1.x < q1.x) and p1.x or q1.x
    local max_x1 = (p1.x > q1.x) and p1.x or q1.x
    local min_y1 = (p1.y < q1.y) and p1.y or q1.y
    local max_y1 = (p1.y > q1.y) and p1.y or q1.y

    local min_x2 = (p2.x < q2.x) and p2.x or q2.x
    local max_x2 = (p2.x > q2.x) and p2.x or q2.x
    local min_y2 = (p2.y < q2.y) and p2.y or q2.y
    local max_y2 = (p2.y > q2.y) and p2.y or q2.y

    if (min_x1 > max_x2) or (max_x1 < min_x2) or (min_y1 > max_y2) or (max_y1 < min_y2) then
      return false
    end

    local o1 = orientation(p1, q1, p2)
    local o2 = orientation(p1, q1, q2)
    local o3 = orientation(p2, q2, p1)
    local o4 = orientation(p2, q2, q1)

    if o1 ~= o2 and o3 ~= o4 then return true end

    if o1 == 0 and on_segment(p1, p2, q1) then return true end
    if o2 == 0 and on_segment(p1, q2, q1) then return true end
    if o3 == 0 and on_segment(p2, p1, q2) then return true end
    if o4 == 0 and on_segment(p2, q1, q2) then return true end

    return false
  end

  
  
  
  
  
  common_path.master_2opt_uncross = function(items, options)
    if not (items and #items > 1) then
      return items
    end

    options = options or {}
    local get_pos = options.get_pos or function(item)
      return (item.sv and item.sv.vehicle and item.sv.vehicle.valid and item.sv.vehicle.position)
          or (item.entity and item.entity.valid and item.entity.position)
          or item.position
    end

    local get_goal = options.get_goal or function(item)
      return item.assigned_goal or item.goal or item.slot
    end

    local set_goal = options.set_goal or function(item, new_goal)
      item.assigned_goal = new_goal
      if item.sv then
        item.sv.assigned_slot = new_goal
      end
      if item.slot ~= nil then
        item.slot = new_goal
      end
    end

    local max_dist_sq = options.max_dist_sq or 2500 
    local max_iter = options.max_iter or 30
    local blocked_segments = options.blocked_segments

    local function count_blocked(p, g)
      if not (blocked_segments and #blocked_segments > 0) then return 0 end
      local count = 0
      for _, seg in ipairs(blocked_segments) do
        if seg.p1 and seg.p2 and common_path.master_segments_intersect(p, g, seg.p1, seg.p2) then
          count = count + 1
        end
      end
      return count
    end

    local valid_items = {}
    for _, item in ipairs(items) do
      if get_pos(item) and get_goal(item) then
        table.insert(valid_items, item)
      end
    end
    items = valid_items

    local n = #items
    if n <= 1 then
      return items
    end

    local changed = true
    local iter = 0

    while changed and iter < max_iter do
      changed = false
      iter = iter + 1
      for i = 1, n - 1 do
        local p1 = get_pos(items[i])
        local g1 = get_goal(items[i])

        for j = i + 1, n do
          local p2 = get_pos(items[j])
          local g2 = get_goal(items[j])

          if p1 and g1 and p2 and g2 then
            local d_start = dist_sq(p1, p2)
            if d_start < max_dist_sq then
              local blocked_cur = 0
              local blocked_swap = 0
              if blocked_segments and #blocked_segments > 0 then
                blocked_cur = count_blocked(p1, g1) + count_blocked(p2, g2)
                blocked_swap = count_blocked(p1, g2) + count_blocked(p2, g1)
              end

              local should_swap = false
              if blocked_swap < blocked_cur then
                
                should_swap = true
              elseif blocked_swap > blocked_cur then
                
                should_swap = false
              else
                
                local is_crossing = common_path.master_segments_intersect(p1, g1, p2, g2)
                local cost_cur = dist_sq(p1, g1) + dist_sq(p2, g2)
                local cost_swap = dist_sq(p1, g2) + dist_sq(p2, g1)
                if is_crossing or (cost_swap < cost_cur - 1e-4) then
                  should_swap = true
                end
              end

              if should_swap then
                set_goal(items[i], g2)
                set_goal(items[j], g1)
                changed = true
                g1 = g2
              end
            end
          end
        end
      end
    end

    return items
  end

end

