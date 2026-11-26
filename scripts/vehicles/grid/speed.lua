return function(common_vehicle)
  
  common_vehicle.get_max_speed = function(vehicle)
    if not (vehicle and vehicle.valid) then return 0 end

    
    local train = vehicle.train
    if train and train.valid then
      return (train.speed >= 0) and train.max_forward_speed or train.max_backward_speed
    end

    local pdata = common_vehicle.master_get_prototype_data and common_vehicle.master_get_prototype_data(vehicle)
    local is_flying = (pdata and pdata.is_flying) or (common_vehicle.is_flying_vehicle and common_vehicle.is_flying_vehicle(vehicle))
    local is_raven = vehicle.name and (vehicle.name:find("raven2") ~= nil)
    local state = mod.vehicles and mod.vehicles[vehicle.unit_number]
    local is_taking_off = state and state.is_taking_off
    if is_flying or is_raven or is_taking_off then
      return 1000.0 / 216.0
    end

    local max_speed = (mod.settings and mod.settings.vehicle_max_speed_tiles)
                   or ((mod.settings and mod.settings.vehicle_max_speed) and (mod.settings.vehicle_max_speed / 216.0))
                   or (100.0 / 216.0)

    local state = mod.vehicles and mod.vehicles[vehicle.unit_number]
    if state and state.speed_data then
      state.speed_data.speed = max_speed
    end

    return max_speed
  end
end
