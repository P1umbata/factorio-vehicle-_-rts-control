return function(common_events)
  local helper = common_events.helper

  
  
  
  common_events.on_tick = function(event)
    if AD.is_debug then
      AD.entered_event(event)
    end

    
    local player
    if AD.is_debug then
      AD.show("mod.player_opened_guis", mod.player_opened_guis)
    end
    if mod.player_opened_guis then
      for p, p_gui in pairs(mod.player_opened_guis) do
        if AD.is_debug then AD.show(p, p_gui) end
        player = AD.ascertain_player(p)
        if AD.is_debug then AD.show("player.opened", player.opened) end
        player.opened = p_gui
        mod.player_opened_guis[p] = nil
        if AD.is_debug then AD.writeDebug("Opened GUI of %s for %s!", {AD.argprint(p_gui), AD.argprint(player)}) end
      end
      if not next(mod.player_opened_guis) then
        mod.player_opened_guis = nil
        if AD.is_debug then AD.writeDebug("Removed mod.player_opened_guis!") end
      end
    end

    
    if (game.tick % 180 == 0) then
      if mod.path_renderings then
        for id, segments in pairs(mod.path_renderings) do
          if not (mod.vehicles and mod.vehicles[id]) then
            AD_path.remove_path_rendering({id = id})
          end
        end
      end
      if mod.active_convoys then
        for cid, cdata in pairs(mod.active_convoys) do
          if cdata.master_renderings then
            for s = #cdata.master_renderings, 1, -1 do
              local r = cdata.master_renderings[s]
              if not ((r.game and r.game.valid) or (r.chart and r.chart.valid)) then
                table.remove(cdata.master_renderings, s)
              end
            end
          end
        end
      end
    end

    
    if (game.tick % 30 == 0) and mod.vehicles then
      for v_id, v_state in pairs(mod.vehicles) do
        if v_state then
          local is_active = (AD_vehicle and AD_vehicle.master_has_activity and AD_vehicle.master_has_activity(v_state))
                         or (v_state.path and #v_state.path > 0)
                         or v_state.goal
                         or v_state.follow
                         or v_state.follow_vehicle_id
                         or (v_state.escort_followers and next(v_state.escort_followers) ~= nil)
                         or v_state.is_patrol
                         or v_state.path_request
                         or v_state.is_awaiting_engine_path
                         or v_state.is_awaiting_extension_path
                         or v_state.is_awaiting_queue
                         or (v_state.status == "waiting_path")
                         or (v_state.hot_aura_ticks and v_state.hot_aura_ticks > 0)
                         or (v_state.touch_push_ticks and v_state.touch_push_ticks > 0)
                         or (v_state.aura_override_ticks and v_state.aura_override_ticks > 0)
                         or (v_state.repath_after_tick and v_state.repath_after_tick > game.tick)
                         or (v_state.initial_departure_delay and v_state.initial_departure_delay > game.tick)
                         or (v_state.launch_group_id and mod.group_launches and mod.group_launches[v_state.launch_group_id])
                         or v_state.is_taking_off

          if not is_active then
            local is_heli = AD_vehicle and AD_vehicle.is_helicopter_entity and AD_vehicle.is_helicopter_entity(v_state.entity)
            local idle_grace = is_heli and 600 or 60
            if not v_state.cleanup_after_tick then
              local target_tick = game.tick + idle_grace
              if is_heli and v_state.land_not_before_tick then
                target_tick = math.max(target_tick, v_state.land_not_before_tick)
              end
              v_state.cleanup_after_tick = target_tick
            elseif game.tick >= v_state.cleanup_after_tick then
              if AD.is_debug then
                AD.writeDebug("Idle cleanup triggered for vehicle %s", {v_id})
              end
              AD_vehicle.remove_vehicle(v_state, { idle_cleanup = true })
            end
          else
            v_state.cleanup_after_tick = nil
          end
        end
      end
    end

    
    if (game.tick % 30 == 0) and AD_gui_vehicles and AD_gui_vehicles.refresh_activity_states then
      for _, p in pairs(game.connected_players) do
        AD_gui_vehicles.refresh_activity_states(p)
      end
    end

    
    if AD_vehicle and AD_vehicle.update_rescue_slots then
      AD_vehicle.update_rescue_slots()
    end

    
    if mod.path_engine_queue and #mod.path_engine_queue > 0 and AD_path and AD_path.process_engine_path_queue then
      AD_path.process_engine_path_queue(3)
    end

    
    if mod.group_launches and next(mod.group_launches) and AD_path and AD_path.process_group_launches then
      AD_path.process_group_launches()
    end

    
    if mod.formation_tasks and next(mod.formation_tasks) and AD_player and AD_player.process_formation_tasks then
      AD_player.process_formation_tasks(event.tick)
    end

    
    if mod.active_convoys and next(mod.active_convoys) and AD_driving and AD_driving.convoy and AD_driving.convoy.process_pending_parking_layouts then
      AD_driving.convoy.process_pending_parking_layouts(2)
    end

    
    if AD_player and AD_player.tick_player_proxies then
      AD_player.tick_player_proxies()
    end

    
    do
      mod.start_autodriving = {}
      mod.stop_autodriving = {}

      local vehicle

      for v, vehicle_state in pairs(mod.vehicles or AD.EMPTY_TAB) do
        AD_driving.tick_vehicle(vehicle_state)
      end



      
      if game.tick % 600 == 0 then
        if mod.vehicles then
          for _, v_state in pairs(mod.vehicles) do
            local v = v_state.entity
            if v and v.valid and AD_vehicle and AD_vehicle.update_vehicle_dummy then
              AD_vehicle.update_vehicle_dummy(v, v_state)
            end
          end
        end
      end

      
      if game.tick % 60 == 0 then
        for _, surf in pairs(game.surfaces) do
          local orphans = surf.find_entities_filtered{name = {AD.dummy_gate_name, AD.dummy_combat_name, AD.dummy_passenger_name}}
          for _, od in pairs(orphans) do
            if od.valid and not od.vehicle then
              od.destroy()
            end
          end
        end
      end

      
      if game.tick % 600 == 0 then
        local active_proxies = {}
        if mod.player_data then
          for _, p_data in pairs(mod.player_data) do
            if p_data.follow_proxy and p_data.follow_proxy.valid then
              active_proxies[p_data.follow_proxy] = true
            end
          end
        end
        for _, surf in pairs(game.surfaces) do
          local proxies = surf.find_entities_filtered{name = AD.player_proxy_name}
          for _, prx in pairs(proxies) do
            if prx.valid and not active_proxies[prx] then
              prx.destroy()
            end
          end
        end
      end

      
      if not (helper.is_on_tick_needed and helper.is_on_tick_needed()) then
        if AD.is_debug then
          AD.writeDebug("Must disable on_tick event!")
        end
        helper.disable_optional_events("on_tick")
      end
    end

    if AD.is_debug then
      AD.show("mod.start_autodriving", mod.start_autodriving)
      AD.show("mod.stop_autodriving", mod.stop_autodriving)
    end

    local new_start = {}
    local new_stop = {}
    for start_id, vehicle in pairs(mod.start_autodriving) do
      if not mod.stop_autodriving[start_id] then
        if AD.is_debug then
          AD.writeDebug("Adding %s to new start list!", {AD.argprint(vehicle)})
        end
        table.insert(new_start, {entity = vehicle, id = start_id})
      else
        if AD.is_debug then
          AD.writeDebug("Removing %s from start and stop list!", {AD.argprint(vehicle)})
        end
        mod.stop_autodriving[start_id] = nil
      end
    end
    for stop_id, vehicle in pairs(mod.stop_autodriving) do
      if AD.is_debug then
        AD.writeDebug("Adding %s to new stop list!", {AD.argprint(vehicle)})
      end
      table.insert(new_stop, {entity = vehicle, id = stop_id})
    end
    mod.start_autodriving = new_start
    mod.stop_autodriving = new_stop

    if next(mod.start_autodriving) then
      if AD.is_debug then
        AD.writeDebug("%s vehicles have started to move this tick. Raising custom event!", {#mod.start_autodriving})
      end
      local raise_id = defines.events.on_vehicle_starts_autodriving
      script.raise_event(raise_id, {vehicles = mod.start_autodriving})
    end
    if next(mod.stop_autodriving) then
      if AD.is_debug then
        AD.writeDebug("%s vehicles have stopped moving this tick. Raising custom event!", {#mod.stop_autodriving})
      end
      local raise_id = defines.events.on_vehicle_stops_autodriving
      script.raise_event(raise_id, {vehicles = mod.stop_autodriving})
    end

    if AD.is_debug then
      AD.entered_event(event, "leave")
    end
  end

  
  
  
  common_events.on_nth_tick = function(event)
    if AD.is_debug then
      AD.entered_event(event)
    end

    if event.tick == 0 then
      if AD.is_debug then
        AD.entered_event(event, "leave", "just started a new game")
      end
      return
    end

    if event.nth_tick == TICKS.CLEANUP_VEHICLES_INTERVAL then
      if AD.is_debug then
        AD.writeDebug("Cleaning vehicle lists!")
      end
      AD_cleanup.cleanup_all_vehicle_lists()
    elseif event.nth_tick == TICKS.CLEANUP_RENDERINGS_INTERVAL then
      if AD.is_debug then
        AD.writeDebug("Trying to fix renderings of custom vehicle names!")
      end
      AD_cleanup.customname_renderings()
    end

    if AD.is_debug then
      AD.entered_event(event, "leave")
    end
  end
end
