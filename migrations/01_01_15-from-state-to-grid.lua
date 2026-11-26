

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end


AD.entered_file()


AD.writeDebugNewBlock("Looking for vehicles with sensors and/or grid equipment!")


storage.grid_vehicle_map = {}
local grids = storage.grid_vehicle_map
AD.show("grids", grids)


  

  
  
    
    
    

    
      
      

      
                    
      
        
        
        
      
        
      


      
      
        
        
        
      
        
      
    
  
    
  



local vehicles = {}
do
  
  local names = {}
  for f, f_data in pairs(storage.prototypes.vehicles.event_filters or AD.EMPTY_TAB) do
AD.show(f, f_data)
    if f_data.name and prototypes.entity[f_data.name] then
      table.insert(names, f_data.name)
    end
  end
AD.show("Looking for vehicles with these names", names)

  for s, surface in pairs(game.surfaces) do
    AD.writeDebug("Looking for vehicles on %s!", {AD.argprint(surface)})
    for v, vehicle in pairs(surface.find_entities_filtered({name = names})) do
      AD.writeDebug("Adding %s.", AD.argprint(vehicle))
      table.insert(vehicles, vehicle)
    end
  end
end

local grid, g_id, g_data, state
for v, vehicle in pairs(vehicles) do
  AD.writeDebugNewBlock("Checking %s!", {AD.argprint(vehicle)})
  state = storage.vehicles[vehicle.unit_number]
AD.show("state", state)

  grid = vehicle and vehicle.valid and vehicle.grid
AD.show("grid", grid)

  
  if grid and grid.valid then
    g_id = grid.unique_id
    grids[g_id] = {entity = vehicle}
    AD.writeDebug("Initialized data for %s! Do we have a state?",
                  {AD.argprint(grid)})
    if state then
      AD.writeDebug("Yes: storing grid_id of %s!", {AD.argprint(vehicle)})
      state.grid_id = g_id

      g_data = grids[g_id]

      
      if state.fuelable_equipment then
        AD.writeDebug("Moving records of fuelable equipment from state to grid!")
        g_data.fuelable_equipment = table.deepcopy(state.fuelable_equipment)
        state.fuelable_equipment = nil
      else
        AD.writeDebug("No records of fuelable equipment!")
      end

      
      if state.sensors then
        AD.writeDebug("Moving records of sensors from state to grid!")
        g_data.sensors = table.deepcopy(state.sensors)
        state.sensors = nil
      else
        AD.writeDebug("No records of sensors!")
      end
    else
      AD.writeDebug("No!")
    end

  
  
  elseif state then
    AD.writeDebug("Invalid grid: cleaning records in state!")
    state.grid_id = nil
    state.fuelable_equipment = nil
    state.sensors = nil

  
  else
    AD.writeDebug("Ignoring %s!", {AD.argprint(vehicle)})
  end
end



AD.entered_file("leave")
