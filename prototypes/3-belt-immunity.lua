AD.entered_file()



local proto
for p_type, protos in pairs(AD.vehicle_prototypes_map) do
  for p_name, p in pairs(protos) do
    proto = data.raw[p_type][p_name]
AD.show("proto", proto)
    if proto then
      proto.has_belt_immunity = true
      AD.modified_msg("belt immunity", proto, "Added")
    end
  end
end


AD.entered_file("leave")
