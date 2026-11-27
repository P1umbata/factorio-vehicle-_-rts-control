return function(common_player)
  
  
  
  common_player.destroy_player_proxy = function(player_index)
    local p_data = mod.player_data and mod.player_data[player_index]
    if p_data then
      if p_data.follow_highlight_ids then
        for _, rid in pairs(p_data.follow_highlight_ids) do
          if rid and rid.valid then rid.destroy() end
        end
        p_data.follow_highlight_ids = nil
      end
      if p_data.follow_proxy and p_data.follow_proxy.valid then
        p_data.follow_proxy.destroy()
        p_data.follow_proxy = nil
      end
      if AD_path and AD_path.clear_hover_highlight then
        AD_path.clear_hover_highlight(p_data)
      end
    end
    if AD_vehicle and AD_vehicle.clear_escort_lines then
      AD_vehicle.clear_escort_lines(player_index)
    end
    if common_player.clear_cursor_icons then
      common_player.clear_cursor_icons(player_index)
    end
    if common_player.sweep_orphan_cursor_renderings then
      common_player.sweep_orphan_cursor_renderings(player_index)
    end
    if common_player.clear_selection_frames then
      common_player.clear_selection_frames(player_index)
    end
    if mod.players_with_remote then
      mod.players_with_remote[player_index] = nil
    end
  end

  
  
  
  common_player.ensure_player_proxy = function(player_index)
    local player = AD.ascertain_player(player_index)
    if not (player and player.valid) then
      common_player.destroy_player_proxy(player_index)
      return
    end

    local p_char = player.character
    if not (p_char and p_char.valid) then
      common_player.destroy_player_proxy(player_index)
      return
    end

    mod.players_with_remote = mod.players_with_remote or {}
    mod.players_with_remote[player_index] = true

    if not (mod.enable_optional_events and mod.enable_optional_events.on_tick) then
      if AD_events and AD_events.helper and AD_events.helper.enable_optional_events then
        AD_events.helper.enable_optional_events({"on_tick"})
      end
    end

    
    if player.vehicle and player.vehicle.valid then
      local p_data = mod.player_data and mod.player_data[player_index]
      if p_data and p_data.follow_proxy and p_data.follow_proxy.valid then
        p_data.follow_proxy.destroy()
        p_data.follow_proxy = nil
      end
      if AD_path and AD_path.clear_hover_highlight then
        AD_path.clear_hover_highlight(p_data)
      end
      return
    end

    local target_ent = p_char

    mod.player_data = mod.player_data or {}
    mod.player_data[player_index] = mod.player_data[player_index] or {}
    local p_data = mod.player_data[player_index]

    local proxy = p_data.follow_proxy
    if proxy and proxy.valid then
      if proxy.surface ~= target_ent.surface then
        proxy.destroy()
        proxy = nil
        p_data.follow_proxy = nil
      else
        local cur_pos = proxy.position
        local t_pos = target_ent.position
        if cur_pos.x ~= t_pos.x or cur_pos.y ~= t_pos.y then
          proxy.teleport(t_pos)
        end
      end
    end

    if not (proxy and proxy.valid) then
      local new_proxy = target_ent.surface.create_entity({
        name = AD.player_proxy_name,
        position = target_ent.position,
        force = player.force,
        create_build_effect_smoke = false,
      })
      if new_proxy and new_proxy.valid then
        p_data.follow_proxy = new_proxy
      end
    end
  end

  
  
  
  common_player.tick_player_proxies = function()
    local has_proxies = mod.players_with_remote and next(mod.players_with_remote)
    local has_renders = mod.player_cursor_renders and next(mod.player_cursor_renders)
    if not (has_proxies or has_renders) then return end

    if has_proxies then
      for p, _ in pairs(mod.players_with_remote) do
        local player = AD.ascertain_player(p)
        local has_remote = player and player.valid and common_player.has_remote_control and common_player.has_remote_control(player)
        if not has_remote then
          common_player.destroy_player_proxy(p)
        else
          common_player.ensure_player_proxy(p)
          if common_player.tick_cursor_icons then
            common_player.tick_cursor_icons(p)
          end
          if common_player.tick_selection_frames then
            common_player.tick_selection_frames(p)
          end
          if (game.tick + p) % 3 == 0 and AD_path and AD_path.update_hover_highlight then
            AD_path.update_hover_highlight(player)
          end
          if (game.tick + p) % 60 == 0 and AD_vehicle and AD_vehicle.update_escort_lines then
            AD_vehicle.update_escort_lines(player)
          end
        end
      end
    end

    
    if mod.player_cursor_renders then
      local to_clear = {}
      for p, _ in pairs(mod.player_cursor_renders) do
        if not (mod.players_with_remote and mod.players_with_remote[p]) then
          local player = AD.ascertain_player(p)
          if not (player and player.valid and common_player.has_remote_control and common_player.has_remote_control(player)) then
            table.insert(to_clear, p)
          end
        end
      end
      for _, p in ipairs(to_clear) do
        if common_player.clear_cursor_icons then
          common_player.clear_cursor_icons(p)
        end
        if common_player.sweep_orphan_cursor_renderings then
          common_player.sweep_orphan_cursor_renderings(p)
        end
      end
    end
  end

  
  
  
  
  common_player.on_player_cursor_stack_changed = function(event)
    local p = event.player_index
    local player = AD.ascertain_player(p)
    if not (player and player.valid) then return end

    if common_player.sync_quickbar_squads then
      common_player.sync_quickbar_squads(player)
    end

    
    local has_remote = false
    local remote_name = nil
    if player.cursor_stack and player.cursor_stack.valid_for_read and AD.is_remote_control(player.cursor_stack.name) then
      has_remote = true
      remote_name = player.cursor_stack.name
    elseif player.cursor_ghost then
      local gname = player.cursor_ghost.name
      if type(gname) == "table" then gname = gname.name end
      if AD.is_remote_control(gname) then
        has_remote = true
        remote_name = gname
      end
    end

    
    if has_remote then
      mod.players_with_remote = mod.players_with_remote or {}
      mod.players_with_remote[p] = true
      if not (mod.enable_optional_events and mod.enable_optional_events.on_tick) then
        if AD_events and AD_events.helper and AD_events.helper.enable_optional_events then
          AD_events.helper.enable_optional_events({"on_tick"})
        end
      end
      common_player.ensure_player_proxy(p)

      
      local squad_num = AD.get_remote_control_number(remote_name)
      if squad_num then
        local p_data = mod.player_data and mod.player_data[p]
        local squad = p_data and p_data.squads and p_data.squads[squad_num]
        local valid_units = {}
        if squad and next(squad) then
          for u_id, vehicle in pairs(squad) do
            if vehicle and vehicle.valid and AD_vehicle.has_fuel(vehicle) then
              table.insert(valid_units, vehicle)
            elseif not (vehicle and vehicle.valid) then
              squad[u_id] = nil
            end
          end
        end

        if #valid_units > 0 then
          common_player.select_vehicles(p, valid_units)
        else
          common_player.clear_player_selection(p)
          if p_data then
            p_data.last_selected_units = nil
          end
        end
      end

      if AD_vehicle and AD_vehicle.update_escort_lines then
        AD_vehicle.update_escort_lines(player)
      end
      if common_player.update_cursor_icons then
        common_player.update_cursor_icons(p)
      end
      if common_player.update_selection_frames then
        common_player.update_selection_frames(p)
      end
    else
      common_player.destroy_player_proxy(p)
      if common_player.clear_cursor_icons then
        common_player.clear_cursor_icons(p)
      end
      if common_player.clear_selection_frames then
        common_player.clear_selection_frames(p)
      end
    end

    
    if not has_remote then
      
      if common_player and common_player.clear_player_selection then
        common_player.clear_player_selection(p)
      elseif AD_player and AD_player.clear_player_selection then
        AD_player.clear_player_selection(p)
      end

      
      if mod.vehicles then
        for _, vst in pairs(mod.vehicles) do
          if vst and vst.is_patrol and vst.patrol_player_index == p then
            vst.patrol_remote_released = true
            if not vst.patrol_finalized then
              if AD_path and AD_path.finalize_patrol then
                AD_path.finalize_patrol(vst, vst.entity)
              else
                vst.patrol_finalized = true
              end
            end
          end
        end
      end

      
      if mod.active_convoys then
        for _, cdata in pairs(mod.active_convoys) do
          if cdata and cdata.is_patrol and (cdata.patrol_player_index == p or cdata.player_index == p) then
            cdata.patrol_remote_released = true
            if not cdata.patrol_finalized then
              if AD_driving and AD_driving.convoy and AD_driving.convoy.finalize_convoy_patrol then
                AD_driving.convoy.finalize_convoy_patrol(cdata)
              else
                cdata.patrol_finalized = true
              end
            end
          end
        end
      end
    end
  end
end
