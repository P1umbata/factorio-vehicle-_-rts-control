







return function(common_path)

  local PATH_RENDER_TTL = 7200 

  
  
  
  common_path.master_get_path_line_style = function(is_patrol, player, force)
    local get_vis = function(key, fallback)
      if AD and AD.settings_data then
        return AD.settings_data.get_visual(key, player, fallback)
      end
      local gs = mod.settings or {}
      if gs[key] ~= nil then return gs[key] end
      return fallback
    end

    local line_width = (mod.settings and mod.settings.path_line_width)
      or (settings and settings.global and settings.global["autodrive-path-line-thickness"] and settings.global["autodrive-path-line-thickness"].value)
      or 2.0

    local line_color
    if is_patrol then
      local show_patrol = get_vis("patrol_path_show", true)
      if not show_patrol then return nil end
      local alpha_mult = (AD and AD.get_patrol_visual_alpha_mult) and AD.get_patrol_visual_alpha_mult(player or force) or 1.0
      if alpha_mult <= 0 then
        return nil
      end
      local gs = mod.settings or {}
      local raw_color = gs.patrol_path_color or {r = 0.75, g = 0.25, b = 0.95}
      if AD and AD.premultiply_color then
        line_color = AD.premultiply_color(raw_color, alpha_mult, 0.50)
      else
        local alpha = (raw_color.a or 0.50) * alpha_mult
        line_color = {r = raw_color.r * alpha, g = raw_color.g * alpha, b = raw_color.b * alpha, a = alpha}
      end
    else
      local show_path = get_vis("path_show", true)
      if not show_path then return nil end
      local gs = mod.settings or {}
      local raw_color = gs.path_line_color or {r = 0.15, g = 0.75, b = 0.30}
      if AD and AD.premultiply_color then
        line_color = AD.premultiply_color(raw_color, 1.0, 0.40)
      else
        local alpha = raw_color.a or 0.40
        line_color = {r = raw_color.r * alpha, g = raw_color.g * alpha, b = raw_color.b * alpha, a = alpha}
      end
    end

    return line_color, line_width
  end

  
  
  
  
  
  
  
  
  
  
  
  
  
  
  local function is_valid_force_id(force)
    local t = type(force)
    if t == "string" or t == "number" then
      return true
    end
    if t == "userdata" or t == "table" then
      return force.valid ~= false and (force.valid == true or force.name ~= nil)
    end
    return false
  end

  common_path.master_draw_path_segment = function(surface, force, from, to, is_patrol, options)
    if not (surface and from and to and is_valid_force_id(force)) then return nil end

    options = options or {}
    local line_color, line_width = common_path.master_get_path_line_style(is_patrol, options.player, force)
    local color = options.color or line_color
    if not color then return nil end
    local width = options.width or line_width or 2.0
    local ttl = options.ttl or (is_patrol and 0 or PATH_RENDER_TTL)

    local f_pos = (from.position and from.position) or (from.x and from)
    local t_pos = (to.position and to.position) or (to.x and to)
    if not (f_pos and t_pos) then return nil end

    
    local is_clicked_waypoint = (options and options.is_loop_waypoint) or (
      (options and options.is_loop_waypoint == false) and false or (
        is_patrol and to and (to.is_loop_waypoint or to.waypoint_idx ~= nil or to.target_idx ~= nil or to.waypoint_id ~= nil)
      )
    )
    local is_queue_wpt = (not is_patrol) and (
      (options and options.is_queue_waypoint) or (type(to) == "table" and to.is_queue_waypoint)
    )

    local dot_radius, chart_dot_radius
    if is_clicked_waypoint then
      dot_radius = math.max(0.35, width * 0.20)
      chart_dot_radius = math.max(0.60, width * 0.30)
    elseif is_queue_wpt then
      dot_radius = math.max(0.28, width * 0.14)
      chart_dot_radius = math.max(0.48, width * 0.24)
    else
      dot_radius = math.max(0.10, width * 0.06)
      chart_dot_radius = math.max(0.18, width * 0.10)
    end

    
    local is_entity_from = (not is_patrol) and ((type(from) == "table" or type(from) == "userdata") and from.valid and from.unit_number ~= nil)
    local line_from = is_entity_from and from or f_pos
    local line_to = t_pos

    local forces_list = { force }

    
    local game_line = rendering.draw_line({
      surface = surface,
      forces = forces_list,
      color = color,
      width = width,
      width_in_game_units = false,
      from = line_from,
      to = line_to,
      draw_on_ground = true,
      render_mode = "game",
      time_to_live = ttl,
    })

    
    local chart_line = rendering.draw_line({
      surface = surface,
      forces = forces_list,
      color = color,
      width = width,
      width_in_game_units = false,
      from = line_from,
      to = line_to,
      draw_on_ground = true,
      render_mode = "chart",
      time_to_live = ttl,
    })

    
    local game_dot = nil
    local chart_dot = nil
    
    local skip_dot_for_wpt = is_clicked_waypoint and not options.dot_color
    if not options.skip_dot and not skip_dot_for_wpt then
      local dot_color = options.dot_color or color
      if options.dot_color and AD and AD.premultiply_color then
        dot_color = AD.premultiply_color(options.dot_color, 1.0, 0.85)
      end

      game_dot = rendering.draw_circle({
        surface = surface,
        forces = forces_list,
        color = dot_color,
        radius = dot_radius,
        filled = true,
        target = t_pos,
        draw_on_ground = true,
        render_mode = "game",
        time_to_live = ttl,
      })

      chart_dot = rendering.draw_circle({
        surface = surface,
        forces = forces_list,
        color = dot_color,
        radius = chart_dot_radius,
        filled = true,
        target = t_pos,
        draw_on_ground = true,
        render_mode = "chart",
        time_to_live = ttl,
      })
    end

    if (game_line and game_line.valid) or (chart_line and chart_line.valid) or (game_dot and game_dot.valid) then
      return {
        game = game_line,
        chart = chart_line,
        game_dot = game_dot,
        chart_dot = chart_dot,
        from = is_entity_from and from or { x = f_pos.x, y = f_pos.y },
        to = { x = t_pos.x, y = t_pos.y },
        is_patrol = is_patrol,
        is_waypoint_dot = is_clicked_waypoint,
      }
    end

    return nil
  end

  
  
  
  common_path.master_set_segment_from = function(seg, target)
    if not (seg and target) then return end
    local function update_from(obj)
      if not obj then return end
      pcall(function()
        if (type(obj) == "table" or type(obj) == "userdata") and obj.valid then
          obj.from = target
        end
      end)
      pcall(function()
        if rendering and rendering.set_from then
          rendering.set_from(obj, target)
        end
      end)
    end
    update_from(seg.game)
    update_from(seg.chart)
    seg.from = target
  end

  
  
  
  common_path.master_destroy_path_segment = function(seg)
    if not seg then return end
    local function kill_obj(obj)
      if not obj then return end
      local ok = pcall(function()
        if (type(obj) == "table" or type(obj) == "userdata") and obj.valid then
          obj.destroy()
        end
      end)
      if not ok then
        pcall(function()
          if (type(obj) == "table" or type(obj) == "userdata") and obj.valid then
            obj:destroy()
          end
        end)
      end
      pcall(function()
        if rendering and rendering.destroy then
          rendering.destroy(obj)
        end
      end)
    end

    kill_obj(seg.game)
    kill_obj(seg.chart)
    kill_obj(seg.game_dot)
    kill_obj(seg.chart_dot)
  end

end

