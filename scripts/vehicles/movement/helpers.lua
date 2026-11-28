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


common_vehicle.check_riding_state = function(car_or_state, accel, flags)

  
  
  local car, reason = get_car(car_or_state)
  if reason then
    return
  end

  
  
  
  local target_accel = acceleration[accel]

  
  local allow_other_acc = flags and flags.allow_other_acceleration

  
  
  
  local allow_other_dir = flags and flags.allow_other_direction

  
  local rs = car.riding_state

  
  accel = allow_other_acc and rs.acceleration or acceleration[accel]

  local dir = allow_other_dir and rs.direction or direction.straight

  
  local accel_differs = (rs.acceleration ~= target_accel)
  local dir_differs = (rs.direction ~= direction.straight)

  if accel_differs or dir_differs then
    car.riding_state = {acceleration = accel, direction = dir}

    local state = mod.vehicles[car.unit_number]
    if state then
      state.last_autodrive_rs = {acceleration = accel, direction = dir}
    end

    
    
    local keep_path = flags and flags.ignore_path

    local state = mod.vehicles[car.unit_number]

    
    if (not keep_path) and state and state.path and dir ~= direction.straight then
      AD_path.remove_path(state, {"AUTODRIVE-messages.cancelled-path"})
      AD_vehicle.remove_vehicle(state)
    end
  end

end

end
