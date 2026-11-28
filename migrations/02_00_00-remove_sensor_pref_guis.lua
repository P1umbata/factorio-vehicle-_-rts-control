

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end








local prefs

for p, p_data in pairs(storage.player_data or AD.EMPTY_TAB) do
  prefs = p_data.sensor_preferences
  if prefs then
    AD_gui_vehicles_sensors.remove_gui(p)

end
end


