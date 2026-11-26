


return function(driving)

  
  
  
  
  
  
  
  driving.tick_vehicle = function(state)
    
    if AD.is_debug then
      AD.entered_function({state})
      AD.assert(state, "table", "vehicle state")
    end

    
    local vehicle = state.entity
    if AD.is_debug then
      AD.show("vehicle", vehicle)
    end

    
    if vehicle and vehicle.valid then
      state.last_position = vehicle.position
      state.last_surface = vehicle.surface
      state.last_force = vehicle.force
      state.entity_name = vehicle.name
    end

    
    if not (vehicle and vehicle.valid) then
      
      local is_raven_trans = (state.is_taking_off or (state.entity_name and state.entity_name:find("raven2")))
      if is_raven_trans then
        local surf = state.last_surface or (state.surface) or (game.surfaces[state.surface_index or 1])
        local check_pos = state.last_position or state.runway_end or state.position
        if surf and surf.valid and check_pos then
          local target_name = (state.entity_name == "raven2-2") and "raven2-1" or "raven2-2"
          local found = surf.find_entities_filtered{
            name = target_name,
            position = check_pos,
            radius = 4.0,
            force = state.last_force or (state.force)
          }
          if found and #found > 0 then
            local new_raven = found[1]
            if new_raven and new_raven.valid and AD_vehicle and AD_vehicle.on_entity_replaced then
              AD_vehicle.on_entity_replaced({
                new_entity = new_raven,
                old_entity_unit_number = state.id
              })
              return
            end
          end
        end
      end

      if AD.is_debug then
        AD.writeDebug("Must remove entry for vehicle %s!", {state.id})
      end
      
      AD_vehicle.remove_vehicle(state)
      if AD.is_debug then
        AD.entered_function(AD.EMPTY_TAB, "leave", "valid vehicle")
      end
      return
    end

    
    if state.sep and state.sep.repath_tick and driving.separation
       and driving.separation.check_route_limbo and driving.separation.check_route_limbo(state, vehicle) then
      return
    end

    
    if driving.handle_player_override and driving.handle_player_override(state, vehicle) then
      if AD.is_debug then
        AD.entered_function(AD.EMPTY_TAB, "leave", "player WASD override hijacked vehicle control")
      end
      return
    end

    
    local v_driver = vehicle.get_driver()
    if v_driver and v_driver.valid and v_driver.name and v_driver.name:find("%-_%-") then
      if AD.is_debug then
        AD.entered_function(AD.EMPTY_TAB, "leave", "external AI driver active in vehicle")
      end
      return
    end

    
    if driving.handle_arrived_stopping then
      driving.handle_arrived_stopping(state, vehicle)
    end

    
    if driving.is_vehicle_idle and driving.is_vehicle_idle(state, vehicle) then
      return
    end

    
    if driving.check_wait_conditions and driving.check_wait_conditions(state, vehicle) then
      return
    end

    
    if state.is_patrol and not state.patrol_finalized and AD_path and AD_path.check_patrol_finalization then
      AD_path.check_patrol_finalization(state, vehicle)
    end

    
    if driving.handle_aura_and_nudges and driving.handle_aura_and_nudges(state, vehicle) then
      return
    end

    
    if driving.handle_shadow_timers then
      driving.handle_shadow_timers(state, vehicle)
    end

    
    local is_air_or_spider = (AD_vehicle and AD_vehicle.is_flying_or_spider and AD_vehicle.is_flying_or_spider(vehicle))
      or (vehicle.type == "spider-vehicle")
      or (state and (state.is_spider or state.movement_type == "flying" or state.movement_type == "spider"))

    
    if not is_air_or_spider and (game.tick + vehicle.unit_number) % 20 == 0 then
      driving.handle_stuck_detection(state, vehicle)
    end

    
    if (state.follow or state.follow_vehicle_id) and AD_sensors and AD_sensors.follow and AD_sensors.follow.check_follow then
      AD_sensors.follow.check_follow(state)
    end

    
    if state.repath_after_tick and AD_path and AD_path.check_delayed_repath then
      if AD_path.check_delayed_repath(state, vehicle) then
        return
      end
    end

    
    local d = state.occupants and state.occupants.dummy
    local is_unseated_by_hover = mod.unseated_by_hover and mod.unseated_by_hover[vehicle.unit_number]
    if not (d and d.valid) and not is_unseated_by_hover and AD_vehicle and AD_vehicle.update_vehicle_dummy then
      AD_vehicle.update_vehicle_dummy(vehicle, state)
    end

    
    if not state.path then
      if driving.handle_pathless_vehicle then
        driving.handle_pathless_vehicle(state, vehicle)
      end
      return
    end

    
    if state.drive_mode == "convoy" and driving.convoy and driving.convoy.tick_vehicle then
      driving.convoy.tick_vehicle(state, vehicle)
    end

    
    if driving.handle_navigation(state, vehicle) then
      if AD.is_debug then
        AD.entered_function(AD.EMPTY_TAB, "leave", "navigation step done")
      end
      return
    end

    if AD.is_debug then
      AD.entered_function("leave")
    end
  end
end
