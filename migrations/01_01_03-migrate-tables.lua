

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end


AD.entered_file()






if storage.cars then
  storage.vehicles = table.deepcopy(storage.cars)
  storage.cars = nil
  AD.writeDebug("Moved storage.cars to storage.vehicles!")
end


for v, v_data in pairs(storage.vehicles or AD.EMPTY_TAB) do
  if v_data.car then
    v_data.entity = v_data.car
    v_data.car = nil
    AD.writeDebug("Renamed key for %s (\"car\" --> \"entity\")", {AD.argprint(v_data.entity)})
  end
end


if storage.player_settings then
  storage.player_data = table.deepcopy(storage.player_settings)
  storage.player_settings = nil
  AD.writeDebug("Moved storage.player_settings to storage.player_data!")
end






do
  AD_sensors = AD_sensors or require("__autodrive-fixed__.scripts.sensors")

  local name, vehicle
  local sensor_list = util.list_to_map(AD_sensors.sensor_list)

  for v, v_data in pairs(storage.vehicles or AD.EMPTY_TAB) do
    vehicle = v_data.entity and AD.argprint(v_data.entity) or "vehicle "..v
    if not v_data.sensors then
      AD.writeDebug("Checking %s", {vehicle})
      v_data.sensors = {}

      
        
        
          
          
            
            
            
          
          
            
            
          
        
      
      for key, value in pairs(v_data) do
        name = key:match("^(.+)_sensor$")
        if name then
          
          if sensor_list[name] then
            v_data.sensors[name] = value
            v_data[key] = nil
            AD.writeDebug("Moved %s to vehicles.sensors!", {key})
          
          else
            v_data[key] = nil
            AD.writeDebug("Removed %s sensor (not available in game)!", {key})
          end
        end
      end
    else
      AD.writeDebug("Ignoring %s", {vehicle})
    end
  end
end





do
  local proto_data = {
    "consumption",
    "effectivity",
    "burner_effectivity",
    "weight",
    "friction_force",
    "terrain_friction_modifier",
  }
  local vehicle

  for v, v_data in pairs(storage.vehicles or AD.EMPTY_TAB) do
    vehicle = v_data.entity and AD.argprint(v_data.entity) or "vehicle "..v
    AD.writeDebug("Checking %s", {vehicle})

    for k, key in pairs(proto_data) do
  
  AD.show(k, key)
      if v_data[key] then
        v_data[key] = nil
        AD.writeDebug("Removed storage.vehicles[%s].%s!", {v, key})
      end
    end
  end
end





do
  local force, reason

  for f_name, f_data in pairs(storage.force_data or AD.EMPTY_TAB) do
    force = game.forces[f_name]
    if not (force and force.valid) then
      reason = "not a valid force"
    elseif not next(force.players) then
      reason = "no players on force"
    end

    if reason then
      storage.force_data[f_name] = nil
      AD.writeDebug("Removed data of force %s: %s!", {AD.enquote(f_name), reason})
    else
      AD.writeDebug("Keeping data of force %s!", {AD.enquote(f_name)})
    end
  end
end





for v, v_data in pairs(storage.vehicles or AD.EMPTY_TAB) do
  v_data.tick_distributor = v_data.id % table_size(AD_sensors.sensor_list)
end





do
  local grid, grid_id, vehicle
  storage.grid_vehicle_map = storage.grid_vehicle_map or {}

  for v, v_data in pairs(storage.vehicles or AD.EMPTY_TAB) do
    vehicle = v_data.entity
    grid = vehicle and vehicle.valid and vehicle.grid
    grid_id = grid and grid.valid and grid.unique_id

    if v_data.grid_id ~= grid_id then
      v_data.grid_id = grid_id
      AD.writeDebug("Added grid_id to vehicle data!")
    end

    if grid_id and not storage.grid_vehicle_map[grid_id] then
      
      AD_vehicle.store_grid(vehicle)
      AD.writeDebug("Mapped %s to %s", {AD.argprint(grid), AD.argprint(vehicle)})
    end
  end
end


AD.entered_file("leave")
