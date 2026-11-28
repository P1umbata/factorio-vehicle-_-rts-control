

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end





mod = storage


local function get_enemies(force)
  force = AD.ascertain_force(force)

  local f_data = mod.force_data[force.name]
  f_data.enemy_forces = {}

  for o, other in pairs(game.forces) do
    if force ~= other then
      if force.is_enemy(other) then
        table.insert(f_data.enemy_forces, other.name)
end
    end
  end

  if not (next(f_data.enemy_forces)) then
    f_data.enemy_forces = nil
  end
end


for f_name, f in pairs(mod.force_data or AD.EMPTY_TAB) do
  get_enemies(f_name)
end


