AD.entered_file()



AD.writeDebugNewBlock("%s Modify our vehicle prototypes", {stage})
local vehicle, fuel_size, burnt_size, ammo_size, trunk_size, trash_size

for p_type, protos in pairs(AD.vehicle_prototypes_map) do
  AD.show(p_type, protos)
  for p_name, p in pairs(protos) do
    vehicle = data.raw[p_type][p_name]
    AD.show("vehicle", AD.argprint(vehicle))

    if vehicle then
      
      AD.writeDebugNewBlock("%s Make %s a military target?",
                            {stage, AD.argprint(vehicle)})
      if vehicle.is_military_target then
        AD.writeDebug("No: %s already is a military target!",
                      {AD.argprint(vehicle)})
      else
        vehicle.is_military_target = true
        AD.modified_msg("is_military_target", vehicle, "Added")
      end
    end
  end
end


AD.entered_file("leave")
