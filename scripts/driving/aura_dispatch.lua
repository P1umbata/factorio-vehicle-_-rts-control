


return function(driving)

  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  driving.handle_aura_and_nudges = function(state, vehicle)
    
    if state.touch_push_ticks and state.touch_push_ticks > 0 then
      state.touch_push_ticks = state.touch_push_ticks - 1
      if state.touch_push_ticks <= 0 then
        state.touch_push_ticks = nil
      end
    end

    
    if state.hot_aura_ticks and state.hot_aura_ticks > 0 then
      state.hot_aura_ticks = state.hot_aura_ticks - 1
      if state.hot_aura_ticks <= 0 then
        state.hot_aura_ticks = nil
      end
    end

    
    if AD_vehicle and AD_vehicle.has_active_aura_goal and AD_vehicle.has_active_aura_goal(state) then
      
      local is_hot = (state.hot_aura_ticks and state.hot_aura_ticks > 0)
                  or (state.touch_push_ticks and state.touch_push_ticks > 0)
                  or (state.stuck_level and state.stuck_level >= 300)
                  or state.is_rescue_routing
      local is_first_tick = (state.last_aura_tick == nil)

      
      if is_hot then
        if AD_vehicle and AD_vehicle.can_run_hot_aura and AD_vehicle.can_run_hot_aura(state, vehicle) then
          state.last_aura_tick = game.tick
          AD_vehicle.apply_vehicle_separation_aura(state)
        end
      
      else
        local is_tick_30 = ((game.tick + vehicle.unit_number) % 30 == 0)
        if is_tick_30 or is_first_tick then
          state.last_aura_tick = game.tick
          AD_vehicle.apply_vehicle_separation_aura(state)
        end
      end
    else
      state.last_aura_tick = nil
    end

    
    if state.aura_override_ticks and state.aura_override_ticks > 0 then
      state.aura_override_ticks = state.aura_override_ticks - 1
      
      local d = state.occupants and state.occupants.dummy
      if not (d and d.valid) and AD_vehicle and AD_vehicle.update_vehicle_dummy then
        AD_vehicle.update_vehicle_dummy(vehicle, state)
      end
      
      if state.riding_state then
        vehicle.riding_state = state.riding_state
        
        if not state.is_rescue_routing then
          return true
        end
      end
    else
      
      state.aura_override_ticks = nil
      if state.riding_state and state.riding_state.acceleration == defines.riding.acceleration.reversing then
        state.riding_state = nil
      end
    end

    
    if state.departure_nudge_ticks and state.departure_nudge_ticks > 0 then
      state.departure_nudge_ticks = state.departure_nudge_ticks - 1
      local n_vec = state.departure_nudge_vec
      local n_step = state.departure_nudge_step or 0.025
      if n_vec and vehicle and vehicle.valid and vehicle.surface and vehicle.surface.valid then
        local v_pos = vehicle.position
        
        local cand_pos = {
          x = v_pos.x + n_vec.x * n_step,
          y = v_pos.y + n_vec.y * n_step
        }
        
        local tile = vehicle.surface.get_tile(cand_pos.x, cand_pos.y)
        local tname = tile and tile.valid and tile.name or ""
        local is_water_or_void = string.find(tname, "water") or string.find(tname, "ocean") or
          string.find(tname, "river") or string.find(tname, "lava") or string.find(tname, "void") or
          string.find(tname, "out-of-map")
        local is_flying = AD_vehicle and AD_vehicle.is_flying_vehicle and AD_vehicle.is_flying_vehicle(vehicle)
        
        local into_vehicle = driving.separation and driving.separation.shift_into_vehicle
        if is_flying or (not is_water_or_void and not (into_vehicle and into_vehicle(vehicle, cand_pos))) then
          vehicle.teleport(cand_pos)
        end
      end
      
      if state.departure_nudge_ticks == 0 then
        state.departure_nudge_ticks = nil
        state.departure_nudge_vec = nil
        state.departure_nudge_step = nil
      end
    end

    return false
  end

end
