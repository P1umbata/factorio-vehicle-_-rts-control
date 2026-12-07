local thought_sensor = {}


local COLORS = {
  no_path   = {r = 0.95, g = 0.15, b = 0.15}, 
  stuck     = {r = 0.95, g = 0.55, b = 0.05}, 
  queue     = {r = 0.70, g = 0.25, b = 0.95}, 
  patrol    = {r = 0.75, g = 0.25, b = 0.95}, 
  repath    = {r = 0.20, g = 0.90, b = 0.30}, 
  driving   = {r = 0.15, g = 0.45, b = 0.95}, 
  idle      = {r = 0.15, g = 0.75, b = 0.90}, 
}


local PRIORITIES = {
  stuck     = 100, 
  no_path   = 80,  
  repath    = 60,  
  queue     = 50,  
  patrol    = 40,  
  driving   = 30,  
  idle      = 10,  
}

thought_sensor.COLORS = COLORS
thought_sensor.PRIORITIES = PRIORITIES


thought_sensor.request_state = function(state, new_status, ttl_ticks, priority_override)
  if not state then return false end
  local prio = priority_override or (PRIORITIES[new_status] or 10)
  local cur_prio = (state.thought_status and PRIORITIES[state.thought_status]) or 0

  
  if state.thought_status_expire and game.tick >= state.thought_status_expire then
    state.thought_status = nil
    cur_prio = 0
  end

  if prio >= cur_prio or not state.thought_status then
    state.thought_status = new_status
    state.thought_status_expire = ttl_ticks and (game.tick + ttl_ticks) or nil
    return true
  end
  return false
end


thought_sensor.clear_state = function(state, status)
  if not state then return end
  if not status or state.thought_status == status then
    state.thought_status = nil
    state.thought_status_expire = nil
  end
end


local function get_vehicle_thought_state(state, vehicle)
  if state then
    
    if state.thought_status then
      if not state.thought_status_expire or game.tick < state.thought_status_expire then
        local col = COLORS[state.thought_status]
        if col then return col, state.thought_status end
      else
        state.thought_status = nil
        state.thought_status_expire = nil
      end
    end

    
    
    if (state.no_path_until and game.tick < state.no_path_until and not state.rescue_target) or
       ((state.failed_path_count or 0) >= 3 and not state.path and not state.rescue_target) then
      return COLORS.no_path, "no_path"
    end

    
    local gdata_queue = state.launch_group_id and mod.group_launches and mod.group_launches[state.launch_group_id]
    local is_in_launch_queue = gdata_queue and ((state.launch_group_index or 1) > (gdata_queue.current_index or 1))
    local is_convoy_waiting = (state.drive_mode == "convoy" and (state.convoy_status == "waiting_master_path" or state.convoy_status == "waiting_launch_turn" or state.convoy_status == "waiting_departure"))
    if (state.initial_departure_delay and game.tick < state.initial_departure_delay) or is_in_launch_queue or is_convoy_waiting then
      return COLORS.queue, "queue"
    end

    
    if state.path_request or state.is_awaiting_engine_path or state.is_awaiting_extension_path or state.repath_after_tick or state.is_awaiting_queue or (state.status == "waiting_path") then
      return COLORS.repath, "repath"
    end

    
    if state.is_patrol and state.path and #state.path > 0 then
      return COLORS.patrol, "patrol"
    end

    
    if state.path and #state.path > 0 and state.departed then
      return COLORS.driving, "driving"
    end
  end

  
  return COLORS.idle, "idle"
end

local VISUAL_KEY_MAP = {
  ["autodrive-visual-show-status-ring"] = "show_status_ring",
  ["visual_show_status_ring"] = "show_status_ring",
  ["autodrive-visual-show-scanner-safe"] = "show_scanner_safe",
  ["visual_show_scanner_safe"] = "show_scanner_safe",
  ["autodrive-visual-show-scanner-blocked"] = "show_scanner_blocked",
  ["visual_show_scanner_blocked"] = "show_scanner_blocked",
  ["autodrive-visual-show-scanner-target"] = "show_scanner_target",
  ["visual_show_scanner_target"] = "show_scanner_target",
  ["autodrive-visual-scanner-safe-color"] = "visual_scanner_safe_color",
  ["autodrive-visual-scanner-blocked-color"] = "visual_scanner_blocked_color",
  ["autodrive-visual-scanner-target-color"] = "visual_scanner_target_color",
}


