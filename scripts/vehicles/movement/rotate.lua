local acceleration = defines.riding.acceleration
local direction = defines.riding.direction

return function(common_vehicle)
common_vehicle.rotate = function(state_or_vehicle, angle, rot_direction)

  local vehicle = common_vehicle.is_autodrive_vehicle(state_or_vehicle) and
                    state_or_vehicle or state_or_vehicle.entity

  angle = abs(angle) > 1 and angle / 360 or angle
  rot_direction = (not rot_direction or rot_direction >= 0) and 1 or -1

  if vehicle and vehicle.valid then
    local new = math.abs(vehicle.orientation + angle * rot_direction)
    vehicle.orientation = (new < 1) and new or new - 1
  end
end



end
