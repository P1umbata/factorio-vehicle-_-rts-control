local acceleration = defines.riding.acceleration
local direction = defines.riding.direction

return function(common_vehicle)
common_vehicle.brake = function(state_or_vehicle, flags)
  AD.entered_function({state_or_vehicle, flags})

  local vehicle, state
  if state_or_vehicle.object_name then
    vehicle = state_or_vehicle
    state = vehicle.valid and mod and mod.vehicles and mod.vehicles[vehicle.unit_number]
  else
    state = state_or_vehicle
    vehicle = state and state.entity
  end

  if AD_driving and AD_driving.master_brake_to_speed then
    AD_driving.master_brake_to_speed(state, vehicle, 0.0, nil, false, flags)
  elseif common_vehicle.check_riding_state then
    common_vehicle.check_riding_state(state_or_vehicle, "braking", flags)
  end

  AD.entered_function("leave")
end




end
