







return function(common_path)

  local PATH_RENDER_TTL = 7200 

  
  
  
  common_path.master_get_path_line_style = function(is_patrol)
    local gs = mod.settings or {}
    local line_width = gs.path_line_width or (settings.global["autodrive-path-line-thickness"] and settings.global["autodrive-path-line-thickness"].value) or 2.0

    local line_color
    if is_patrol then
      local show_patrol = false
      if settings.global and settings.global["autodrive-patrol-path-show"] then
        show_patrol = (settings.global["autodrive-patrol-path-show"].value == true)
      elseif gs.patrol_path_show ~= nil then
        show_patrol = (gs.patrol_path_show == true)
      end
      if not show_patrol then return nil end
      line_color = gs.patrol_path_color or (settings.global["autodrive-patrol-path-color"] and settings.global["autodrive-patrol-path-color"].value) or {r = 0.75, g = 0.25, b = 0.95}
      line_color = {r = line_color.r, g = line_color.g, b = line_color.b, a = line_color.a or 0.50}
    else
      local show_path = false
      if settings.global and settings.global["autodrive-path-show"] then
        show_path = (settings.global["autodrive-path-show"].value == true)
      elseif gs.path_show ~= nil then
        show_path = (gs.path_show == true)
      end
      if not show_path then return nil end
      line_color = gs.path_line_color or (settings.global["autodrive-path-color"] and settings.global["autodrive-path-color"].value) or {r = 0.15, g = 0.75, b = 0.30}
      line_color = {r = line_color.r, g = line_color.g, b = line_color.b, a = line_color.a or 0.40}
    end

    return line_color, line_width
  end

  
  
  
  
  
  
  
  
  
  
  
  
  
  
  common_path.master_draw_path_segment = function(surface, force, from, to, is_patrol, options)
    if not (surface and force and from and to) then return nil end

    options = options or {}
    local line_color, line_width = common_path.master_get_path_line_style(is_patrol)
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

    local forces_list = (type(force) == "table" and force.name) and { force } or (type(force) == "string" and { force } or { force })

    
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
      if is_queue_wpt and not options.dot_color and type(dot_color) == "table" then
        dot_color = {
          r = dot_color.r,
          g = dot_color.g,
          b = dot_color.b,
          a = math.max(0.85, dot_color.a or 0.85),
        }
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

