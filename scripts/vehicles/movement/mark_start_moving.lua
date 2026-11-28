local acceleration = defines.riding.acceleration
local direction = defines.riding.direction

return function(common_vehicle)
common_vehicle.mark_start_moving = function(vehicle)

  
    
    

    
    
      
        
        
      
    
      
    

    
      
    
    

  
  

  if not vehicle.valid then
    return
  end

  local id = vehicle.valid and vehicle.unit_number
  local state = id and mod.vehicles[id]

  local add

  if state then
    if state.speed_data and not state.speed_data.raised_event then
      state.speed_data.raised_event = true
      add = true
end

  elseif AD_vehicle.is_autodrive_vehicle(vehicle) then
    add = true
end

  if add then
    mod.start_autodriving[id] = vehicle
end

end




end
