


return function(common_vehicle)

  
  
  
  
  
  
  
  
  
  
  
  
  common_vehicle.has_fuel = function(vehicle)
    if not (vehicle and vehicle.valid) then
      return false
    end

    local burner = vehicle.burner
    
    if not burner or not burner.valid then
      return true
    end

    
    if (burner.remaining_burning_fuel and burner.remaining_burning_fuel > 0) or burner.currently_burning ~= nil then
      return true
    end

    
    local fuel_inv = burner.inventory or (vehicle.get_fuel_inventory and vehicle.get_fuel_inventory())
    if fuel_inv and fuel_inv.valid and not fuel_inv.is_empty() then
      return true
    end

    return false
  end

end
