

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end


AD.entered_file()






AD.writeDebugNewBlock("Looking for players who have a GUI for sensor prefs!")
local prefs

for p, p_data in pairs(storage.player_data or AD.EMPTY_TAB) do
  AD.writeDebugNewBlock("Checking data of player %s!", {p})
  prefs = p_data.sensor_preferences
  if prefs then
    AD.writeDebug("Removing GUI for %s sensor of %s!",
                  {next(prefs), AD.argprint(prefs.entity)})
    AD_gui_vehicles_sensors.remove_gui(p)

  else
    AD.writeDebug("Ignoring player %s!", {p})
  end
end



AD.entered_file("leave")
