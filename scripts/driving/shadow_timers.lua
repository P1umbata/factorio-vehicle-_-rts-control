


return function(driving)

  
  
  
  
  
  
  
  
  
  driving.handle_shadow_timers = function(state, vehicle)
    
    if state.small_turn_ticks and state.small_turn_ticks > 0 then
      
      state.small_turn_ticks = state.small_turn_ticks - 1
      
      if state.small_turn_ticks == 0 then
        
        state.small_turn_ticks = nil
        
        if vehicle.type == "car" and vehicle.valid and vehicle.riding_state then
          
          local cur_accel = vehicle.riding_state.acceleration
          
          vehicle.riding_state = {
            acceleration = cur_accel,
            direction = defines.riding.direction.straight
          }
          
          if state.riding_state then
            state.riding_state.direction = defines.riding.direction.straight
          end
        end
      end
    end

    
    if state.short_acceleration_ticks and state.short_acceleration_ticks > 0 then
      
      state.short_acceleration_ticks = state.short_acceleration_ticks - 1
      
      if state.short_acceleration_ticks == 0 then
        
        state.short_acceleration_ticks = nil
        
        if vehicle.type == "car" and vehicle.valid and vehicle.riding_state then
          
          local cur_dir = vehicle.riding_state.direction
          
          vehicle.riding_state = {
            acceleration = defines.riding.acceleration.nothing,
            direction = cur_dir
          }
          
          if state.riding_state then
            state.riding_state.acceleration = defines.riding.acceleration.nothing
          end
        end
      end
    end
  end

end
