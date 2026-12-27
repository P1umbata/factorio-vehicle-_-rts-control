local Renderer = require("scripts.vehicle_groups.renderer")
local Layout = require("scripts.vehicle_groups.layout")

return function(common_player)
  local ORDER_DRAG_MIN_DIST_SQ = 4.0 
  local ORDER_DRAG_MIN_TICKS = 18    
  AD.PATROL_CHAIN_TIMEOUT = AD.PATROL_CHAIN_TIMEOUT or 600 
  common_player.ORDER_DRAG_MIN_DIST_SQ = ORDER_DRAG_MIN_DIST_SQ
  common_player.ORDER_DRAG_MIN_TICKS = ORDER_DRAG_MIN_TICKS
  
  
  
  common_player.get_drag_preview_vehicles = function(player, surface)
    if not (player and player.valid and surface and surface.valid) then return {} end

    local p = player.index
    local p_data = mod.player_data and mod.player_data[p]
    local f_data = player.force and player.force.valid and mod.force_data and mod.force_data[player.force.name]
    local p_char = player.character

    local result = {}
    local seen = {}

    local function can_accept(ent, state)
      if not (ent and ent.valid and ent.surface == surface) then return false end
      if not AD_vehicle.has_fuel(ent) then return false end
      if state then
        if not AD_vehicle.vehicle_belongs_to_player(state, p) then return false end
        local occupants = AD_vehicle.get_occupants(ent)
        local is_driver = occupants and (occupants.driver == player or occupants.driver == p_char)
        local is_passenger = occupants and (occupants.passenger == player or occupants.passenger == p_char)
        if state.circuit_goal and not (is_driver or is_passenger) then return false end
      elseif AD_vehicle.is_excluded_vehicle and AD_vehicle.is_excluded_vehicle(ent) then
        return false
      end
      return true
    end

    local function add_vehicle(ent, state)
      local uid = ent and ent.valid and ent.unit_number
      if uid and not seen[uid] then
        seen[uid] = true
        table.insert(result, { vehicle = ent, state = state })
      end
    end

    if p_data and p_data.last_selected_units and next(p_data.last_selected_units) then
      for u_id, vehicle in pairs(p_data.last_selected_units) do
        local st = mod.vehicles and mod.vehicles[u_id]
        if can_accept(vehicle, st) then
          add_vehicle(vehicle, st)
        end
      end
    end

    if f_data and f_data.vehicles then
      for u_id, vehicle in pairs(f_data.vehicles) do
        if not seen[u_id] then
          local st = mod.vehicles and mod.vehicles[u_id]
          if st and st.selected and can_accept(vehicle, st) then
            add_vehicle(vehicle, st)
          end
        end
      end
    end

    if #result == 0 then
      local p_veh = player.vehicle or (player.physical_vehicle and player.physical_vehicle.valid and player.physical_vehicle)
      if p_veh and p_veh.valid and p_veh.surface == surface and AD_vehicle.has_fuel(p_veh) then
        local st = mod.vehicles and mod.vehicles[p_veh.unit_number]
        add_vehicle(p_veh, st)
      end
    end

    if #result == 0 and f_data and f_data.vehicles then
      for u_id, vehicle in pairs(f_data.vehicles) do
        local st = mod.vehicles and mod.vehicles[u_id]
        if can_accept(vehicle, st) then
          add_vehicle(vehicle, st)
        end
      end
    end

    return result
  end

  
  
  
  common_player.is_active_loop_placement = function(vehicles, p, tick)
    local cur_tick = tick or (game and game.tick) or 0
    if mod.last_loop_patrol_tick and mod.last_loop_patrol_tick[p] == cur_tick then
      return true
    end
    local timeout = AD.PATROL_CHAIN_TIMEOUT or 600
    for _, sv in ipairs(vehicles or {}) do
      local ent = sv.vehicle
      local vst = sv.state or (ent and ent.valid and mod.vehicles and mod.vehicles[ent.unit_number])
      if vst then
        local cdata = vst.convoy_id and mod.active_convoys and mod.active_convoys[vst.convoy_id]
        local is_pat = vst.is_patrol or (cdata and not cdata.is_follow_convoy and cdata.is_patrol)
        if is_pat then
          local is_fin = (cdata and (cdata.patrol_finalized or cdata.patrol_remote_released)) or vst.patrol_finalized or vst.patrol_remote_released
          local last_click = (cdata and cdata.last_patrol_click_tick) or vst.last_patrol_click_tick or 0
          if not is_fin and ((cur_tick - last_click) <= timeout) then
            return true
          end
        end
      end
    end
    return false
  end

  
  
  
  common_player.clear_order_drag = function(player_index)
    local p_data = mod.player_data and mod.player_data[player_index]
    if p_data then
      p_data.order_drag = nil
    end
    if Renderer and Renderer.clear_order_drag_arrow then
      Renderer.clear_order_drag_arrow(player_index)
    end
  end

  
  
  
  common_player.update_order_drag_preview = function(player, p_data, cur_pos, surface, cur_tick)
    if not (player and player.valid and p_data) then return end
    local p = player.index
    local drag = p_data.order_drag
    if drag and mod.last_loop_patrol_tick and mod.last_loop_patrol_tick[p] == drag.start_tick then
      common_player.clear_order_drag(p)
      return
    end
    if not (drag and cur_pos and surface and surface.valid and drag.surface_index == surface.index) then
      if Renderer and Renderer.clear_order_drag_arrow then
        Renderer.clear_order_drag_arrow(p)
      end
      if drag then drag.preview_shown = nil end
      return
    end

    drag.last_pos = { x = cur_pos.x, y = cur_pos.y }
    local now_tick = cur_tick or game.tick
    local elapsed = now_tick - (drag.start_tick or now_tick)
    local dx = cur_pos.x - drag.start_pos.x
    local dy = cur_pos.y - drag.start_pos.y
    local dist_sq = dx * dx + dy * dy

    if elapsed >= ORDER_DRAG_MIN_TICKS and dist_sq > ORDER_DRAG_MIN_DIST_SQ then
      if Renderer and Renderer.render_order_drag_arrow then
        local formation_preview = nil
        if drag.n_vehicles and drag.n_vehicles >= 1 and drag.spacing and Layout and Layout.get_geometric_slots then
          local dist = math.sqrt(dist_sq)
          local unit_dir = { x = dx / dist, y = dy / dist }
          local max_layers = Layout.resolve_drag_layers and Layout.resolve_drag_layers(dist, math.sqrt(ORDER_DRAG_MIN_DIST_SQ), drag.spacing, drag.n_vehicles, drag.shape) or nil
          local slots = Layout.get_geometric_slots(drag.start_pos, drag.n_vehicles, drag.spacing, drag.shape, unit_dir, { max_layers = max_layers })
          formation_preview = {
            slots = slots,
            radii = drag.radii,
          }
        end
        Renderer.render_order_drag_arrow(player, surface, drag.start_pos, cur_pos, formation_preview)
        drag.preview_shown = true
      end
    else
      if drag.preview_shown and Renderer and Renderer.clear_order_drag_arrow then
        Renderer.clear_order_drag_arrow(p)
      end
      drag.preview_shown = nil
    end
  end

  
  
  
  common_player.destroy_player_proxy = function(player_index)
    local p_data = mod.player_data and mod.player_data[player_index]
    if p_data then
      p_data.is_selecting_area = nil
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
    common_player.clear_order_drag(player_index)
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
          local p_data = mod.player_data and mod.player_data[p]
          local drag = p_data and p_data.order_drag
          if drag and not drag.preview_shown and drag.last_pos then
            if (game.tick - (drag.start_tick or game.tick)) >= ORDER_DRAG_MIN_TICKS then
              local surf = game.surfaces[drag.surface_index]
              common_player.update_order_drag_preview(player, p_data, drag.last_pos, surf, game.tick)
            end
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

    
    mod.player_patrol_remote_state = mod.player_patrol_remote_state or {}
    local prev_patrol_remote = mod.player_patrol_remote_state[p]
    local has_remote, remote_name = AD.has_remote_control(player)

    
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
      if AD_path and AD_path.clear_hover_highlight then
        AD_path.clear_hover_highlight(mod.player_data and mod.player_data[p])
      end
    end

    if AD_path and AD_path.refresh_follow_path_renderings then
      AD_path.refresh_follow_path_renderings()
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

    if prev_patrol_remote ~= has_remote then
      mod.player_patrol_remote_state[p] = has_remote
      if AD_path and AD_path.refresh_patrol_renderings then
        AD_path.refresh_patrol_renderings(true)
      end
    end
  end
end