local function get_visual_setting(key, fallback, player)
  if AD and AD.settings_data then
    local clean_key = VISUAL_KEY_MAP[key] or key
    return AD.settings_data.get_visual(clean_key, player, fallback)
  end
  if mod and mod.settings and mod.settings[key] ~= nil then
    return mod.settings[key]
  end
  return fallback
end


local CORNER_CONFIG = {
  padding = 0.25,          
  arm_ratio = 0.25,        
  min_arm = 0.35,          
  max_arm = 0.85,          
  width = 2.0,             
  draw_on_ground = true,   
}
thought_sensor.CORNER_CONFIG = CORNER_CONFIG

local CORNER_KEYS = {"tl", "tr", "bl", "br"}


local function destroy_corners(corners)
  if not corners then return nil end
  for _, k in ipairs(CORNER_KEYS) do
    local pair = corners[k]
    if pair then
      if pair.h and pair.h.valid then pair.h.destroy() end
      if pair.v and pair.v.valid then pair.v.destroy() end
    end
  end
  return nil
end
thought_sensor.destroy_corners = destroy_corners


local function destroy_thought_renderings(state)
  if not state then return end
  if state.thought_circle and state.thought_circle.valid then
    state.thought_circle.destroy()
    state.thought_circle = nil
  end
  if state.thought_corners then
    state.thought_corners = destroy_corners(state.thought_corners)
  end
  state.last_thought_status = nil
end
thought_sensor.destroy_thought = destroy_thought_renderings


local function are_corners_valid(corners)
  if not corners then return false end
  for _, k in ipairs(CORNER_KEYS) do
    local pair = corners[k]
    if not (pair and pair.h and pair.h.valid and pair.v and pair.v.valid) then
      return false
    end
  end
  return true
end


local function update_corner_colors(corners, colors)
  for _, k in ipairs(CORNER_KEYS) do
    local pair = corners[k]
    if pair then
      local col = colors[k] or colors.default
      if col then
        if pair.h and pair.h.valid then pair.h.color = col end
        if pair.v and pair.v.valid then pair.v.color = col end
      end
    end
  end
end


local function rotate_offset(pt, theta, sin_t, cos_t)
  if not theta or theta == 0 then return pt end
  sin_t = sin_t or math.sin(theta)
  cos_t = cos_t or math.cos(theta)
  return {
    x = pt.x * cos_t - pt.y * sin_t,
    y = pt.x * sin_t + pt.y * cos_t
  }
end


local function calculate_corner_offsets(vehicle, cfg, orientation)
  cfg = cfg or CORNER_CONFIG
  local proto = vehicle and vehicle.prototype
  local box = (proto and proto.selection_box) or (proto and proto.collision_box)
  local min_x = box and box.left_top.x or -1.0
  local max_x = box and box.right_bottom.x or 1.0
  local min_y = box and box.left_top.y or -1.4
  local max_y = box and box.right_bottom.y or 1.4

  local pad = cfg.padding or 0.25
  local x1 = min_x - pad
  local x2 = max_x + pad
  local y1 = min_y - pad
  local y2 = max_y + pad

  local w = x2 - x1
  local h = y2 - y1
  local arm_x = math.max(cfg.min_arm or 0.35, math.min(cfg.max_arm or 0.85, w * (cfg.arm_ratio or 0.25)))
  local arm_y = math.max(cfg.min_arm or 0.35, math.min(cfg.max_arm or 0.85, h * (cfg.arm_ratio or 0.25)))

  local raw = {
    tl = {
      h = { from = {x = x1, y = y1}, to = {x = x1 + arm_x, y = y1} },
      v = { from = {x = x1, y = y1}, to = {x = x1, y = y1 + arm_y} }
    },
    tr = {
      h = { from = {x = x2, y = y1}, to = {x = x2 - arm_x, y = y1} },
      v = { from = {x = x2, y = y1}, to = {x = x2, y = y1 + arm_y} }
    },
    bl = {
      h = { from = {x = x1, y = y2}, to = {x = x1 + arm_x, y = y2} },
      v = { from = {x = x1, y = y2}, to = {x = x1, y = y2 - arm_y} }
    },
    br = {
      h = { from = {x = x2, y = y2}, to = {x = x2 - arm_x, y = y2} },
      v = { from = {x = x2, y = y2}, to = {x = x2, y = y2 - arm_y} }
    }
  }

  orientation = orientation or (vehicle and vehicle.orientation)
  if not orientation or orientation == 0 then
    return raw
  end

  local theta = orientation * 2 * math.pi
  local sin_t = math.sin(theta)
  local cos_t = math.cos(theta)

  local res = {}
  for k, p in pairs(raw) do
    res[k] = {
      h = {
        from = rotate_offset(p.h.from, theta, sin_t, cos_t),
        to = rotate_offset(p.h.to, theta, sin_t, cos_t)
      },
      v = {
        from = rotate_offset(p.v.from, theta, sin_t, cos_t),
        to = rotate_offset(p.v.to, theta, sin_t, cos_t)
      }
    }
  end
  return res
