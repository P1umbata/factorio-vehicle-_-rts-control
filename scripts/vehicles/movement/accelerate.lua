local acceleration = defines.riding.acceleration
local direction = defines.riding.direction

return function(common_vehicle)
common_vehicle.accelerate = function(state_or_vehicle, flags)
  AD.entered_function({state_or_vehicle, flags})

  common_vehicle.check_riding_state(state_or_vehicle, "accelerating", flags)

  AD.entered_function("leave")
end




end
