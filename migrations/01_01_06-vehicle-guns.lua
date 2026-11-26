

if script.mod_name ~= "autodrive" then
  AD.entered_file("leave", "Nothing to do for mod \""..script.mod_name.."\"!")
  return
end


AD.entered_file()







AD.writeDebugNewBlock("Looking for researched techs that affect shooting speed!")
for f_name, f_data in pairs(storage.force_data or AD.EMPTY_TAB) do
  AD.writeDebug("Checking technologies of force %s.", {AD.enquote(f_name)})
  for t, tech in pairs(game.forces[f_name].technologies) do
    if tech.researched and AD_force.check_shooting_speed_effects then
      AD_force.check_shooting_speed_effects(tech)
    end
  end
AD.show("f_data", f_data)
end



AD.writeDebugNewBlock("Removing gun data from vehicles!")
for s, state in pairs(storage.vehicles or AD.EMPTY_TAB) do
  if state.gun then
    AD.writeDebug("Removing %s from data of %s.",
                  {AD.argprint(state.gun), AD.argprint(state.entity)})
    state.gun = nil
  end
end



AD.entered_file("leave")
