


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


function Renderer.draw_formation_reticle(params)
  local target = params.target
  local surface = params.surface
  local radius = (params.vehicle and params.vehicle.valid and Renderer.get_vehicle_reticle_radius(params.vehicle)) or params.radius or 1.2
  local ttl = params.time_to_live or 60
  local cfg_color = (mod.settings and mod.settings.visual_order_reticle_color) or
                    (settings.global["autodrive-visual-order-reticle-color"] and settings.global["autodrive-visual-order-reticle-color"].value) or
                    {r = 0.15, g = 0.60, b = 0.30, a = 0.65}
  local color_game = params.color_game or cfg_color
  local color_chart = params.color_chart or {
    r = color_game.r or 0.15,
    g = color_game.g or 0.60,
    b = color_game.b or 0.30,
    a = math.min(1.0, (color_game.a or 0.65) * 1.2),
  }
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

return Renderer
