


local Renderer = {}

function Renderer.clear_player_preview(p)
  if not p then return end
  mod.player_click_renderings = mod.player_click_renderings or {}
  if mod.player_click_renderings[p] then
    for _, rid in ipairs(mod.player_click_renderings[p]) do
      if rid and rid.valid then
        rid:destroy()
      end
    end
  end
  mod.player_click_renderings[p] = {}
end

function Renderer.get_vehicle_reticle_radius(entity)
  if not (entity and entity.valid) then return 1.2 end
  local box = entity.prototype and entity.prototype.collision_box or entity.collision_box
  if not (box and (box.left_top or box[1])) then return 1.2 end
  local lt = box.left_top or box[1]
  local rb = box.right_bottom or box[2]
  local ltx = lt.x or lt[1] or 0
  local lty = lt.y or lt[2] or 0
  local rbx = rb.x or rb[1] or 0
  local rby = rb.y or rb[2] or 0
  local w = math.abs(rbx - ltx)
  local h = math.abs(rby - lty)
  return math.sqrt((w / 2)^2 + (h / 2)^2)
end

local function resolve_order_colors(color_game, color_chart)
  local cfg_color = (mod.settings and mod.settings.visual_order_reticle_color)
                 or { r = 0.15, g = 0.60, b = 0.30, a = 0.65 }
  local raw_g = color_game or cfg_color
  local g_col = (AD and AD.premultiply_color) and AD.premultiply_color(raw_g, 1.0, 0.65)
             or { r = raw_g.r or 0.15, g = raw_g.g or 0.60, b = raw_g.b or 0.30, a = raw_g.a or 0.65 }
  local c_col
  if color_chart then
    c_col = (AD and AD.premultiply_color) and AD.premultiply_color(color_chart, 1.0, 0.75) or color_chart
  else
    c_col = (AD and AD.premultiply_color) and AD.premultiply_color(raw_g, 1.15, 0.65)
         or { r = g_col.r, g = g_col.g, b = g_col.b, a = math.min(1.0, (g_col.a or 0.65) * 1.15) }
  end
  return g_col, c_col
end


function Renderer.draw_formation_reticle(params)
  local target = params.target
  local surface = params.surface
  local radius = (params.vehicle and params.vehicle.valid and Renderer.get_vehicle_reticle_radius(params.vehicle)) or params.radius or 1.2
  local ttl = params.time_to_live or 60
  local color_game, color_chart
  if params.color_game and params.color_chart then
    color_game, color_chart = params.color_game, params.color_chart
  else
    color_game, color_chart = resolve_order_colors(params.color_game, params.color_chart)
  end
  local store = params.store

  
  local max_r = radius
  local thickness = math.max(0.35, radius * 0.25)
  local min_r = math.max(0.15, max_r - thickness)

  
  local gap_rad = (20.0 / 180.0) * math.pi
  local arc_span = (math.pi * 0.5) - gap_rad
  local half_gap = gap_rad * 0.5

  for k = 0, 3 do
    local quadrant_start = k * (math.pi * 0.5)
    local start_angle = quadrant_start + half_gap

    
    local r1 = rendering.draw_arc({
      color = color_game,
      max_radius = max_r,
      min_radius = min_r,
      start_angle = start_angle,
      angle = arc_span,
      target = target,
      surface = surface,
      players = params.players,
      time_to_live = ttl,
      draw_on_ground = true,
    })

    
    local r2 = rendering.draw_arc({
      color = color_chart,
      max_radius = max_r,
      min_radius = min_r,
      start_angle = start_angle,
      angle = arc_span,
      target = target,
      surface = surface,
      players = params.players,
      time_to_live = ttl,
      render_mode = "chart",
    })

    if store then
      table.insert(store, r1)
      table.insert(store, r2)
    end
  end
end

