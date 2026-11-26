

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end


AD.entered_file()




AD.writeDebugNewBlock("Looking for dummy drivers!")

local vehicles, driver
for s, surface in pairs(game.surfaces) do
  AD.writeDebug("Looking for vehicles on %s!", {AD.argprint(surface)})
  vehicles = surface.find_entities_filtered({type = AD.vehicle_types})
  for v, vehicle in pairs(vehicles) do
    if vehicle and vehicle.valid then
      AD.show("Checking vehicle", vehicle)
      driver = vehicle.get_driver()
      if driver and driver.valid and driver.name == AD.dummy_passenger_name then
        AD.writeDebug("Removing %s", AD.argprint(driver))
        driver.destroy()
      end
    end
  end
end


AD.entered_file("leave")
