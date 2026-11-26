

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end


AD.entered_file()

mod = storage

for f, force in pairs(game.forces) do
  if force.valid and next(force.players) then
    AD.writeDebugNewBlock("Adjusting shortcut availability for players on force %s!",
                          {AD.argprint(force)})
    AD_force.set_shortcut_available(force)
  else
    AD.writeDebugNewBlock("Ignoring %s: %s!", {
      AD.argprint(force),
      force.valid and "no players" or "force not valid"
    })
  end
end


AD.entered_file("leave")
