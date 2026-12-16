local acceleration = defines.riding.acceleration
local direction = defines.riding.direction

return function(common_vehicle)
common_vehicle.stop = function(state_or_vehicle)

  local vehicle, state
  if state_or_vehicle.object_name then
    vehicle = state_or_vehicle
    state = vehicle.valid and mod.vehicles[vehicle.unit_number]
  else
    state = state_or_vehicle
    vehicle = state.entity
  end

  if not common_vehicle.is_autodrive_vehicle(vehicle) then
    return
  end

  
  if vehicle.type == "car" then
    local mtype = common_vehicle.master_get_vehicle_movement_type and common_vehicle.master_get_vehicle_movement_type(vehicle) or "ground"
    if mtype == "flying" then
      if AD_driving and AD_driving.master_hold_vehicle_stop then
        AD_driving.master_hold_vehicle_stop(state, vehicle, true)
      else
        vehicle.speed = 0
        if vehicle.friction_modifier ~= 50.0 then
          vehicle.friction_modifier = 50.0
        end
      end
    else
      vehicle.speed = 0
      if common_vehicle.restore_base_friction then
        common_vehicle.restore_base_friction(vehicle, state)
      end
    end
    local driver = vehicle.get_driver()
    local has_real_driver = driver and driver.valid and not (AD and AD.is_dummy and AD.is_dummy(driver))
    local hold_accel = (has_real_driver and vehicle.speed == 0) and acceleration.nothing or acceleration.braking

    vehicle.riding_state = {
      acceleration = hold_accel,
      direction = direction.straight
    }
    if state then
      state.last_autodrive_rs = (has_real_driver and vehicle.speed == 0) and nil or vehicle.riding_state
      state.steering_direction = nil
      state.steering_needs_crawl = nil
      state.is_turning_in_place = nil
      if has_real_driver and vehicle.speed == 0 then
        state.riding_state = nil
      end
    end
  
  else
    
    if AD_driving and AD_driving.master_clear_spider_ring_stickers then
      AD_driving.master_clear_spider_ring_stickers(vehicle, state)
    end
    common_vehicle.clear_autopilot_destinations(state)
    vehicle.stop_spider()

    
    AD_sensors.follow.check_spider_following(state)
  end

end



end
