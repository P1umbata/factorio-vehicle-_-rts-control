return function(common_force)
  
  
  
  common_force.set_shortcut_available = function(force_or_player)
    AD.entered_function({force_or_player})

    local force, players
    do
      force = AD.ascertain_force(force_or_player)
      if force and force.valid then
        players = force.players
      else
        local player = AD.ascertain_player(force_or_player)
        if player and player.valid then
          force = player.force
          players = {player}
        else
          AD.arg_err(force_or_player, "force or player specification")
        end
      end
    end

    local f_data = mod.force_data[force.name]
    local enable = f_data and f_data.enable_selectiontool or false

    for p, player in pairs(players) do
      player.set_shortcut_available(AD.shortcut_name_remote_to_cursor, enable)
    end

    AD.entered_function("leave")
  end

  
  
  
  common_force.get_force_vehicles = function(force_spec, flags)
    AD.entered_function({force_spec, flags})

    if not (mod.vehicles and next(mod.vehicles)) then
      AD.entered_function({}, "leave", "not controlling any vehicles")
      return
    end

    AD.assert(force_spec, {"LuaForce", "string", "number", "nil", "table"},
                            "force specification or nil")
    AD.assert(flags, {"table", "nil"}, "table of flags or nil")
    do
      local condition = (type(force_spec) == "table") and not flags
      force_spec, flags = AD.swap_args(force_spec, flags, condition)
    end

    local force = AD.ascertain_force(force_spec)
    if force and not force.valid then
      AD.entered_function({}, "leave", "invalid force")
      return
    end

    local forces = force and {[force.name] = force} or game.forces
    local skip_init = flags and flags.skip_init

    if not skip_init then
      local passon_flags = {create_only = true}
      for f_name, f in pairs(forces) do
        common_force.init_force_data(f_name, passon_flags)
      end
    end

    local f_data, vehicle

    for f_name, f in pairs(forces) do
      f_data = mod.force_data[f_name]
      if f_data then
        f_data.vehicles = {}
        for s, state in pairs(mod.vehicles or AD.EMPTY_TAB) do
          local st_force = state and (state.force or (state.entity and state.entity.valid and state.entity.force))
          local st_force_name = st_force and st_force.valid and st_force.name
          vehicle = (st_force_name == f_name) and
                      AD_vehicle.is_autodrive_vehicle(state.entity) and
                      state.entity
          if vehicle and vehicle.valid then
            f_data.vehicles[s] = vehicle
          end
        end
        if not next(f_data.vehicles) then
          f_data.vehicles = nil
        end
      end
    end

    AD.entered_function("leave")
  end


  
  
  
  common_force.init_force_data = function(force_spec, flags)
    AD.entered_function({force_spec, flags})

    local force, forces

    AD.assert(force_spec, {"LuaForce", "number", "string", "nil", "table"},
                          "force specification, table of flags, or nil")
    AD.assert(flags, {"table", "nil"}, "table of flags, or nil")
    force_spec, flags = AD.swap_args(force_spec, flags, type(force_spec) == "table")

    if force_spec then
      force = AD.ascertain_force(force_spec)
      if not (force and force.valid) then
        AD.arg_err(force_spec, "force specification or nil")
      end
      forces = { [force.name] = force }
    else
      forces = {}
      for f, f_data in pairs(game.forces) do
        forces[f_data.name] = f_data
      end
    end

    local create_only         = flags and flags.create_only
    local ignore_players      = flags and flags.ignore_players
    local ignore_vehicles     = flags and flags.ignore_vehicles
    local ignore_events       = flags and flags.ignore_events

    local f_data
    local unlocked, have_players, have_vehicles, have_unlock

    for f_name, f in pairs(forces) do
      f_data = mod.force_data[f_name]

      if f.valid then
        if ignore_players or next(f.players) then
          if not f_data then
            mod.force_data[f_name] = {}
            f_data = mod.force_data[f_name]
          end
        elseif f_data and f_data.suspended_players and next(f_data.suspended_players) then
          
        else
          mod.force_data[f_name] = nil
        end

        if create_only and mod.force_data[f_name] then
          have_players = (ignore_players or next(f.connected_players)) and true
          have_vehicles = ignore_vehicles or
                          (f_data.vehicles and next(f_data.vehicles) and true) or
                          (f_data.new_vehicles and next(f_data.new_vehicles) and true)
          have_unlock   = f_data.researched and next(f_data.researched) and true

          f_data.enable_selectiontool = (have_unlock and have_players and true) or nil
          f_data.show_gui             = f_data.enable_selectiontool and true or nil
        end
      else
        if f_data then
          mod.force_data[f_name] = nil
        end
      end
    end

    if create_only then
      AD.entered_function({}, "leave", "initialized tables")
      return
    end

    local passon_flags = {
      skip_init           = true,
    }

    local f
    for f_name, force_data in pairs(forces) do
      f = AD.ascertain_force(f_name)
      f_data = f and f.valid and mod.force_data[f_name]

      if f_data then
        unlocked = common_force.is_unlock_tech_researched(f_name, passon_flags) or nil
        common_force.get_force_vehicles(f_name, passon_flags)

        have_players = next(f.connected_players) and true
        f_data.enable_selectiontool = unlocked and have_players
        f_data.show_gui = f_data.enable_selectiontool and true or nil
      end
    end

    if not ignore_events then
      AD_events.helper.update_optional_events_list(passon_flags)
    end

    AD.entered_function("leave")
  end
end
