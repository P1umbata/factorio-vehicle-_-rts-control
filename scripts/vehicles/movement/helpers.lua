local acceleration = defines.riding.acceleration
local direction = defines.riding.direction

return function(common_vehicle)



common_vehicle.get_car = function(state_or_vehicle)

  local car = state_or_vehicle.object_name and state_or_vehicle or
                                                state_or_vehicle.entity

  
  
  local msg
  if not (car and car.valid and car.type == "car") or not common_vehicle.is_autodrive_vehicle(car) then
    msg = true
  end

  
  return car, msg
end
local get_car = common_vehicle.get_car


common_vehicle.is_autodrive_steering = function(state, dir)
  if dir == nil or dir == direction.straight then
    return true
  end
  if not state then
    return false
  end
  if state.steering_direction == dir then
    return true
  end
  if state.last_autodrive_rs and state.last_autodrive_rs.direction == dir then
    return true
  end
  return false
end


common_vehicle.check_riding_state = function(car_or_state, accel, flags)

  
  
  local car, reason = get_car(car_or_state)
  if reason then
    return
  end

  local state = mod.vehicles and mod.vehicles[car.unit_number]
  local driver = car.get_driver()
  local has_real_driver = driver and driver.valid and not (AD and AD.is_dummy and AD.is_dummy(driver))

  
  
  
  local target_accel = acceleration[accel]

  
  local allow_other_acc = flags and flags.allow_other_acceleration

  
  
  local allow_other_dir = (flags and flags.allow_other_direction) and has_real_driver

  
  local rs = car.riding_state

  
  accel = allow_other_acc and rs.acceleration or acceleration[accel]

  local requested_dir = flags and flags.direction
  local target_dir = (requested_dir ~= nil) and requested_dir or direction.straight
  local is_ai_steering = (requested_dir ~= nil)

  local dir = (requested_dir ~= nil) and requested_dir
           or (allow_other_dir and rs.direction or direction.straight)

  
  local accel_differs = (rs.acceleration ~= target_accel)
  local dir_differs = (rs.direction ~= target_dir)

  if accel_differs or dir_differs then
    car.riding_state = {acceleration = accel, direction = dir}

    
    
    local keep_path = flags and flags.ignore_path

    
    
    if (not keep_path) and (not is_ai_steering) and has_real_driver
       and state and state.path and dir ~= direction.straight
       and not common_vehicle.is_autodrive_steering(state, dir) then
      state.last_autodrive_rs = nil
      state.steering_direction = nil
      AD_path.remove_path(state, {"AUTODRIVE-messages.cancelled-path"})
      AD_vehicle.remove_vehicle(state)
    elseif state then
      state.last_autodrive_rs = {acceleration = accel, direction = dir}
    end
  end

end

end
