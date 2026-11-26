


return function(common_vehicle)

  
  common_vehicle.apply_obstacle_repulsion_aura = function(state)
    if common_vehicle.apply_vehicle_separation_aura then
      return common_vehicle.apply_vehicle_separation_aura(state)
    end
  end

  common_vehicle.apply_stuck_aura = common_vehicle.apply_obstacle_repulsion_aura

  common_vehicle.apply_water_unstick_aura = function(state)
    if common_vehicle.apply_vehicle_separation_aura then
      if state then
        state.hot_aura_ticks = math.max(state.hot_aura_ticks or 0, 60)
        state.aura_override_ticks = math.max(state.aura_override_ticks or 0, 15)
      end
      return common_vehicle.apply_vehicle_separation_aura(state)
    end
    return false
  end

  common_vehicle.execute_rescue_maneuver = function(state)
    if state then
      state.hot_aura_ticks = 60
      state.aura_override_ticks = 20
      state.riding_state = { acceleration = defines.riding.acceleration.reversing, direction = defines.riding.direction.straight }
    end
    if common_vehicle.apply_vehicle_separation_aura then
      common_vehicle.apply_vehicle_separation_aura(state)
    end
  end

  common_vehicle.find_rescue_position_for_vehicle = function(vehicle, mtype)
    return vehicle and vehicle.position or nil
  end

  common_vehicle.major_rescue_jump = common_vehicle.execute_rescue_maneuver

end