function Renderer.render_destination_preview(p, surface, departure_queue)
  if not (p and surface and departure_queue) then return end

  Renderer.clear_player_preview(p)

  for _, item in ipairs(departure_queue) do
    local spot = item.assigned_goal
    local sv = item.sv
    if spot and spot.x and spot.y and sv and sv.vehicle and sv.vehicle.valid then
      local pos = {x = spot.x, y = spot.y}
      local veh_radius = Renderer.get_vehicle_reticle_radius(sv.vehicle)

      Renderer.draw_formation_reticle({
        target = pos,
        surface = surface,
        radius = veh_radius,
        vehicle = sv.vehicle,
        time_to_live = 60,
        store = mod.player_click_renderings[p],
      })
    end
  end
end

function Renderer.clear_order_drag_arrow(p)
  if not p then return end
  if mod.player_drag_arrow_renders and mod.player_drag_arrow_renders[p] then
    for _, obj in ipairs(mod.player_drag_arrow_renders[p]) do
      if obj and obj.valid then
        obj.destroy()
      end
    end
    mod.player_drag_arrow_renders[p] = nil
  end
end

function Renderer.render_order_drag_arrow(player, surface, start_pos, end_pos, formation_preview)
  if not (player and player.valid and surface and surface.valid) then return end

  local p = player.index
  Renderer.clear_order_drag_arrow(p)

  local has_line = (start_pos and end_pos and start_pos.x and start_pos.y and end_pos.x and end_pos.y)
  local has_slots = (formation_preview and formation_preview.slots and #formation_preview.slots > 0)
  if not (has_line or has_slots) then return end

  local color_game, color_chart = resolve_order_colors()
  mod.player_drag_arrow_renders = mod.player_drag_arrow_renders or {}
  local store = {}
  mod.player_drag_arrow_renders[p] = store

  local players_list = { player }
  local ttl = 600

  if has_line then
    local function add_line_pair(p_from, p_to, width)
      table.insert(store, rendering.draw_line({
        color = color_game,
        width = width,
        width_in_game_units = false,
        from = p_from,
        to = p_to,
        surface = surface,
        players = players_list,
        time_to_live = ttl,
        draw_on_ground = true,
        render_mode = "game",
      }))
      table.insert(store, rendering.draw_line({
        color = color_chart,
        width = width,
        width_in_game_units = false,
        from = p_from,
        to = p_to,
        surface = surface,
        players = players_list,
        time_to_live = ttl,
        draw_on_ground = true,
        render_mode = "chart",
      }))
    end

    table.insert(store, rendering.draw_circle({
      color = color_game,
      radius = 0.25,
      filled = true,
      target = start_pos,
      surface = surface,
      players = players_list,
      time_to_live = ttl,
      draw_on_ground = true,
      render_mode = "game",
    }))
    table.insert(store, rendering.draw_circle({
      color = color_chart,
      radius = 0.50,
      filled = true,
      target = start_pos,
      surface = surface,
      players = players_list,
      time_to_live = ttl,
      draw_on_ground = true,
      render_mode = "chart",
    }))

    add_line_pair(start_pos, end_pos, 2.5)

    local dx = end_pos.x - start_pos.x
    local dy = end_pos.y - start_pos.y
    local dist = math.sqrt(dx * dx + dy * dy)
    if dist > 0.2 then
      local ux = dx / dist
      local uy = dy / dist
      local px = -uy
      local py = ux
      local head_len = math.min(0.85, dist * 0.35)
      local head_half_w = head_len * 0.55
      local left_wing = {
        x = end_pos.x - ux * head_len + px * head_half_w,
        y = end_pos.y - uy * head_len + py * head_half_w,
      }
      local right_wing = {
        x = end_pos.x - ux * head_len - px * head_half_w,
        y = end_pos.y - uy * head_len - py * head_half_w,
      }
      add_line_pair(end_pos, left_wing, 2.5)
      add_line_pair(end_pos, right_wing, 2.5)
    end
  end

  if has_slots then
    local radii = formation_preview.radii
    for i, slot in ipairs(formation_preview.slots) do
      Renderer.draw_formation_reticle({
        target = slot,
        surface = surface,
        radius = (radii and radii[i]) or 1.2,
        time_to_live = ttl,
        color_game = color_game,
        color_chart = color_chart,
        players = players_list,
        store = store,
      })
    end
  end
end

return Renderer
