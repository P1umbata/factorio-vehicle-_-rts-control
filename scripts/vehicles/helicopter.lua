


return function(common_vehicle)

  local HELI_TAKEOFF_HEIGHT = 2.1
  local HELI_TAKEOFF_TIMEOUT_TICKS = 430
  local HELI_TAKEOFF_FALLBACK_MIN_TICKS = 360
  local HELI_IDLE_LANDING_TICKS = 600

  
  local function is_helicopter_entity(vehicle)
    if not (vehicle and vehicle.valid) then return false end
    local name = vehicle.name
    return name and name:find("heli%-entity%-_%-") ~= nil
  end
  common_vehicle.is_helicopter_entity = is_helicopter_entity

  
  local function query_helicopter_status(vehicle)
    local hr = remote.interfaces["HelicopterRevival"]
    local is_ready = false
    local is_airborne = false
    local heli_state = nil
    local height = 0

    if not hr then
      if vehicle.type == "car" and vehicle.friction_modifier and vehicle.friction_modifier <= 1.0 then
        is_ready = true
        is_airborne = true
      end
      return false, is_ready, is_airborne, heli_state, height
    end

    if hr["get_state"] then
      local ok, res = pcall(remote.call, "HelicopterRevival", "get_state", vehicle)
      if ok and type(res) == "string" then
        heli_state = res
      end
    end
    if hr["get_height"] then
      local ok, res = pcall(remote.call, "HelicopterRevival", "get_height", vehicle)
      if ok and type(res) == "number" then
        height = res
      end
    end
    if hr["is_ready"] then
      local ok, res = pcall(remote.call, "HelicopterRevival", "is_ready", vehicle)
      if ok and res then
        is_ready = true
      end
    end

    if heli_state == "hovering" or (heli_state == "ascend" and height >= HELI_TAKEOFF_HEIGHT) then
      is_ready = true
      is_airborne = true
    elseif heli_state == "ascend" or heli_state == "engineStarting" then
      is_airborne = true
    end

    if not is_airborne and hr["is_airborne"] then
      local ok, res = pcall(remote.call, "HelicopterRevival", "is_airborne", vehicle)
      if ok and res then
        is_airborne = true
      end
    end

    return true, is_ready, is_airborne, heli_state, height
  end

  
  common_vehicle.check_helicopter_takeoff = function(vehicle, player_or_index, state)
    if not is_helicopter_entity(vehicle) then return false end

    state = state or (mod.vehicles and mod.vehicles[vehicle.unit_number])

    local _, is_ready, is_airborne, heli_state = query_helicopter_status(vehicle)

    
    if is_ready then
      if state then
        state.is_taking_off = nil
        state.takeoff_until_tick = nil
        state.takeoff_min_tick = nil
        state.takeoff_started_tick = nil
        state.heli_follow_idle_since = nil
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
        state.heli_follow_idle_since = nil
        state.takeoff_until_tick = state.takeoff_until_tick or (game.tick + HELI_TAKEOFF_TIMEOUT_TICKS)
        state.land_not_before_tick = math.max(state.land_not_before_tick or 0, game.tick + 600)
      end
      return true
    end

    
    local hr = remote.interfaces["HelicopterRevival"]
    if hr and hr["takeoff"] then
      local ok, res = pcall(remote.call, "HelicopterRevival", "takeoff", vehicle)
      if ok and res then
        if state then
          state.is_taking_off = true
          state.heli_follow_idle_since = nil
          state.takeoff_started_tick = game.tick
          state.takeoff_min_tick = game.tick + HELI_TAKEOFF_FALLBACK_MIN_TICKS
          state.takeoff_until_tick = game.tick + HELI_TAKEOFF_TIMEOUT_TICKS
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
    if not is_helicopter_entity(vehicle) then return false end

    local has_hr, is_ready = query_helicopter_status(vehicle)

    if not is_ready then
      if game.tick >= (state.takeoff_until_tick or 0) then
        is_ready = true
      elseif not has_hr then
        is_ready = (vehicle.type == "car" and vehicle.friction_modifier and vehicle.friction_modifier <= 1.0 and game.tick >= (state.takeoff_min_tick or 0))
      end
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

    local has_hr, _, is_airborne, heli_state = query_helicopter_status(vehicle)
    if has_hr then
      if not is_airborne or heli_state == "descend" or heli_state == "engineStopping" or heli_state == "landed" or heli_state == "landedStatic" then
        return false
      end
    else
      is_airborne = is_airborne or (state and state.is_taking_off)
      if not is_airborne then return false end
    end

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

  
  common_vehicle.update_helicopter_idle_landing = function(state, vehicle, player_or_index, is_idle, timeout_ticks)
    if not (state and is_helicopter_entity(vehicle)) then
      return false
    end

    local driver = vehicle.get_driver()
    local has_real_driver = driver and driver.valid and not (AD and AD.is_dummy and AD.is_dummy(driver))
    if not is_idle or state.is_taking_off or state.has_player_driver or has_real_driver then
      state.heli_follow_idle_since = nil
      return false
    end

    if not state.heli_follow_idle_since then
      state.heli_follow_idle_since = game.tick
      return false
    end

    if (game.tick - state.heli_follow_idle_since) >= (timeout_ticks or HELI_IDLE_LANDING_TICKS) then
      return common_vehicle.check_helicopter_landing(vehicle, state, player_or_index, { idle_cleanup = true })
    end
    return false
  end

end
