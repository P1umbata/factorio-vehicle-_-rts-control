local acceleration = defines.riding.acceleration
local direction = defines.riding.direction

return function(common_vehicle)
common_vehicle.brake_hard = function(state_or_vehicle, flags)
  AD.entered_function({state_or_vehicle, flags})

  AD.assert(state_or_vehicle, {"LuaEntity", "table"}, "vehicle state or entity")

  
  
  local car, reason = common_vehicle.get_car(state_or_vehicle)
AD.show("car", car)
AD.show("reason", reason)
  if reason then
    AD.entered_function(AD.EMPTY_TAB, "leave", reason)
    return
  end

  AD.writeDebug("Hitting brakes hard on %s!", {AD.argprint(car)})
  local state = car.valid and mod and mod.vehicles and mod.vehicles[car.unit_number]
  if AD_driving and AD_driving.master_brake_to_speed then
    AD_driving.master_brake_to_speed(state, car, 0.0, nil, true, flags)
  else
    common_vehicle.brake(car, flags)
  end

  AD.entered_function("leave")
end




end
