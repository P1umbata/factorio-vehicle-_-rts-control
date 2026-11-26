




return function(common_vehicle)

  
  
  
  
  
  common_vehicle.clear_escort_lines = function(player_or_index)
    local player = AD.ascertain_player(player_or_index)
    local p_index = player and player.valid and player.index or player_or_index
    if not p_index then return end

    local p_data = mod.player_data and mod.player_data[p_index]
    if p_data and p_data.escort_line_renderings then
      for _, rid in ipairs(p_data.escort_line_renderings) do
        if rid and rid.valid then
          rid.destroy()
        end
      end
      p_data.escort_line_renderings = nil
    end
  end

  
  
  
  
  
  common_vehicle.update_escort_lines = function(player_or_index)
    local player = AD.ascertain_player(player_or_index)
    if not (player and player.valid) then return end
    local p_index = player.index

    
    common_vehicle.clear_escort_lines(p_index)

    
    local has_remote = false
    if player.cursor_stack and player.cursor_stack.valid_for_read and AD.is_remote_control(player.cursor_stack.name) then
      has_remote = true
    elseif player.cursor_ghost then
      local gname = player.cursor_ghost.name
      if type(gname) == "table" then gname = gname.name end
      if AD.is_remote_control(gname) then
        has_remote = true
      end
    end

    if not has_remote then return end
    if not mod.vehicles then return end

    local p_surface = player.surface
    local p_force = player.force
    local p_char = player.character

    
    local gs = mod.settings or {}
    local raw_color = gs.path_line_color
      or (settings.global["autodrive-path-color"] and settings.global["autodrive-path-color"].value)
      or {r = 0.15, g = 0.75, b = 0.30}
    local color = {
      r = raw_color.r,
      g = raw_color.g,
      b = raw_color.b,
      a = 0.85
    }

    local width = gs.path_line_width
      or (settings.global["autodrive-path-line-thickness"] and settings.global["autodrive-path-line-thickness"].value)
      or 2.0

    local renderings = {}

    for _, v_state in pairs(mod.vehicles) do
      local follower = v_state.entity
      if follower and follower.valid and follower.surface == p_surface then
        local matches_force = (follower.force == p_force)
          or (follower.force and p_force and follower.force.is_friend and follower.force.is_friend(p_force))

        if matches_force then
          local leader = nil

          if v_state.follow_vehicle_id then
            local l_state = mod.vehicles[v_state.follow_vehicle_id]
            if l_state and l_state.escort_followers and l_state.escort_followers[v_state.id] and l_state.entity and l_state.entity.valid and l_state.entity.surface == p_surface then
              leader = l_state.entity
            end
          elseif v_state.follow == p_index then
            if player.vehicle and player.vehicle.valid and player.vehicle.surface == p_surface then
              leader = player.vehicle
            elseif p_char and p_char.valid and p_char.surface == p_surface then
              leader = p_char
            end
          end

          if leader and leader.valid and leader ~= follower then
            
            local g_line = rendering.draw_line({
              surface = p_surface,
              from = follower,
              to = leader,
              color = color,
              width = width,
              width_in_game_units = false,
              players = {player},
              draw_on_ground = true,
              render_mode = "game",
            })
            if g_line then
              table.insert(renderings, g_line)
            end

            
            local c_line = rendering.draw_line({
              surface = p_surface,
              from = follower,
              to = leader,
              color = color,
              width = width,
              width_in_game_units = false,
              players = {player},
              draw_on_ground = true,
              render_mode = "chart",
            })
            if c_line then
              table.insert(renderings, c_line)
            end
          end
        end
      end
    end

    if #renderings > 0 then
      mod.player_data = mod.player_data or {}
      mod.player_data[p_index] = mod.player_data[p_index] or {}
      mod.player_data[p_index].escort_line_renderings = renderings
    end
  end

  
  
  
  common_vehicle.update_all_escort_lines = function()
    for _, pl in pairs(game.players) do
      if pl and pl.valid then
        common_vehicle.update_escort_lines(pl)
      end
    end
  end

end

