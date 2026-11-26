local acceleration = defines.riding.acceleration
local direction = defines.riding.direction

return function(common_vehicle)
common_vehicle.rotate = function(state_or_vehicle, angle, rot_direction)
  AD.entered_function({state_or_vehicle, angle, rot_direction})

  AD.assert(state_or_vehicle, {"LuaEntity", "table"}, "vehicle or vehicle state")
  AD.assert(angle, "number", "angle")
  AD.assert(rot_direction, {"number", "nil"}, "rot_direction or nil")

  local vehicle = common_vehicle.is_autodrive_vehicle(state_or_vehicle) and
                    state_or_vehicle or state_or_vehicle.entity
AD.show("vehicle", vehicle)
AD.show("state_or_vehicle", state_or_vehicle)

  angle = abs(angle) > 1 and angle / 360 or angle
AD.show("angle", angle)
  rot_direction = (not rot_direction or rot_direction >= 0) and 1 or -1
AD.show("rot_direction", rot_direction)

  if vehicle and vehicle.valid then
    local new = math.abs(vehicle.orientation + angle * rot_direction)
    vehicle.orientation = (new < 1) and new or new - 1
AD.show("new vehicle.orientation", vehicle.orientation * 360)
    AD.writeDebug("Rotated %s by %s degrees (%s)!", {
      AD.argprint(vehicle),
      angle*360,
      rot_direction == 1 and "clockwise" or "anti-clockwise"
    })
  end
end




end
