

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end


AD.entered_file()



mod = storage



local function get_enemies(force)
  force = AD.ascertain_force(force)

  AD.writeDebugNewBlock("Looking for forces that are enemy of %s?",
                        {AD.argprint(force)})

  local f_data = mod.force_data[force.name]
  f_data.enemy_forces = {}

  for o, other in pairs(game.forces) do
    if force ~= other then
      AD.writeDebugNewBlock("Is %s an enemy?", {AD.argprint(other)})
      if force.is_enemy(other) then
        AD.writeDebug("Yes!")
        table.insert(f_data.enemy_forces, other.name)
      else
        AD.writeDebug("No!")
      end
    end
  end

  AD.writeDebugNewBlock("Does %s have enemies?", {AD.argprint(force)})
  if next(f_data.enemy_forces) then
    AD.writeDebug("Yes: %s. Keeping f_data.enemy_forces!",
                  {table_size(f_data.enemy_forces)})
  else
    AD.writeDebug("No: removing f_data.enemy_forces!")
    f_data.enemy_forces = nil
  end
end



for f_name, f in pairs(mod.force_data or AD.EMPTY_TAB) do
  get_enemies(f_name)
end


AD.entered_file("leave")
