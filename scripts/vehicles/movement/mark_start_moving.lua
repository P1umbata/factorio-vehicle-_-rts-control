local acceleration = defines.riding.acceleration
local direction = defines.riding.direction

return function(common_vehicle)
common_vehicle.mark_start_moving = function(vehicle)
  AD.entered_function({vehicle})

  
                        
  
    
    
    

    
    
    
      
      
        
        
        
      
    
      
      
    

    
    
      
      
    
      
    

  
    
  

  AD.assert(vehicle, "LuaEntity", "vehicle")
  if not vehicle.valid then
    AD.entered_function(AD.EMPTY_TAB, "leave", "not a valid vehicle")
    return
  end

  local id = vehicle.valid and vehicle.unit_number
  local state = id and mod.vehicles[id]
  AD.writeDebugNewBlock("Is %s based on a supported prototype?",
                        {AD.argprint(vehicle)})


  local add

  AD.writeDebugNewBlock("Is %s controlled by Autodrive?", {AD.argprint(vehicle)})
  if state then
    AD.writeDebug("Yes! Add marker for raised_event?")
    if state.speed_data and not state.speed_data.raised_event then
      AD.writeDebug("Yes!")
      state.speed_data.raised_event = true
      add = true
    else
      AD.writeDebug("No: already marked!")
    end

  elseif AD_vehicle.is_autodrive_vehicle(vehicle) then
    AD.writeDebug("No: but it's of a supported type!")
    add = true
  else
    AD.writeDebug("No!")
  end

  AD.writeDebugNewBlock("Add %s to mod.start_autodriving?", {AD.argprint(vehicle)})
  if add then
    AD.writeDebug("Yes!")
    mod.start_autodriving[id] = vehicle
  else
    AD.writeDebug("No!")
  end

  AD.entered_function("leave")
end





end
