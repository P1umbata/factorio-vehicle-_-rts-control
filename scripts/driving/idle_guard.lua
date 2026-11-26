


return function(driving)

  
  
  
  
  
  
  
  
  
  
  driving.handle_arrived_stopping = function(state, vehicle)
    if not (state and state.arrived and not state.is_spider and vehicle and vehicle.valid and vehicle.type == "car") then
      return
    end

    local driver = vehicle.get_driver()
    local has_real_driver = driver and driver.valid and not (AD and AD.is_dummy and AD.is_dummy(driver))
    local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle) or "ground"

    if has_real_driver and mtype ~= "flying" then
      if AD_vehicle and AD_vehicle.restore_base_friction then
        AD_vehicle.restore_base_friction(vehicle, state)
      end
    else
      if vehicle.speed ~= 0 then
        if driving and driving.master_hold_vehicle_stop then
          driving.master_hold_vehicle_stop(state, vehicle, true)
        else
          vehicle.speed = 0
        end
      elseif mtype == "flying" and vehicle.type == "car" and vehicle.friction_modifier and vehicle.friction_modifier < 50.0 and not (vehicle.name and vehicle.name:find("raven2")) then
        pcall(function() vehicle.friction_modifier = 50.0 end)
      elseif mtype ~= "flying" and AD_vehicle and AD_vehicle.restore_base_friction then
        AD_vehicle.restore_base_friction(vehicle, state)
      end
    end
  end

  
  
  
  
  
  
  
  
  
  
  
  
  
  driving.is_vehicle_idle = function(state, vehicle)
    local is_active = (state.path and #state.path > 0)
                   or state.goal
                   or state.follow
                   or state.follow_vehicle_id
                   or (state.escort_followers and next(state.escort_followers) ~= nil)
                   or state.is_patrol
                   or state.path_request
                   or state.is_awaiting_engine_path
                   or state.is_awaiting_extension_path
                   or state.is_awaiting_queue
                   or (state.status == "waiting_path")
                   or (state.hot_aura_ticks and state.hot_aura_ticks > 0)
                   or (state.touch_push_ticks and state.touch_push_ticks > 0)
                   or (state.departure_nudge_ticks and state.departure_nudge_ticks > 0)
                   or (state.aura_override_ticks and state.aura_override_ticks > 0)
                   or (state.repath_after_tick and state.repath_after_tick > game.tick)
                   or (state.initial_departure_delay and state.initial_departure_delay > game.tick)
                   or (state.launch_group_id and mod.group_launches and mod.group_launches[state.launch_group_id])
                   or (state.selected ~= nil)
                   or (AD_vehicle and AD_vehicle.is_helicopter_taking_off and AD_vehicle.is_helicopter_taking_off(state, vehicle))
                   or (state.land_not_before_tick and state.land_not_before_tick > game.tick)

    if not is_active then
      if state.thought_corners and AD_sensors and AD_sensors.thought and AD_sensors.thought.destroy_thought then
        AD_sensors.thought.destroy_thought(state)
      end
      if AD.is_debug then
        AD.entered_function(AD.EMPTY_TAB, "leave", "idle stationary vehicle")
      end
      return true
    end

    if AD_sensors and AD_sensors.thought and AD_sensors.thought.tick_thought then
      AD_sensors.thought.tick_thought(vehicle, state)
    end

    return false
  end

end
