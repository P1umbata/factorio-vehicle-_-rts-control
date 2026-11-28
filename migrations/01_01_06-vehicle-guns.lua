

if script.mod_name ~= "autodrive" then
  return
end








for f_name, f_data in pairs(storage.force_data or AD.EMPTY_TAB) do
  for t, tech in pairs(game.forces[f_name].technologies) do
    if tech.researched and AD_force.check_shooting_speed_effects then
      AD_force.check_shooting_speed_effects(tech)
    end
  end
end



for s, state in pairs(storage.vehicles or AD.EMPTY_TAB) do
  if state.gun then
    state.gun = nil
  end
end


