




return function(common_path)

  local TWO_PI = 2.0 * math.pi
  local EPS = 1e-6

  local function mod2pi(theta)
    return theta % TWO_PI
  end

  local function clamp(val, lo, hi)
    if val < lo then return lo end
    if val > hi then return hi end
    return val
  end

  
  
  local DUBINS_SOLVERS = {
    function(alpha, beta, d) 
      local sa, ca = math.sin(alpha), math.cos(alpha)
      local sb, cb = math.sin(beta), math.cos(beta)
      local c_ab = math.cos(alpha - beta)
      local p_sq = 2.0 + d * d - 2.0 * c_ab + 2.0 * d * (sa - sb)
      if p_sq < 0.0 then return nil end
      local p = math.sqrt(p_sq)
      local tmp = math.atan2(cb - ca, d + sa - sb)
      local t = mod2pi(-alpha + tmp)
      local q = mod2pi(beta - tmp)
      return { t = t, p = p, q = q, types = { "L", "S", "L" } }
    end,

    function(alpha, beta, d) 
      local sa, ca = math.sin(alpha), math.cos(alpha)
      local sb, cb = math.sin(beta), math.cos(beta)
      local c_ab = math.cos(alpha - beta)
      local p_sq = 2.0 + d * d - 2.0 * c_ab + 2.0 * d * (sb - sa)
      if p_sq < 0.0 then return nil end
      local p = math.sqrt(p_sq)
      local tmp = math.atan2(ca - cb, d - sa + sb)
      local t = mod2pi(alpha - tmp)
      local q = mod2pi(-beta + tmp)
      return { t = t, p = p, q = q, types = { "R", "S", "R" } }
    end,

    function(alpha, beta, d) 
      local sa, ca = math.sin(alpha), math.cos(alpha)
      local sb, cb = math.sin(beta), math.cos(beta)
      local c_ab = math.cos(alpha - beta)
      local p_sq = -2.0 + d * d + 2.0 * c_ab + 2.0 * d * (sa + sb)
      if p_sq < 0.0 then return nil end
      local p = math.sqrt(p_sq)
      local tmp = math.atan2(-ca - cb, d + sa + sb) - math.atan2(-2.0, p)
      local t = mod2pi(-alpha + tmp)
      local q = mod2pi(-beta + tmp)
      return { t = t, p = p, q = q, types = { "L", "S", "R" } }
    end,

    function(alpha, beta, d) 
      local sa, ca = math.sin(alpha), math.cos(alpha)
      local sb, cb = math.sin(beta), math.cos(beta)
      local c_ab = math.cos(alpha - beta)
      local p_sq = -2.0 + d * d + 2.0 * c_ab - 2.0 * d * (sa + sb)
      if p_sq < 0.0 then return nil end
      local p = math.sqrt(p_sq)
      local tmp = math.atan2(ca + cb, d - sa - sb) - math.atan2(2.0, p)
      local t = mod2pi(alpha - tmp)
      local q = mod2pi(beta - tmp)
      return { t = t, p = p, q = q, types = { "R", "S", "L" } }
    end,

    function(alpha, beta, d) 
      local sa, ca = math.sin(alpha), math.cos(alpha)
      local sb, cb = math.sin(beta), math.cos(beta)
      local c_ab = math.cos(alpha - beta)
      local tmp = (6.0 - d * d + 2.0 * c_ab + 2.0 * d * (sa - sb)) / 8.0
      if math.abs(tmp) > 1.0 then return nil end
      local p = mod2pi(TWO_PI - math.acos(clamp(tmp, -1.0, 1.0)))
      local t = mod2pi(alpha - math.atan2(ca - cb, d - sa + sb) + p * 0.5)
      local q = mod2pi(alpha - beta - t + p)
      return { t = t, p = p, q = q, types = { "R", "L", "R" } }
    end,

    function(alpha, beta, d) 
      local sa, ca = math.sin(alpha), math.cos(alpha)
      local sb, cb = math.sin(beta), math.cos(beta)
      local c_ab = math.cos(alpha - beta)
      local tmp = (6.0 - d * d + 2.0 * c_ab + 2.0 * d * (sb - sa)) / 8.0
      if math.abs(tmp) > 1.0 then return nil end
      local p = mod2pi(TWO_PI - math.acos(clamp(tmp, -1.0, 1.0)))
      local t = mod2pi(-alpha - math.atan2(ca - cb, d + sa - sb) + p * 0.5)
      local q = mod2pi(beta - alpha - t + p)
      return { t = t, p = p, q = q, types = { "L", "R", "L" } }
    end,
  }

  
  local function advance_dubins_segment(v, x, y, theta, seg_type, R)
    if seg_type == "L" then
      local next_theta = theta + v
      return x + R * (math.sin(next_theta) - math.sin(theta)),
             y + R * (-math.cos(next_theta) + math.cos(theta)),
             next_theta
    elseif seg_type == "R" then
      local next_theta = theta - v
      return x + R * (-math.sin(next_theta) + math.sin(theta)),
             y + R * (math.cos(next_theta) - math.cos(theta)),
             next_theta
    else
      local dist = v * R
      return x + dist * math.cos(theta),
             y + dist * math.sin(theta),
             theta
    end
  end

  
  local function resolve_flyover_end_angle(start_pos, start_angle, end_pos, R)
    local dx = end_pos.x - start_pos.x
    local dy = end_pos.y - start_pos.y
    local direct_ang = ((dx * dx + dy * dy) > EPS) and math.atan2(dy, dx) or start_angle

    local sin_s = math.sin(start_angle)
    local cos_s = math.cos(start_angle)
    local best_ang = nil
    local best_len = math.huge

    local candidates = {
      { cx = start_pos.x - R * sin_s, cy = start_pos.y + R * cos_s, sign = 1.0 },  
      { cx = start_pos.x + R * sin_s, cy = start_pos.y - R * cos_s, sign = -1.0 }, 
    }

    for _, c in ipairs(candidates) do
      local cdx = end_pos.x - c.cx
      local cdy = end_pos.y - c.cy
      local dc = math.sqrt(cdx * cdx + cdy * cdy)
      if dc >= R then
        local psi = math.atan2(cdy, cdx)
        local cand_ang = psi + c.sign * math.asin(clamp(R / dc, -1.0, 1.0))
        local len = common_path.measure_dubins_length(start_pos, start_angle, end_pos, cand_ang, R)
        if len < best_len then
          best_len = len
          best_ang = cand_ang
        end
      end
    end

    return best_ang or direct_ang
  end

  
  local function solve_best_dubins(start_pos, start_angle, end_pos, end_angle, turn_radius)
    local dx = end_pos.x - start_pos.x
    local dy = end_pos.y - start_pos.y
    local dist = math.sqrt(dx * dx + dy * dy)
    local R = math.max(1.0, turn_radius or 10.0)

    if end_angle == nil then
      if dist < 0.5 then
        return nil, R, dist, true
      end
      end_angle = resolve_flyover_end_angle(start_pos, start_angle, end_pos, R)
    end

    local angle_diff = math.abs((end_angle - start_angle + math.pi) % TWO_PI - math.pi)
    if dist < 0.5 and angle_diff < 0.05 then
      return nil, R, dist, true
    end

    local phi = (dist > EPS) and math.atan2(dy, dx) or start_angle
    local alpha = mod2pi(start_angle - phi)
    local beta = mod2pi(end_angle - phi)
    local d = dist / R

    local best = nil
    local best_len = math.huge
    for _, solver in ipairs(DUBINS_SOLVERS) do
      local cand = solver(alpha, beta, d)
      if cand then
        local len = cand.t + cand.p + cand.q
        if len < best_len then
          best_len = len
          best = cand
        end
      end
    end

    return best, R, dist, false
  end

  
  
  
  
  common_path.measure_dubins_length = function(start_pos, start_angle, end_pos, end_angle, turn_radius)
    if not (start_pos and start_pos.x and start_pos.y and end_pos and end_pos.x and end_pos.y) then
      return math.huge
    end
    local best, R, dist, is_trivial = solve_best_dubins(start_pos, start_angle, end_pos, end_angle, turn_radius)
    if is_trivial then
      return dist
    end
    if not best then
      return dist
    end
    return (best.t + best.p + best.q) * R
  end

  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  common_path.generate_dubins_path = function(start_pos, start_angle, end_pos, end_angle, turn_radius, arc_step, straight_step)
    if not (start_pos and start_pos.x and start_pos.y and end_pos and end_pos.x and end_pos.y) then
      return {}
    end

    local a_step = math.max(3.0, arc_step or 8.0)
    local s_step = math.max(5.0, straight_step or 25.0)
    local best, R, _, is_trivial = solve_best_dubins(start_pos, start_angle, end_pos, end_angle, turn_radius)

    if is_trivial or not best then
      return {
        { position = { x = start_pos.x, y = start_pos.y } },
        { position = { x = end_pos.x, y = end_pos.y } },
      }
    end

    local result = {
      { position = { x = start_pos.x, y = start_pos.y } }
    }

    local seg_norms = { best.t, best.p, best.q }
    local cx, cy, ctheta = start_pos.x, start_pos.y, start_angle
    local end_is_arc = (best.types[3] ~= "S") and ((best.q * R) > 0.25)

    for idx = 1, 3 do
      local norm_len = seg_norms[idx]
      local seg_type = best.types[idx]
      local phys_len = norm_len * R
      local is_arc = (seg_type ~= "S")

      if phys_len > 0.25 then
        local step = is_arc and a_step or s_step
        local n_sub = math.max(1, math.ceil(phys_len / step))
        local dv = norm_len / n_sub
        for sub = 1, n_sub do
          local nx, ny, ntheta = advance_dubins_segment(dv, cx, cy, ctheta, seg_type, R)
          cx, cy, ctheta = nx, ny, ntheta
          local last_pt = result[#result].position
          local ddx = cx - last_pt.x
          local ddy = cy - last_pt.y
          if (ddx * ddx + ddy * ddy) >= 1.0 then
            local node = { position = { x = cx, y = cy } }
            if is_arc then
              node.is_dubins_arc = true
              node.arc_radius = R
            end
            table.insert(result, node)
          end
        end
      end
    end

    
    local end_node = { position = { x = end_pos.x, y = end_pos.y } }
    if end_is_arc then
      end_node.is_dubins_arc = true
      end_node.arc_radius = R
    end
    if #result > 1 then
      local last_pt = result[#result].position
      local edx = end_pos.x - last_pt.x
      local edy = end_pos.y - last_pt.y
      if (edx * edx + edy * edy) < 1.0 then
        result[#result] = end_node
      else
        table.insert(result, end_node)
      end
    else
      table.insert(result, end_node)
    end

    return result
  end

end
