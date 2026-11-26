local acceleration = defines.riding.acceleration
local direction = defines.riding.direction

return function(common_vehicle)
common_vehicle.stop = function(state_or_vehicle)
  AD.entered_function({state_or_vehicle})

  AD.assert(state_or_vehicle, {"LuaEntity", "table"}, "vehicle state or entity")

  local vehicle, state
  if state_or_vehicle.object_name then
    AD.writeDebug("Got vehicle!")
    vehicle = state_or_vehicle
    state = vehicle.valid and mod.vehicles[vehicle.unit_number]
  else
    AD.writeDebug("Got state!")
    state = state_or_vehicle
    vehicle = state.entity
  end
AD.show("vehicle", vehicle)

  if not (vehicle and vehicle.valid) then
    AD.arg_err(vehicle, "vehicle")
  end

  if not common_vehicle.is_autodrive_vehicle(vehicle) then
    local msg = AD.argprint(vehicle).." is not of a prototype we care about"
    AD.entered_function(AD.EMPTY_TAB, "leave", msg)
    return
  end

  
  if vehicle.type == "car" then
    local mtype = common_vehicle.master_get_vehicle_movement_type and common_vehicle.master_get_vehicle_movement_type(vehicle) or "ground"
    if mtype == "flying" then
      if AD_driving and AD_driving.master_hold_vehicle_stop then
        AD_driving.master_hold_vehicle_stop(state, vehicle, true)
      else
        vehicle.speed = 0
        pcall(function() vehicle.friction_modifier = 50.0 end)
      end
    else
      vehicle.speed = 0
      if common_vehicle.restore_base_friction then
        common_vehicle.restore_base_friction(vehicle, state)
      end
    end
    local driver = vehicle.get_driver()
    local has_real_driver = driver and driver.valid and not (AD and AD.is_dummy and AD.is_dummy(driver))
    local hold_accel = (has_real_driver and vehicle.speed == 0) and acceleration.nothing or acceleration.braking

    vehicle.riding_state = {
      acceleration = hold_accel,
      direction = direction.straight
    }
    if state and has_real_driver and vehicle.speed == 0 then
      state.riding_state = nil
    end
    AD.writeDebug("Stopped %s with active brake!", {AD.argprint(vehicle)})
  
  else
    
    AD.writeDebug("Stopping spider-vehicle!")
    common_vehicle.clear_autopilot_destinations(state)
    vehicle.stop_spider()

    
    AD_sensors.follow.check_spider_following(state)
    AD.writeDebug("Stopped %s!", {AD.argprint(vehicle)})
  end

  AD.entered_function("leave")
end




end
