





return function(common_player)

  
  common_player.clear_selection_frames = function(p)
    if not p then return end
    mod.player_selection_frames = mod.player_selection_frames or {}
    local p_frames = mod.player_selection_frames[p]
    if p_frames then
      local sensor = AD_sensors and AD_sensors.thought
      for unit_number, corners in pairs(p_frames) do
        if sensor and sensor.destroy_corners then
          sensor.destroy_corners(corners)
        end
      end
      mod.player_selection_frames[p] = nil
    end
  end

  
  common_player.update_selection_frames = function(p)
    if not p then return end
    local player = AD.ascertain_player(p)
    if not (player and player.valid) then
      common_player.clear_selection_frames(p)
      return
    end

    
    if not (mod.players_with_remote and mod.players_with_remote[p]) then
      common_player.clear_selection_frames(p)
      return
    end

    
    local is_enabled = (mod and mod.settings and mod.settings.visual_show_selection_frame)
    if is_enabled == nil then
      local s = settings and settings.global and settings.global["autodrive-visual-show-selection-frame"]
      is_enabled = (s == nil) or (s.value ~= false)
    end
    if is_enabled == false then
      common_player.clear_selection_frames(p)
      return
    end

    local p_data = mod.player_data and mod.player_data[p]
    local selected_map = p_data and p_data.last_selected_units
    if not (selected_map and next(selected_map)) then
      common_player.clear_selection_frames(p)
      return
    end

    mod.player_selection_frames = mod.player_selection_frames or {}
    mod.player_selection_frames[p] = mod.player_selection_frames[p] or {}
    local p_frames = mod.player_selection_frames[p]

    local sensor = AD_sensors and AD_sensors.thought
    if not (sensor and sensor.calculate_corner_offsets and sensor.draw_corner_line) then
      return
    end

    
    for u_id, corners in pairs(p_frames) do
      local v = selected_map[u_id]
      if not (v and v.valid) then
        sensor.destroy_corners(corners)
        p_frames[u_id] = nil
      end
    end

    
    local cfg = sensor.CORNER_CONFIG or {
      padding = 0.25,
      arm_ratio = 0.25,
      min_arm = 0.35,
      max_arm = 0.85,
      width = 2.0,
      draw_on_ground = true,
    }

    for unit_number, vehicle in pairs(selected_map) do
      if vehicle and vehicle.valid then
        local state = mod.vehicles and mod.vehicles[unit_number]
        local color_base, current_status = sensor.get_vehicle_thought_state(state, vehicle)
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

        local cur_cfg = (state and state.custom_corner_config) or cfg
        local corners = p_frames[unit_number]
        local cur_ori = vehicle.orientation or 0

        if corners and sensor.are_corners_valid(corners) then
          sensor.update_corner_colors(corners, active_colors)
          sensor.update_corner_orientation(corners, vehicle, cur_ori, cur_cfg)
        else
          sensor.destroy_corners(corners)
          p_frames[unit_number] = sensor.create_corners(vehicle, active_colors, cur_cfg, cur_ori, player)
        end
      end
    end
  end

  
  common_player.tick_selection_frames = function(p)
    if not (mod.players_with_remote and mod.players_with_remote[p]) then return end
    local p_frames = mod.player_selection_frames and mod.player_selection_frames[p]
    if not (p_frames and next(p_frames)) then return end

    local p_data = mod.player_data and mod.player_data[p]
    local selected_map = p_data and p_data.last_selected_units
    if not (selected_map and next(selected_map)) then
      common_player.clear_selection_frames(p)
      return
    end

    local sensor = AD_sensors and AD_sensors.thought
    if not (sensor and sensor.calculate_corner_offsets) then return end

    local needs_full_update = (game.tick % 15 == 0)

    for unit_number, corners in pairs(p_frames) do
      local vehicle = selected_map[unit_number]
      if vehicle and vehicle.valid then
        local cur_ori = vehicle.orientation or 0
        local last_ori = corners.last_orientation or -1

        
        if math.abs(cur_ori - last_ori) > 0.001 then
          local state = mod.vehicles and mod.vehicles[unit_number]
          local cur_cfg = (state and state.custom_corner_config) or sensor.CORNER_CONFIG
          local ok = sensor.update_corner_orientation(corners, vehicle, cur_ori, cur_cfg)
          if not ok then
            needs_full_update = true
          end
        end
      else
        needs_full_update = true
      end
    end

    if needs_full_update then
      common_player.update_selection_frames(p)
    end
  end

end
