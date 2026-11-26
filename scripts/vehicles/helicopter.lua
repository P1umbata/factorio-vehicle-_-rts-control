


return function(common_vehicle)

  
  local function is_helicopter_entity(vehicle)
    if not (vehicle and vehicle.valid) then return false end
    local name = vehicle.name
    return name and name:find("heli%-entity%-_%-") ~= nil
  end
  common_vehicle.is_helicopter_entity = is_helicopter_entity

  
  common_vehicle.check_helicopter_takeoff = function(vehicle, player_or_index, state)
    if not is_helicopter_entity(vehicle) then return false end

    state = state or (mod.vehicles and mod.vehicles[vehicle.unit_number])

    local hr = remote.interfaces["HelicopterRevival"]
    local is_ready = false
    local is_airborne = false
    local heli_state = nil

    if hr then
      if hr["is_ready"] then
        local ok, res = pcall(remote.call, "HelicopterRevival", "is_ready", vehicle)
        if ok and res then is_ready = true end
      end
      if hr["get_state"] then
        local ok, res = pcall(remote.call, "HelicopterRevival", "get_state", vehicle)
        if ok and type(res) == "string" then
          heli_state = res
          if heli_state == "hovering" then
            is_ready = true
            is_airborne = true
          elseif heli_state == "ascend" or heli_state == "engineStarting" then
            is_airborne = true
          end
        end
      end
      if not is_airborne and hr["is_airborne"] then
        local ok, res = pcall(remote.call, "HelicopterRevival", "is_airborne", vehicle)
        if ok and res then is_airborne = true end
      end
    else
      
      if vehicle.type == "car" and vehicle.friction_modifier and vehicle.friction_modifier <= 1.0 then
        is_ready = true
        is_airborne = true
      end
    end

    
    if is_ready then
      if state then
        state.is_taking_off = nil
        state.takeoff_until_tick = nil
        state.takeoff_min_tick = nil
        state.takeoff_started_tick = nil
        state.land_not_before_tick = math.max(state.land_not_before_tick or 0, game.tick + 600)
        state.cleanup_after_tick = nil
      end
      if common_vehicle.restore_base_friction then
        common_vehicle.restore_base_friction(vehicle, state)
      end
      return false
    end

    
    if heli_state == "ascend" or heli_state == "engineStarting" or (state and state.is_taking_off and is_airborne) then
      if state then
        state.is_taking_off = true
        state.takeoff_until_tick = state.takeoff_until_tick or (game.tick + 480)
        state.land_not_before_tick = math.max(state.land_not_before_tick or 0, game.tick + 600)
      end
      return true
    end

    
    if hr and hr["takeoff"] then
      local ok, res = pcall(remote.call, "HelicopterRevival", "takeoff", vehicle)
      if ok and res then
        if state then
          state.is_taking_off = true
          state.takeoff_started_tick = game.tick
          state.takeoff_min_tick = game.tick + 350
          state.takeoff_until_tick = game.tick + 480
          state.land_not_before_tick = math.max(state.land_not_before_tick or 0, game.tick + 600)
          state.cleanup_after_tick = nil
          state.stuck_ticks = 0
          state.riding_state = nil
        end

        local p = (type(player_or_index) == "number" and game.players[player_or_index]) or player_or_index
        if not (p and p.valid) then
          p = (state and state.owner and game.players[state.owner]) or vehicle.last_user or (game.players and game.players[1])
        end
        if p and p.valid and p.create_local_flying_text then
          p.create_local_flying_text{
            position = vehicle.position,
            text = {"AUTODRIVE-messages.heli-takeoff-started"},
            color = {r = 0.4, g = 0.8, b = 1.0}
          }
        end
        return true
      end
    end

    return false
  end

  
  common_vehicle.is_helicopter_taking_off = function(state, vehicle)
    if not (state and state.is_taking_off) then return false end
    if not (vehicle and vehicle.valid) then
      state.is_taking_off = nil
      return false
    end

    local is_ready = false
    local hr = remote.interfaces["HelicopterRevival"]
    if hr then
      if hr["is_ready"] then
        local ok, res = pcall(remote.call, "HelicopterRevival", "is_ready", vehicle)
        if ok and res then
          is_ready = true
        end
      end
      if not is_ready and hr["get_state"] then
        local ok, res = pcall(remote.call, "HelicopterRevival", "get_state", vehicle)
        if ok and res == "hovering" then
          is_ready = true
        end
      end
    end

    if not is_ready then
      is_ready = (game.tick >= (state.takeoff_until_tick or 0)) or
                 (vehicle.type == "car" and vehicle.friction_modifier and vehicle.friction_modifier <= 1.0 and game.tick >= (state.takeoff_min_tick or 0))
    end

    if is_ready then
      state.is_taking_off = nil
      state.takeoff_until_tick = nil
      state.takeoff_min_tick = nil
      state.takeoff_started_tick = nil
      if common_vehicle.restore_base_friction then
        common_vehicle.restore_base_friction(vehicle, state)
      end
      return false
    end

    return true
  end

  
  common_vehicle.check_helicopter_landing = function(vehicle, state, player_or_index, flags)
    if not is_helicopter_entity(vehicle) then return false end

    
    if flags and flags.player_override then return false end
    if state and state.has_player_driver then return false end
    local driver = vehicle.get_driver()
    if driver and driver.valid and not (AD and AD.is_dummy and AD.is_dummy(driver)) then
      return false
    end

    
    if not (flags and (flags.force_land or flags.idle_cleanup)) then
      if state and state.land_not_before_tick and game.tick < state.land_not_before_tick then
        return false
      end
    end

    
    local is_airborne = false
    if remote.interfaces["HelicopterRevival"] and remote.interfaces["HelicopterRevival"]["is_airborne"] then
      local ok, res = pcall(function()
        return remote.call("HelicopterRevival", "is_airborne", vehicle)
      end)
      if ok and res then
        is_airborne = true
      end
    else
      is_airborne = (vehicle.type == "car" and vehicle.friction_modifier and vehicle.friction_modifier <= 1.0) or (state and state.is_taking_off)
    end

    if not is_airborne then return false end

    if remote.interfaces["HelicopterRevival"] and remote.interfaces["HelicopterRevival"]["land"] then
      local ok, res = pcall(function()
        return remote.call("HelicopterRevival", "land", vehicle)
      end)
      if ok and res then
        if state then
          state.is_taking_off = nil
          state.takeoff_until_tick = nil
          state.takeoff_min_tick = nil
          state.takeoff_started_tick = nil
        end
        if vehicle and vehicle.valid then
          vehicle.speed = 0
        end

        local p = (type(player_or_index) == "number" and game.players[player_or_index]) or player_or_index
        if not (p and p.valid) then
          p = (state and state.owner and game.players[state.owner]) or vehicle.last_user or (game.players and game.players[1])
        end
        if p and p.valid and p.create_local_flying_text then
          p.create_local_flying_text{
            position = vehicle.position,
            text = {"AUTODRIVE-messages.heli-landing-started"},
            color = {r = 0.4, g = 0.8, b = 1.0}
          }
        end
        return true
      end
    end

    return false
  end

end
