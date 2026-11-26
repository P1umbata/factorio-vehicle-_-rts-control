return function(cleanup)
  
  
  
  cleanup.invalid_players = function()
    AD.entered_function()

    local removed_players = 0
    local affected_forces, keep = {}, {}
    local player

    local function get_force(p)
      for s, state in pairs(mod.vehicles) do
        if state.owner == p or state.follow == p or
            state.GCKI_locked_by == p or state.GCKI_owned_by then
          return state.force and state.force.valid and state.force.name or nil
        end
      end
    end

    for p, p_data in pairs(mod.player_data or AD.EMPTY_TAB) do
      player = AD.ascertain_player(p)
      if player and player.valid then
        keep[p] = util.table.deepcopy(p_data)
      else
        AD.remove_player(p, {skip_event_check = true})
        removed_players = removed_players + 1
        affected_forces[get_force(p)] = true
      end
    end

    mod.player_data = util.table.deepcopy(keep)
    AD.entered_function("leave")
    return removed_players, affected_forces
  end

  
  
  
  cleanup.invalid_channels = function()
    AD.entered_function()

    local removed_channels = 0
    local keep = {}
    for f_name, f_data in pairs(mod.radio_channels or AD.EMPTY_TAB) do
      for channel, relay in pairs(f_data) do
        if relay.valid then
          keep[f_name] = keep[f_name] or {}
          keep[f_name][channel] = relay
        else
          removed_channels = removed_channels + 1
        end
      end
    end

    mod.radio_channels = keep
    AD.entered_function("leave")
    return removed_channels
  end

  
  
  
  cleanup.invalid_chunk_requests = function()
    AD.entered_function()

    if not mod.generate_chunks then
      AD.entered_function({}, "leave", "no pending chunk requests")
      return
    end

    local removed_vehicles = 0
    local vehicle, state

    for s, s_data in pairs(mod.generate_chunks) do
      for x, x_data in pairs(s_data) do
        for y, y_data in pairs(x_data) do
          for v, v_id in pairs(y_data) do
            state = mod.vehicles and mod.vehicles[v_id]
            vehicle = state and state.entity
            if not (vehicle and vehicle.valid) then
              y_data[v] = nil
              removed_vehicles = removed_vehicles + 1
            end
          end
          if not next(y_data) then
            AD_path.remove_chunk_request(s, x, y)
          end
        end
      end
    end

    AD.entered_function("leave")
    return removed_vehicles
  end

  
  
  
  cleanup.player_data = function(flags)
    AD.entered_function({flags})

    local cnt, affected_forces = 0, {}
    local c, f

    local update = function()
      cnt = cnt + c
      for f_name, f_state in pairs(f) do
        affected_forces[f_name] = true
      end
    end

    c, f = cleanup.show_on_camera()
    update()

    c, f = cleanup.show_on_map()
    update()

    AD.entered_function("leave")
    return cnt, affected_forces
  end

  
  
  
  cleanup.force_data = function(flags)
    AD.entered_function({flags})

    local cnt = 0

    for f_name, f_data in pairs(mod.force_data) do
      for v_id, vehicle in pairs(f_data.vehicles or AD.EMPTY_TAB) do
        if not vehicle.valid then
          f_data.vehicles[v_id] = nil
          cnt = cnt + 1
        end
      end

      if f_data.vehicles and not next(f_data.vehicles) then
        f_data.vehicles = nil
      end
    end

    AD.entered_function("leave")
    return cnt
  end
end
