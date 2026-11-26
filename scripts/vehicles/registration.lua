


return function(common_vehicle)

  
  common_vehicle.get_occupants = function(vehicle)
    AD.entered_function({vehicle})

    if not common_vehicle.is_autodrive_vehicle(vehicle) then
      AD.entered_function({vehicle}, "leave", "not a vehicle we care about")
      return
    end

    local driver, passenger = vehicle.get_driver(), vehicle.get_passenger()
    local dummy

    local function is_dummy(object)
      return AD.is_dummy(object)
    end

    local ret = {}

    
    if driver then
      if driver.valid then
        if is_dummy(driver) then
          AD.writeDebug("Removing illegal dummy driver %s!", {AD.argprint(driver)})
          driver.destroy()
          driver = nil
        end
      else
        AD.writeDebug("Removing invalid driver!")
        driver = nil
      end
    end
    ret.driver = driver

    
    if passenger then
      if passenger.valid then
        if is_dummy(passenger) then
          AD.writeDebug("Dummy passenger: %s!", {AD.argprint(passenger)})
          dummy = passenger
          passenger = nil
        end
      else
        AD.writeDebug("Removing invalid passenger!")
        passenger = nil
      end
    end
    ret.passenger = passenger
    ret.dummy = dummy

    AD.entered_function("leave")
    return next(ret) and ret
  end

  
  common_vehicle.get_GCKI_locker_owner = function(vehicle)
    AD.entered_function({vehicle})

    if not (common_vehicle.is_autodrive_vehicle(vehicle) and
            common_vehicle.is_GCKI_vehicle(vehicle)) then
      AD.entered_function(AD.EMPTY_TAB, "leave", "not a vehicle we care about")
      return
    end

    local ret = {}
    ret.GCKI_locked_by = AD.remote_call(GCKI_NAME, "vehicle_locked_by", vehicle)
    ret.GCKI_locked_by = ret.GCKI_locked_by and ret.GCKI_locked_by.index

    ret.GCKI_owned_by = AD.remote_call(GCKI_NAME, "vehicle_owned_by", vehicle)
    ret.GCKI_owned_by = ret.GCKI_owned_by and ret.GCKI_owned_by.index

    AD.entered_function("leave")
    return ret
  end

  
  common_vehicle.get_vehicle_active_player = function(vehicle)
    if not (vehicle and vehicle.valid) then return nil end
    local driver = vehicle.get_driver()
    if driver and driver.valid and not AD.is_dummy(driver) then
      if driver.object_name == "LuaPlayer" then
        return driver
      elseif driver.object_name == "LuaEntity" then
        local p = driver.player or driver.associated_player
        if p and p.valid then return p end
      end
    end
    local passenger = vehicle.get_passenger()
    if passenger and passenger.valid and not AD.is_dummy(passenger) then
      if passenger.object_name == "LuaPlayer" then
        return passenger
      elseif passenger.object_name == "LuaEntity" then
        local p = passenger.player or passenger.associated_player
        if p and p.valid then return p end
      end
    end
    if game and game.connected_players then
      for _, p in pairs(game.connected_players) do
        if p and p.valid and (p.vehicle == vehicle or p.physical_vehicle == vehicle or (driver and p.character == driver) or (passenger and p.character == passenger)) then
          return p
        end
      end
    end
    return nil
  end

  
  common_vehicle.vehicle_owner = function(state)
    AD.entered_function({state})
    return AD.ascertain_player(state and state.owner) or nil
  end

  
  common_vehicle.vehicle_belongs_to_player = function(state, player_index)
    AD.entered_function({state, player_index})
    local owner = common_vehicle.vehicle_owner(state)
    return (owner and owner.index == player_index) or false
  end

  
  common_vehicle.set_owner = function(vehicle_or_id, owner, flags)
    AD.entered_function({vehicle_or_id, owner, flags})
    AD.assert(vehicle_or_id, {"LuaEntity", "number"}, "entity or unit_number")
    AD.assert(owner, {"number", "LuaPlayer", "nil"}, "player specification or nil")

    owner = AD.ascertain_player(owner)
    owner = owner and owner.valid and owner.index or nil
    AD.show("owner", owner)

    AD.assert(flags, {"table", "nil"}, "table of flags or nil")
    local ignore_GCKI = flags and flags.ignore_GCKI

    local state
    if type(vehicle_or_id) == "number" then
      state = mod.vehicles[vehicle_or_id]
    elseif vehicle_or_id and vehicle_or_id.valid then
      state = mod.vehicles[vehicle_or_id.unit_number]
    end
    AD.show("state", state)

    if state then
      if state.owner == owner then
        AD.writeDebug("No change!")
      else
        AD.writeDebug("Changed owner of %s: %s",
                      {AD.argprint(state.entity), AD.argprint(owner)})
        state.owner = owner

        if ignore_GCKI or not GCKI then
          AD.writeDebug("No: %s!",
                        {ignore_GCKI and "forbidden by flag" or "GCKI is not active"})
        elseif not common_vehicle.is_GCKI_vehicle(state.entity) then
          AD.writeDebug("No: %s is not supported by GCKI!",
                        {AD.argprint(state.entity)})
        else
          AD.writeDebug("Yes!")
          AD.remote_call("GCKI", "set_Autodrive_owner", state.id, state.owner)
        end
      end
    else
      AD.writeDebug("Ignoring vehicle because it's not on the GUI.")
    end

    AD.entered_function("leave")
  end

  
  common_vehicle.remove_owner = function(vehicle_or_state_or_id, flags)
    AD.entered_function({vehicle_or_state_or_id, flags})
    AD.assert(vehicle_or_state_or_id, {"LuaEntity", "table", "number"},
                                      "entity or vehicle state or vehicle ID")
    local vehicle, state, v_id
    do
      local t = type(vehicle_or_state_or_id)
      if t == "number" then
        v_id    = vehicle_or_state_or_id
        state   = mod.vehicles[v_id]
        vehicle = state and state.entity
      elseif t == "table" then
        state = vehicle_or_state_or_id
        vehicle = state.entity
      else
        vehicle = vehicle_or_state_or_id
        state = vehicle.valid and mod.vehicles[vehicle.unit_number]
      end
    end

    if not state then
      AD.entered_function({}, "leave", "no state")
      return
    end

    AD.assert(flags, {"table", "nil"}, "table of flags or nil")
    common_vehicle.set_owner(vehicle, nil)
    common_vehicle.remove_vehicle_selected_rendering(vehicle)

    if not (flags and flags.keep_gui) then
      local passon_flags = {
        skip_camera   = true,
        skip_minimap  = true,
      }
      AD_gui.update_guis(state, passon_flags)
    end

    AD.entered_function("leave")
  end

  
  common_vehicle.add_vehicle = function(vehicle_data, flags)
    AD.entered_function({vehicle_data, flags})
    AD.assert(vehicle_data, "table", "vehicle data")

    local vehicle = vehicle_data.entity
    if not (vehicle and vehicle.valid) then
      AD.entered_function(AD.EMPTY_TAB, "leave", "not a valid vehicle")
      return
    end

    
    if not (flags and flags.allow_unfueled) and not common_vehicle.has_fuel(vehicle) then
      AD.writeDebug("Vehicle %s has no fuel! Adding to mod.vehicles in unfueled state.", {AD.argprint(vehicle)})
      local p_id = vehicle_data.owner
      local p = p_id and AD.ascertain_player(p_id)
      if p and p.valid and vehicle_data.selected then
        p.create_local_flying_text{
          position = vehicle.position,
          text = {"AUTODRIVE-messages.no-fuel"},
          color = {r = 1, g = 0.25, b = 0.25}
        }
      end
    end

    AD.assert(flags, {"table", "nil"}, "array of flags or nil")
    local keep_color = flags and flags.keep_color
    local dont_publish = flags and flags.dont_publish
    local ignore_GCKI = flags and flags.ignore_GCKI
    local dont_tell_CustomColor = flags and flags.dont_tell_CustomColor
    local vehicle_unloaded = flags and flags.vehicle_unloaded

    local activate_optional_events = not next(mod.vehicles) or
                                      (mod.vehicles[vehicle.unit_number] and
                                        table_size(mod.vehicles) == 1)

    local id                = vehicle.unit_number
    local channel           = vehicle_data.channel
    local leader            = vehicle_data.leader
    local owner             = vehicle_data.owner
    local GCKI_locked_by    = vehicle_data.GCKI_locked_by
    local GCKI_owned_by     = vehicle_data.GCKI_owned_by
    local selected          = vehicle_data.selected
    local follow            = vehicle_data.follow
    local follow_order      = vehicle_data.follow_order

    local state
    if vehicle_unloaded or not mod.vehicles[id] then
      local is_spider = vehicle_data.is_spider or
                        (vehicle.type == "spider-vehicle") or
                        nil

      local force = vehicle.force
      mod.force_data[force.name] = mod.force_data[force.name] or {}
      local f_data = mod.force_data[force.name]
      f_data.vehicles = f_data.vehicles or {}
      f_data.vehicles[id] = vehicle

      if not f_data.show_gui then
        f_data.show_gui = true
      end

      mod.vehicles[id] = {
        id                = id,
        tick_distributor  = id % ((AD_sensors and AD_sensors.sensor_list and next(AD_sensors.sensor_list) and #AD_sensors.sensor_list) or 1),
        entity            = vehicle,
        is_spider         = is_spider,
      }
      if vehicle.type == "car" and common_vehicle.get_base_friction then
        common_vehicle.get_base_friction(vehicle, mod.vehicles[id])
      end
      state = mod.vehicles[id]
    end

    state = mod.vehicles[id]
    state.force           = vehicle.force
    state.user_order_tick = game.tick
    state.custom_name     = vehicle_data.custom_name or
                            (mod.named_vehicles.by_id[id] and
                              mod.named_vehicles.by_id[id].name)
    if follow ~= nil then
      state.follow = (follow ~= false) and follow or nil
    end
    if follow_order ~= nil then
      state.follow_order = (follow_order ~= false) and follow_order or nil
    end
    state.GCKI_locked_by  = GCKI_locked_by
    state.GCKI_owned_by   = GCKI_owned_by
    state.selected        = selected or state.selected
    state.occupants       = common_vehicle.get_occupants(vehicle)

    common_vehicle.set_owner(vehicle, owner, {ignore_GCKI = ignore_GCKI})

    if not GCKI_locked_by then
      state.leader = leader
      if state.follow and state.follow ~= owner then
        state.follow = nil
      end
    end

    if selected and not GCKI_locked_by and not vehicle_unloaded and state.owner then
      common_vehicle.add_vehicle_selected_rendering(state)
      state.selected = true
      common_vehicle.notify(state, {"AUTODRIVE-messages.selected"})
    end

    if not dont_tell_CustomColor and vehicle.type == "car" then
      AD.remote_call("CustomColor", "block_vehicle", vehicle, script.mod_name)
    end

    mod.controlled_vehicles = mod.controlled_vehicles or {}
    mod.controlled_vehicles[id] = true

    if not mod.vehicles_orig_color[id] then
      AD_vehicle.store_orig_color(vehicle)
    end

    if not keep_color then
      common_vehicle.reset_color(vehicle)
    end

    if not dont_publish then
      AD_gui.gui_vehicle_publish(state)
    end

    if activate_optional_events then
      AD_events.helper.enable_optional_events(AD_event_lists.gui_events)
      AD_events.helper.enable_optional_events(AD_event_lists.optional_events)
      AD_custom_input.helper.check_optional_events()
    end

    AD.entered_function("leave")
    return state
  end

end
