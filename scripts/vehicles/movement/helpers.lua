local acceleration = defines.riding.acceleration
local direction = defines.riding.direction

return function(common_vehicle)



common_vehicle.get_car = function(state_or_vehicle)
  AD.entered_function({state_or_vehicle})

  AD.assert(state_or_vehicle, {"LuaEntity", "table"}, "vehicle or vehicle state")

  local car = state_or_vehicle.object_name and state_or_vehicle or
                                                state_or_vehicle.entity
AD.show("car", car)

  
  
  local msg
  if not (car and car.valid and car.type == "car") then
    msg = AD.argprint(car).." is not based on a \"car\" prototype"
  elseif not common_vehicle.is_autodrive_vehicle(car) then
    msg = AD.argprint(car).." is not based on a supported prototype"
  end
AD.show("msg", msg)

  AD.entered_function("leave")
  
  return car, msg
end
local get_car = common_vehicle.get_car



common_vehicle.check_riding_state = function(car_or_state, accel, flags)
  AD.entered_function({car_or_state, accel, flags})

  
  
  local car, reason = get_car(car_or_state)
AD.show("car", car)
AD.show("reason", reason)
  if reason then
    AD.entered_function(AD.EMPTY_TAB, "leave", reason)
    return
  end

  AD.assert(accel, "string", "acceleration mode")
  AD.assert(flags, {"table", "nil"}, "nil or table of flags")

  
  
  
  local target_accel = acceleration[accel]

  
  
  local target_accel_name = (accel == "nothing") and "coasting" or accel

AD.show("target_accel", target_accel_name)
  
  local allow_other_acc = flags and flags.allow_other_acceleration

  
  
  
  local allow_other_dir = flags and flags.allow_other_direction

  
  local rs = car.riding_state




  
  accel = allow_other_acc and rs.acceleration or acceleration[accel]

  local dir = allow_other_dir and rs.direction or direction.straight

  
  local accel_differs = (rs.acceleration ~= target_accel)
  local dir_differs = (rs.direction ~= direction.straight)



  AD.writeDebugNewBlock("Try to switch %s to %s?",
                        {AD.argprint(car), target_accel_name})
  if not (accel_differs or dir_differs) then
    AD.writeDebug("Already %s ...", {target_accel_name})

  else
    if (not accel_differs) or allow_other_acc then
      AD.writeDebug("Keeping current acceleration: %s!",
                    {AD.riding_state.acceleration[accel]})
    else
      AD.writeDebug("Adjusting acceleration.")
    end
    if (not dir_differs) or allow_other_dir then
      AD.writeDebug("Keeping current direction: %s!",
                    {AD.riding_state.direction[dir]})
    else
      AD.writeDebug("Adjusting direction.")
    end
    car.riding_state = {acceleration = accel, direction = dir}
    AD.show("car.riding_state", car.riding_state)

    local state = mod.vehicles[car.unit_number]
    if state then
      state.last_autodrive_rs = {acceleration = accel, direction = dir}
    end

    
    
    local keep_path = flags and flags.ignore_path
    AD.show("keep_path", keep_path)

    local state = mod.vehicles[car.unit_number]
    AD.show("state.path", state and state.path or "no state")


    
    AD.writeDebugNewBlock("Cancel path?")
    if (not keep_path) and state and state.path and dir ~= direction.straight then
      AD.writeDebug("Yes: steering detected, removing vehicle from mod.vehicles!")
      AD_path.remove_path(state, {"AUTODRIVE-messages.cancelled-path"})
      AD_vehicle.remove_vehicle(state)

    else
      AD.writeDebug("No: %s!", {
        (keep_path and "forbidden by flag") or
        (not state and "no state") or
        (not state.path and "no path") or
        "correct direction"
      })
    end
  end

  AD.entered_function("leave")
end


end
