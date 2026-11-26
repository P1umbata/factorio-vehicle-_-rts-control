AD.entered_file()














local name_filters = {}
local vehicles = AD.vehicle_prototypes_map
AD.show("AD.vehicle_prototypes_map", vehicles)

local bl_map
if data and data.raw["mod-data"] and data.raw["mod-data"][AD.mod_data_name] then
  bl_map = data.raw["mod-data"][AD.mod_data_name].data and data.raw["mod-data"][AD.mod_data_name].data.autopilot_blacklist_map
end

for proto_type, proto_names in pairs(vehicles) do
  for proto_name, p in pairs(proto_names) do
    local is_blacklisted = bl_map and bl_map[proto_type] and bl_map[proto_type][proto_name]
    if not is_blacklisted then
      AD.writeDebug("Adding %s to selection-tool name filters.",
                    {AD.enquote(proto_name)})
      table.insert(name_filters, proto_name)
    else
      AD.writeDebug("Excluding %s from autopilot selection tool.",
                    {AD.enquote(proto_name)})
    end
  end
end


if mods[AD.shortwave_name] then
  AD.writeDebug("Adding %s to selection-tool name filters.",
                {AD.enquote(AD.shortwave_radio_name)})
  table.insert(name_filters, AD.shortwave_radio_name)
end
AD.show("name_filters", name_filters)






local remote_control = data.raw[AD.remote_control_type][AD.remote_control_name]

if remote_control then
  local modes = {"select", "alt_select", "super_forced_select"}
  for m, mode in pairs(modes) do
    remote_control[mode].entity_filters = name_filters
    remote_control[mode].entity_type_filters = nil
    AD.modified_msg(mode..".entity_filters", remote_control)
  end
end

for i = 1, 9 do
  local num_rc = data.raw[AD.remote_control_type][AD.remote_control_name .. "-" .. i]
  if num_rc then
    local modes = {"select", "alt_select", "super_forced_select"}
    for m, mode in pairs(modes) do
      num_rc[mode].entity_filters = name_filters
      num_rc[mode].entity_type_filters = nil
      AD.modified_msg(mode..".entity_filters", num_rc)
    end
  end
end



AD.entered_file("leave")
