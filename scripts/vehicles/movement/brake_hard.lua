local acceleration = defines.riding.acceleration
local direction = defines.riding.direction

return function(common_vehicle)
common_vehicle.brake_hard = function(state_or_vehicle, flags)

  
  
  local car, reason = common_vehicle.get_car(state_or_vehicle)
  if reason then
    return
  end

  local state = car.valid and mod and mod.vehicles and mod.vehicles[car.unit_number]
  if AD_driving and AD_driving.master_brake_to_speed then
    AD_driving.master_brake_to_speed(state, car, 0.0, nil, true, flags)
  else
    common_vehicle.brake(car, flags)
  end

end



end
