

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end


AD.entered_file()


AD.writeDebugNewBlock("Looking for vehicles with grid.equipment!")
local vehicle, equipped
for s, state in pairs(storage.vehicles or AD.EMPTY_TAB) do
  vehicle = state.entity
  if vehicle and vehicle.valid and vehicle.grid and vehicle.grid.valid then
    AD.writeDebug("Checking grid of %s for fuelable equipment!",
                  {AD.argprint(vehicle)})
    equipped = {}
    for e, equipment in pairs(vehicle.grid.equipment or AD.EMPTY_TAB) do
      if equipment.burner then
        AD.writeDebug("Adding %s!", {AD.argprint(equipment)})
        table.insert(equipped, equipment)
      end
    end
    state.fuelable_equipment = next(equipped) and equipped
  else
    AD.writeDebug("Ignoring %s!", {AD.argprint(vehicle)})
  end
end



AD.entered_file("leave")
