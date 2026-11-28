

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end



mod = storage

for f, force in pairs(game.forces) do
  if force.valid and next(force.players) then
    AD_force.set_shortcut_available(force)
end
end


