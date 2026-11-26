
return function(common_vehicle)
  common_vehicle.store_grid = function(vehicle) return true end
  common_vehicle.store_inventories = function(vehicle) return true end
  common_vehicle.get_grid_sensors = function(grid_id_or_vehicle) return AD.EMPTY_TAB end
end
