

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end




local vehicle, equipped
for s, state in pairs(storage.vehicles or AD.EMPTY_TAB) do
  vehicle = state.entity
  if vehicle and vehicle.valid and vehicle.grid and vehicle.grid.valid then
    equipped = {}
    for e, equipment in pairs(vehicle.grid.equipment or AD.EMPTY_TAB) do
      if equipment.burner then
        table.insert(equipped, equipment)
      end
    end
    state.fuelable_equipment = next(equipped) and equipped
end
end