end


local function draw_corner_line(vehicle, from_pos, to_pos, color, width, draw_on_ground, players)
  local players_param = nil
  if players then
    players_param = (type(players) == "table" and not players.object_name) and players or { players }
  end
  return rendering.draw_line({
    color = color,
    width = width or 2.0,
    from = {entity = vehicle, offset = from_pos},
    to = {entity = vehicle, offset = to_pos},
    surface = vehicle.surface,
    draw_on_ground = (draw_on_ground ~= false),
    players = players_param,
  })
end


local function create_corners(vehicle, colors, cfg, cur_ori, players)
  if not (vehicle and vehicle.valid) then return nil end
  cfg = cfg or CORNER_CONFIG
  cur_ori = cur_ori or vehicle.orientation or 0
  colors = colors or { default = COLORS.idle }

  local offsets = calculate_corner_offsets(vehicle, cfg, cur_ori)
  local new_corners = {
    last_orientation = cur_ori
  }
  for _, k in ipairs(CORNER_KEYS) do
    local col = colors[k] or colors.default
    new_corners[k] = {
      h = draw_corner_line(vehicle, offsets[k].h.from, offsets[k].h.to, col, cfg.width, cfg.draw_on_ground, players),
      v = draw_corner_line(vehicle, offsets[k].v.from, offsets[k].v.to, col, cfg.width, cfg.draw_on_ground, players),
    }
  end
  return new_corners
end
thought_sensor.create_corners = create_corners


local function update_corner_orientation(corners, vehicle, cur_ori, cfg)
  if not (corners and vehicle and vehicle.valid) then return false end
  cur_ori = cur_ori or vehicle.orientation or 0
  if math.abs(cur_ori - (corners.last_orientation or -1)) <= 0.001 then
    return true
  end
  if not are_corners_valid(corners) then
    return false
  end
  cfg = cfg or CORNER_CONFIG
  local offsets = calculate_corner_offsets(vehicle, cfg, cur_ori)
  for _, k in ipairs(CORNER_KEYS) do
    local pair = corners[k]
    if pair and pair.h and pair.h.valid and pair.v and pair.v.valid then
      pair.h.from = {entity = vehicle, offset = offsets[k].h.from}
      pair.h.to = {entity = vehicle, offset = offsets[k].h.to}
      pair.v.from = {entity = vehicle, offset = offsets[k].v.from}
      pair.v.to = {entity = vehicle, offset = offsets[k].v.to}
    end
  end
  corners.last_orientation = cur_ori
  return true
end
thought_sensor.update_corner_orientation = update_corner_orientation

thought_sensor.calculate_corner_offsets = calculate_corner_offsets
thought_sensor.draw_corner_line = draw_corner_line
thought_sensor.are_corners_valid = are_corners_valid
thought_sensor.update_corner_colors = update_corner_colors
thought_sensor.get_vehicle_thought_state = get_vehicle_thought_state


thought_sensor.tick_thought = function(vehicle, state)
  if not (vehicle and vehicle.valid) then return end

  
  local show_status_frame
  if mod and mod.settings and mod.settings.visual_show_status_ring ~= nil then
    show_status_frame = (mod.settings.visual_show_status_ring == true)
  else
    local player = state and (state.owner or state.player or state.player_index)
    show_status_frame = (get_visual_setting("show_status_ring", false, player) == true)
  end
  if not show_status_frame then
    destroy_thought_renderings(state)
    return
  end

  local color_base, current_status = get_vehicle_thought_state(state, vehicle)
  local alpha = (current_status == "repath" or current_status == "stuck" or current_status == "no_path") and 0.85 or 0.70
  local default_color = {r = color_base.r, g = color_base.g, b = color_base.b, a = alpha}

  local custom_colors = state and state.custom_corner_colors
  local active_colors = {
    default = default_color,
    tl = (custom_colors and custom_colors.tl) or default_color,
    tr = (custom_colors and custom_colors.tr) or default_color,
    bl = (custom_colors and custom_colors.bl) or default_color,
    br = (custom_colors and custom_colors.br) or default_color,
  }

  local cur_cfg = (state and state.custom_corner_config) or CORNER_CONFIG
  local corners = state and state.thought_corners
  local cur_ori = vehicle.orientation or 0

  if corners and are_corners_valid(corners) then
    if state.last_thought_status ~= current_status or state.corner_colors_dirty then
      update_corner_colors(corners, active_colors)
      state.last_thought_status = current_status
      state.corner_colors_dirty = nil
    end

    update_corner_orientation(corners, vehicle, cur_ori, cur_cfg)
  else
    destroy_thought_renderings(state)
    state.thought_corners = create_corners(vehicle, active_colors, cur_cfg, cur_ori, nil)
    state.last_thought_status = current_status
    state.corner_colors_dirty = nil
  end
