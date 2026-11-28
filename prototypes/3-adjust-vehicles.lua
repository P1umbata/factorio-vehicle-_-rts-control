


local vehicle, fuel_size, burnt_size, ammo_size, trunk_size, trash_size

for p_type, protos in pairs(AD.vehicle_prototypes_map) do
  for p_name, p in pairs(protos) do
    vehicle = data.raw[p_type][p_name]

    if vehicle then
      
      if not (vehicle.is_military_target) then
        vehicle.is_military_target = true
      end
    end
  end
end


