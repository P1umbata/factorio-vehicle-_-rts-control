

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end






storage.grid_vehicle_map = {}
local grids = storage.grid_vehicle_map


  

  
  
    
    
    

    
      
      

      
                    
      
        
        
        
      
        
      

      
      
        
        
        
      
        
      
    
  
    
  



local vehicles = {}
do
  
  local names = {}
  for f, f_data in pairs(storage.prototypes.vehicles.event_filters or AD.EMPTY_TAB) do
    if f_data.name and prototypes.entity[f_data.name] then
      table.insert(names, f_data.name)
    end
  end

  for s, surface in pairs(game.surfaces) do
    for v, vehicle in pairs(surface.find_entities_filtered({name = names})) do
      table.insert(vehicles, vehicle)
    end
  end
end

local grid, g_id, g_data, state
for v, vehicle in pairs(vehicles) do
  state = storage.vehicles[vehicle.unit_number]

  grid = vehicle and vehicle.valid and vehicle.grid

  
  if grid and grid.valid then
    g_id = grid.unique_id
    grids[g_id] = {entity = vehicle}
    if state then
      state.grid_id = g_id

      g_data = grids[g_id]

      
      if state.fuelable_equipment then
        g_data.fuelable_equipment = table.deepcopy(state.fuelable_equipment)
        state.fuelable_equipment = nil
end

      
      if state.sensors then
        g_data.sensors = table.deepcopy(state.sensors)
        state.sensors = nil
end
end

  
  
  elseif state then
    state.grid_id = nil
    state.fuelable_equipment = nil
    state.sensors = nil

  
end
end