end


thought_sensor.set_corner_colors = function(state, colors)
  if not state then return end
  state.custom_corner_colors = colors
  state.corner_colors_dirty = true
end


thought_sensor.set_corner_config = function(state, config)
  if not state then return end
  state.custom_corner_config = config
  destroy_thought_renderings(state)
end




thought_sensor.has_sensor = function(vehicle, state)
  return true
end







thought_sensor.clear_scanner_debug = function(state)
  if state and state.scanner_debug_renderings then
    for _, rid in ipairs(state.scanner_debug_renderings) do
      if rid and rid.valid then
        rid.destroy()
      end
    end
    state.scanner_debug_renderings = nil
  end
end






















local function resolve_scanner_color(cfg_color, scale_alpha)
  local c = cfg_color or {r = 1.0, g = 1.0, b = 1.0, a = 1.0}
  local s = scale_alpha or 1.0
  if AD and AD.premultiply_color then
    return AD.premultiply_color(c, s, 1.0)
  end
  local a = math.max(0.0, math.min(1.0, (c.a ~= nil and c.a or 1.0) * s))
  return {r = c.r * a, g = c.g * a, b = c.b * a, a = a}
end

thought_sensor.draw_rescue_scanner = function(vehicle, state, rings, angle_offsets, grid, best_cand, mode, scan_interval)
  if not (rendering and vehicle and vehicle.valid) then return end

  thought_sensor.clear_scanner_debug(state)

  
  local player = state and (state.owner or state.player or state.player_index)
  local show_safe = (get_visual_setting("show_scanner_safe", false, player) == true)
  local show_blocked = (get_visual_setting("show_scanner_blocked", false, player) == true)
  local show_target = (get_visual_setting("show_scanner_target", false, player) == true)

  if not (show_safe or show_blocked or show_target) then
    return
  end

  local c_safe = resolve_scanner_color(
    get_visual_setting("visual_scanner_safe_color") or
    get_visual_setting("autodrive-visual-scanner-safe-color") or
    {r = 0.20, g = 0.65, b = 0.80},
    0.28
  )
  local c_blocked = resolve_scanner_color(
    get_visual_setting("visual_scanner_blocked_color") or
    get_visual_setting("autodrive-visual-scanner-blocked-color") or
    {r = 0.75, g = 0.20, b = 0.20},
    0.25
  )
  local raw_target = get_visual_setting("visual_scanner_target_color") or
                     get_visual_setting("autodrive-visual-scanner-target-color") or
                     {r = 0.20, g = 0.85, b = 0.35}
  local c_target_ring = resolve_scanner_color(raw_target, 0.50)
  local c_target_fill = resolve_scanner_color(raw_target, 0.28)
  local c_target_line = resolve_scanner_color(raw_target, 0.40)

  local surface = vehicle.surface
  local pos = vehicle.position
  local new_renderings = {}
  local ttl = (mode == "push") and ((scan_interval or 45) + 10) or 60

  
  for r_idx = 1, #rings do
    for a_idx = 1, #angle_offsets do
      local cell = grid[r_idx] and grid[r_idx][a_idx]
      if cell and cell.pos then
        if not cell.safe then
          if show_blocked then
            
            local r_obj = rendering.draw_circle({
              color = c_blocked,
              radius = 0.12,
              filled = true,
              target = cell.pos,
              surface = surface,
              time_to_live = ttl,
              draw_on_ground = true,
            })
            table.insert(new_renderings, r_obj)
          end
        else
          if show_safe then
            
            local r_obj = rendering.draw_circle({
              color = c_safe,
              radius = 0.18,
              filled = true,
              target = cell.pos,
              surface = surface,
              time_to_live = ttl,
              draw_on_ground = true,
            })
            table.insert(new_renderings, r_obj)
          end
        end
      end
    end
  end

  
  if best_cand and show_target then
    local r_chosen_ring = rendering.draw_circle({
      color = c_target_ring,
      radius = 0.45,
      width = 2,
      filled = false,
      target = best_cand,
      surface = surface,
      time_to_live = ttl,
      draw_on_ground = true,
    })
    local r_chosen_fill = rendering.draw_circle({
      color = c_target_fill,
      radius = 0.25,
      filled = true,
      target = best_cand,
      surface = surface,
      time_to_live = ttl,
      draw_on_ground = true,
    })
    local r_chosen_line = rendering.draw_line({
      color = c_target_line,
      width = 2,
      from = pos,
      to = best_cand,
      surface = surface,
      time_to_live = ttl,
      draw_on_ground = true,
    })
    table.insert(new_renderings, r_chosen_ring)
    table.insert(new_renderings, r_chosen_fill)
    table.insert(new_renderings, r_chosen_line)
  end

  if state then
    state.scanner_debug_renderings = new_renderings
  end
