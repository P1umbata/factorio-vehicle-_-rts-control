


local proto
for p_type, protos in pairs(AD.vehicle_prototypes_map) do
  for p_name, p in pairs(protos) do
    proto = data.raw[p_type][p_name]
    if proto then
      proto.has_belt_immunity = true
    end
  end
end


