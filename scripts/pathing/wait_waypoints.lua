return function(common_path)
  
  
  
  
  

  
  
  
  
  common_path.find_patrol_waypoint_near_player = function(player, pos, max_radius)
    if not (player and player.valid and pos) then return nil end
    local r = max_radius or 2.5
    local p = player.index
    local p_data = mod.player_data and mod.player_data[p]

    
    local units = p_data and (p_data.last_selected_units or p_data.selected_vehicles)
    if units and mod.waypoint_networks then
      for _, v in pairs(units) do
        local vid = v and v.valid and v.unit_number
        local st = vid and mod.vehicles and mod.vehicles[vid]
        if vid then
          local nid, node = common_path.master_find_node_near("v_" .. tostring(vid), pos, r)
          if node then
            return node, player.surface, player.force
          end
          if st and st.convoy_id then
            local cnid, cnode = common_path.master_find_node_near("c_" .. tostring(st.convoy_id), pos, r)
            if cnode then
              return cnode, player.surface, player.force
            end
          end
        end
      end
    end

    
    if mod.waypoint_networks then
      local surf_idx = player.surface and player.surface.index
      local force_name = player.force and player.force.name
      for net_id, net in pairs(mod.waypoint_networks) do
        if (not surf_idx or net.surface_index == surf_idx) and (not force_name or net.force_name == force_name) then
          local nid, node = common_path.master_find_node_near(net_id, pos, r)
          if node then
            return node, player.surface, player.force
          end
        end
      end
    end

    return nil
  end

  
  
  
  common_path.ensure_waypoint_marker = function(wpt, surface, force)
    if not (wpt and surface and surface.valid) then return end
    local f = force or "player"
    local pos = { x = wpt.x, y = wpt.y }
    if not (wpt.marker_entity and wpt.marker_entity.valid) then
      local marker = surface.create_entity({
        name = AD.waypoint_marker_name,
        position = pos,
        force = f,
        create_build_effect_smoke = false,
        raise_built = false,
      })
      if marker and marker.valid then
        marker.destructible = false
        wpt.marker_entity = marker
        mod.waypoint_markers = mod.waypoint_markers or {}
        mod.waypoint_markers[marker.unit_number] = {
          waypoint = wpt,
          surface = surface,
          force = f,
        }
        script.register_on_object_destroyed(marker)
      end
    else
      mod.waypoint_markers = mod.waypoint_markers or {}
      mod.waypoint_markers[wpt.marker_entity.unit_number] = {
        waypoint = wpt,
        surface = surface,
        force = f,
      }
    end
  end

  
  
  
  common_path.update_waypoint_visuals = function(wpt, surface, force)
    if not (wpt and surface and surface.valid) then return end
    local f = force or "player"

    
    if wpt.wait_seconds == nil or wpt.wait_seconds < 0 then
      common_path.clear_waypoint_timer(wpt)
      return
    end

    local alpha_mult = (AD and AD.get_patrol_visual_alpha_mult) and AD.get_patrol_visual_alpha_mult(f) or 1.0

    
    if alpha_mult <= 0 then
      if common_path.hide_waypoint_timer_visuals then
        common_path.hide_waypoint_timer_visuals(wpt)
      end
      return
    end

    if wpt.last_alpha_mult ~= alpha_mult and wpt.render_circle then
      if wpt.render_circle.valid then
        wpt.render_circle.destroy()
      end
      wpt.render_circle = nil
    end
    wpt.last_alpha_mult = alpha_mult

    local pos = { x = wpt.x, y = wpt.y }
    local circle_color = (AD and AD.premultiply_color)
      and AD.premultiply_color({ r = 1.0, g = 0.72, b = 0.1, a = 0.85 }, alpha_mult, 0.85)
      or { r = 1.0 * 0.85 * alpha_mult, g = 0.72 * 0.85 * alpha_mult, b = 0.1 * 0.85 * alpha_mult, a = 0.85 * alpha_mult }
    local text_color = (AD and AD.premultiply_color)
      and AD.premultiply_color({ r = 1.0, g = 0.92, b = 0.35, a = 1.0 }, alpha_mult, 1.0)
      or { r = 1.0 * alpha_mult, g = 0.92 * alpha_mult, b = 0.35 * alpha_mult, a = alpha_mult }

    
    if not (wpt.render_circle and wpt.render_circle.valid) then
      wpt.render_circle = rendering.draw_circle({
        color = circle_color,
        radius = 0.9,
        width = 3,
        filled = false,
        target = pos,
        surface = surface,
        forces = { f },
        draw_on_ground = true,
      })
    end

    
    if wpt.render_text and wpt.render_text.valid then
      wpt.render_text.destroy()
      wpt.render_text = nil
    end
    wpt.render_text = rendering.draw_text({
      text = tostring(wpt.wait_seconds) .. "s",
      surface = surface,
      target = pos,
      color = text_color,
      scale = 1.35,
      alignment = "center",
      vertical_alignment = "middle",
      forces = { f },
      draw_on_ground = true,
    })

    
    local has_remote = (not AD or not AD.has_force_remote_control) or AD.has_force_remote_control(f)
    if has_remote then
      common_path.ensure_waypoint_marker(wpt, surface, f)
    elseif common_path.destroy_waypoint_marker then
      common_path.destroy_waypoint_marker(wpt)
    end
  end

  
  
  
  common_path.render_waypoint_dot = function(wpt, surface, force)
    if not (wpt and surface and surface.valid) then return end
    if wpt.render_dot_game and wpt.render_dot_game.valid then return end
    if wpt.network_id and common_path.master_create_node then
      local nid, node = common_path.master_create_node(wpt.network_id, surface, force, wpt, nil, { is_patrol = true, node_id = wpt.id })
      if node and node.renders then
        wpt.render_dot_game = node.renders.dot_game
        wpt.render_dot_chart = node.renders.dot_chart
      end
    end
  end

  
  
  
  local function safe_destroy_render(obj)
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

  common_path.destroy_waypoint_marker = function(wpt)
    if not wpt then return end
    if wpt.marker_entity and wpt.marker_entity.valid then
      if mod.waypoint_markers then
        mod.waypoint_markers[wpt.marker_entity.unit_number] = nil
      end
      pcall(function() wpt.marker_entity.destroy() end)
    end
    wpt.marker_entity = nil
  end

  common_path.hide_waypoint_timer_visuals = function(wpt)
    if not wpt then return end
    common_path.destroy_waypoint_marker(wpt)
    wpt.last_alpha_mult = nil

    if wpt.render_circle then
      safe_destroy_render(wpt.render_circle)
      wpt.render_circle = nil
    end

    if wpt.render_text then
      safe_destroy_render(wpt.render_text)
      wpt.render_text = nil
    end
  end

  common_path.clear_waypoint_timer = function(wpt)
    if not wpt then return end
    common_path.hide_waypoint_timer_visuals(wpt)

    wpt.wait_seconds = nil

    local net_id = wpt.network_id
    local nid = wpt.id
    if net_id and nid and common_path.master_get_node then
      local node = common_path.master_get_node(net_id, nid)
      if node then
        node.wait_seconds = nil
        if node.options then
          node.options.wait_seconds = nil
        end
      end
    end
  end

  common_path.clear_waypoint_visuals_and_marker = function(wpt)
    if not wpt then return end
    common_path.clear_waypoint_timer(wpt)

    if wpt.render_dot_game then
      safe_destroy_render(wpt.render_dot_game)
      wpt.render_dot_game = nil
    end

    if wpt.render_dot_chart then
      safe_destroy_render(wpt.render_dot_chart)
      wpt.render_dot_chart = nil
    end

    if wpt.id and wpt.network_id and common_path.master_delete_node then
      common_path.master_delete_node(wpt.network_id, wpt.id)
    end
  end

  
  
  
  common_path.cleanup_wait_waypoints = function(target, vehicle_id)
    if not target then return end

    local vid = vehicle_id or (target.entity and target.id) or (target.entity and target.entity.valid and target.entity.unit_number)
    local release_net = common_path.master_release_network or common_path.master_destroy_network

    if vid and release_net then
      release_net("v_" .. tostring(vid), vid)
      release_net("c_" .. tostring(vid), vid)
    end
    if target.convoy_id and release_net then
      release_net("c_" .. tostring(target.convoy_id), vid)
      release_net("v_" .. tostring(target.convoy_id), vid)
    elseif not vid and target.id and target.vehicles and release_net then
      release_net("c_" .. tostring(target.id), nil)
    end

    if type(target) == "table" then
      for _, item in pairs(target) do
        if type(item) == "table" and item.network_id and release_net then
          release_net(item.network_id, vid)
        end
      end
      if target.patrol_leg_nodes then
        for _, leg_nodes in pairs(target.patrol_leg_nodes) do
          if common_path.release_path_points then
            common_path.release_path_points(leg_nodes, vid, false, { release_patrol = true })
          end
        end
        if not vid then
          target.patrol_leg_nodes = nil
        end
      end
    end

    local list = target.patrol_targets or target.loop_waypoints or target.patrol_spots or target.waypoints_by_id or (target[1] and target)
    if list then
      for _, wpt in pairs(list) do
        local net_alive = wpt and wpt.network_id and common_path.master_network_has_owners and common_path.master_network_has_owners(wpt.network_id)
        if not net_alive then
          common_path.clear_waypoint_visuals_and_marker(wpt)
        end
      end
    end
  end

  
  
  
  common_path.increment_waypoint_wait = function(wpt, surface, force, player)
    if not wpt then return end
    wpt.wait_seconds = (wpt.wait_seconds or 0) + 5
    if wpt.network_id and wpt.id and common_path.master_get_node then
      local node = common_path.master_get_node(wpt.network_id, wpt.id)
      if node then
        node.wait_seconds = wpt.wait_seconds
        if node.options then node.options.wait_seconds = wpt.wait_seconds end
      end
    end
    common_path.update_waypoint_visuals(wpt, surface, force)
    if player and player.valid then
      player.play_sound({ path = "utility/smart_pipette" })
    end
  end

  
  
  
  common_path.decrement_waypoint_wait = function(wpt, surface, force, player)
    if not wpt then return end
    local cur = wpt.wait_seconds or 0
    local new_val = math.max(0, cur - 5)
    wpt.wait_seconds = new_val
    if wpt.network_id and wpt.id and common_path.master_get_node then
      local node = common_path.master_get_node(wpt.network_id, wpt.id)
      if node then
        node.wait_seconds = new_val
        if node.options then node.options.wait_seconds = new_val end
      end
    end
    common_path.update_waypoint_visuals(wpt, surface, force)
    if player and player.valid then
      player.play_sound({ path = "utility/inventory_click" })
    end
  end

  
  
  
  common_path.increment_marker_wait = function(marker, player)
    if not (marker and marker.valid) then return end
    local marker_info = mod.waypoint_markers and mod.waypoint_markers[marker.unit_number]
    if not (marker_info and marker_info.waypoint) then return end
    common_path.increment_waypoint_wait(marker_info.waypoint, marker.surface, marker.force, player)
  end

  
  
  
  common_path.decrement_marker_wait = function(marker, player)
    if not (marker and marker.valid) then return end
    local marker_info = mod.waypoint_markers and mod.waypoint_markers[marker.unit_number]
    if not (marker_info and marker_info.waypoint) then return end
    common_path.decrement_waypoint_wait(marker_info.waypoint, marker.surface, marker.force, player)
  end

  
  
  
  common_path.on_marker_mined = function(event)
    local marker = event.entity
    if marker and marker.valid and marker.name ~= AD.waypoint_marker_name then return end
    local u_id = (marker and marker.valid and marker.unit_number) or event.unit_number
    local marker_info = mod.waypoint_markers and u_id and mod.waypoint_markers[u_id]
    local player = event.player_index and AD.ascertain_player(event.player_index)
    if mod.waypoint_markers and u_id then
      mod.waypoint_markers[u_id] = nil
    end

    local wpt = marker_info and marker_info.waypoint
    if not wpt and marker and marker.valid then
      local pos = marker.position
      wpt = common_path.find_patrol_waypoint_near_player(player, pos, 1.5)
    end

    if wpt then
      local surf = (marker and marker.valid and marker.surface) or (player and player.valid and player.surface)
      local f = (marker and marker.valid and marker.force) or (player and player.valid and player.force)
      wpt.marker_entity = nil
      common_path.clear_waypoint_timer(wpt)
      if player and player.valid then
        local p_data = mod.player_data and mod.player_data[player.index]
        if p_data and p_data.hover_waypoint == wpt then
          common_path.clear_hover_highlight(p_data)
        end
        player.play_sound({ path = "utility/deconstruct_small" })
      end
    end
  end

  
  
  
  common_path.clear_hover_highlight = function(p_data)
    if not p_data then return end
    if p_data.hover_waypoint_render and p_data.hover_waypoint_render.valid then
      p_data.hover_waypoint_render.destroy()
    end
    p_data.hover_waypoint_render = nil
    p_data.hover_waypoint = nil
  end

  
  
  
  common_path.update_hover_highlight = function(player)
    if not (player and player.valid) then return end
    local p = player.index
    local p_data = mod.player_data and mod.player_data[p]
    if not p_data then return end

    local sel = player.selected
    local near_wpt = nil

    if sel and sel.valid and sel.name == AD.waypoint_marker_name then
      local marker_info = mod.waypoint_markers and mod.waypoint_markers[sel.unit_number]
      if marker_info and marker_info.waypoint then
        near_wpt = marker_info.waypoint
      end
    end

    if not near_wpt then
      local pos = nil
      pcall(function()
        pos = player.cursor_position
      end)
      if pos and pos.x and pos.y then
        near_wpt = common_path.find_patrol_waypoint_near_player(player, pos, 2.5)
      elseif sel and sel.valid then
        near_wpt = common_path.find_patrol_waypoint_near_player(player, sel.position, 2.5)
      end
    end

    if near_wpt then
      if p_data.hover_waypoint == near_wpt and p_data.hover_waypoint_render and p_data.hover_waypoint_render.valid then
        return
      end
      common_path.clear_hover_highlight(p_data)
      p_data.hover_waypoint = near_wpt
      p_data.hover_waypoint_render = rendering.draw_circle({
        surface = player.surface,
        forces = { player.force },
        players = { player },
        target = { x = near_wpt.x, y = near_wpt.y },
        color = { r = 0.2, g = 0.9, b = 1.0, a = 0.85 },
        radius = 0.8,
        width = 3,
        filled = false,
        draw_on_ground = true,
      })
    else
      common_path.clear_hover_highlight(p_data)
    end
  end

  
  if common_path.master_register_node_cleanup_hook then
    common_path.master_register_node_cleanup_hook(function(network_id, node_id, node)
      if node then
        common_path.clear_waypoint_timer(node)
      end
      if mod.waypoint_markers and node then
        for u_id, info in pairs(mod.waypoint_markers) do
          if info and info.waypoint and (info.waypoint.id == node_id or (info.waypoint.network_id == network_id and info.waypoint.id == node_id) or (math.abs(info.waypoint.x - node.x) < 0.1 and math.abs(info.waypoint.y - node.y) < 0.1)) then
            common_path.clear_waypoint_timer(info.waypoint)
            mod.waypoint_markers[u_id] = nil
          end
        end
      end
    end)
  end

end