end














thought_sensor.draw_radial_scanner = function(vehicle, state, center_pos, candidates, best_cand, mode, ttl)
  if not (rendering and vehicle and vehicle.valid and center_pos and candidates) then return end

  thought_sensor.clear_scanner_debug(state)

  local player = state and (state.owner or state.player or state.player_index)
  local show_safe = (get_visual_setting("show_scanner_safe", false, player) == true)
  local show_blocked = (get_visual_setting("show_scanner_blocked", false, player) == true)
  local show_target = (get_visual_setting("show_scanner_target", false, player) == true)

  
  if not (show_safe or show_blocked or show_target) then
    show_safe = true
    show_blocked = true
    show_target = true
  end

  local c_safe = resolve_scanner_color(
    get_visual_setting("visual_scanner_safe_color") or
    get_visual_setting("autodrive-visual-scanner-safe-color") or
    {r = 0.20, g = 0.65, b = 0.80},
    0.30
  )
  local c_blocked = resolve_scanner_color(
    get_visual_setting("visual_scanner_blocked_color") or
    get_visual_setting("autodrive-visual-scanner-blocked-color") or
    {r = 0.75, g = 0.20, b = 0.20},
    0.25
  )
  local raw_target = get_visual_setting("visual_scanner_target_color") or
                     get_visual_setting("autodrive-visual-scanner-target-color") or
                     {r = 0.20, g = 0.85, b = 0.35}
  local c_target_ring = resolve_scanner_color(raw_target, 0.50)
  local c_target_fill = resolve_scanner_color(raw_target, 0.28)
  local c_target_line = resolve_scanner_color(raw_target, 0.40)

  local surface = vehicle.surface
  local new_renderings = {}
  local time_to_live = ttl or 90

  
  for _, cand in ipairs(candidates) do
    if cand and cand.pos then
      if not cand.safe then
        if show_blocked then
          local r_obj = rendering.draw_circle({
            color = c_blocked,
            radius = 0.14,
            filled = true,
            target = cand.pos,
            surface = surface,
            time_to_live = time_to_live,
            draw_on_ground = true,
          })
          table.insert(new_renderings, r_obj)
        end
      else
        if show_safe then
          local r_obj = rendering.draw_circle({
            color = c_safe,
            radius = 0.18,
            filled = true,
            target = cand.pos,
            surface = surface,
            time_to_live = time_to_live,
            draw_on_ground = true,
          })
          table.insert(new_renderings, r_obj)
        end
      end
    end
  end

  
  if best_cand and show_target then
    local r_chosen_ring = rendering.draw_circle({
      color = c_target_ring,
      radius = 0.45,
      width = 2,
      filled = false,
      target = best_cand,
      surface = surface,
      time_to_live = time_to_live,
      draw_on_ground = true,
    })
    local r_chosen_fill = rendering.draw_circle({
      color = c_target_fill,
      radius = 0.25,
      filled = true,
      target = best_cand,
      surface = surface,
      time_to_live = time_to_live,
      draw_on_ground = true,
    })
    local r_chosen_line = rendering.draw_line({
      color = c_target_line,
      width = 2,
      from = center_pos,
      to = best_cand,
      surface = surface,
      time_to_live = time_to_live,
      draw_on_ground = true,
    })
    table.insert(new_renderings, r_chosen_ring)
    table.insert(new_renderings, r_chosen_fill)
    table.insert(new_renderings, r_chosen_line)
  end

  if state then
    state.scanner_debug_renderings = new_renderings
  end
end
















thought_sensor.draw_hot_aura_visuals = function(vehicle, state, radius)
  
end

return thought_sensor
