

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end






local vehicles, driver
for s, surface in pairs(game.surfaces) do
  vehicles = surface.find_entities_filtered({type = AD.vehicle_types})
  for v, vehicle in pairs(vehicles) do
    if vehicle and vehicle.valid then
      driver = vehicle.get_driver()
      if driver and driver.valid and driver.name == AD.dummy_passenger_name then
        driver.destroy()
      end
    end
  end
end


