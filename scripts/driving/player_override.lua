return function(driving)
  
  
  
  
  
  
  
  driving.handle_player_override = function(state, vehicle)
    if not (state and vehicle and vehicle.valid) then return false end

    local driver = vehicle.get_driver()
    if not (driver and driver.valid) then return false end

    
    if AD.is_dummy(driver) then
      return false
    end

    
    local player = nil
    if driver.object_name == "LuaPlayer" then
      player = driver
    elseif driver.object_name == "LuaEntity" then
      player = driver.player or driver.associated_player
    end
    if player and player.valid and player.render_mode and player.render_mode ~= defines.render_mode.game then
      return false
    end

    
    
    if state.user_order_tick and (game.tick - state.user_order_tick) < 30 then
      return false
    end

    local is_commander = (state.escort_followers and next(state.escort_followers) ~= nil)

    
    
    
    if vehicle.type == "spider-vehicle" or (state and state.is_spider) then
      local rs = driver.riding_state
      local ws = driver.walking_state

      local accel = rs and rs.acceleration
      local dir = rs and rs.direction
      local is_walking = ws and ws.walking

      local is_wasd_input = (accel and accel ~= defines.riding.acceleration.nothing) or
                            (dir and dir ~= defines.riding.direction.straight) or
                            (is_walking == true)

      if is_wasd_input then
        state.pending_stop = nil
        state.has_player_driver = true
        if driving.master_clear_spider_ring_stickers then
          driving.master_clear_spider_ring_stickers(vehicle, state)
        end
        if vehicle.autopilot_destination then
          vehicle.autopilot_destination = nil
        end
        if state.path and #state.path > 0 then
          AD_path.remove_path(state, {"AUTODRIVE-messages.player-driving"}, { brake = false })
        end
        if not is_commander then
          AD_vehicle.remove_vehicle(state, { player_override = true })
        end
        return true
      end

      return false
    end

    
    
    
    local rs = driver.riding_state
    if rs then
      local accel = rs.acceleration
      local dir = rs.direction

      local has_active_autopilot = state.goal or (state.path and #state.path > 0) or state.path_request or
                                   state.is_awaiting_engine_path or state.is_awaiting_extension_path or
                                   state.is_patrol or state.loop_waypoints or state.follow or
                                   state.follow_vehicle_id or state.rescue_target or (state.stuck_ticks and state.stuck_ticks > 0) or
                                   (state.convoy_id ~= nil) or (state.pending_stop ~= nil)

      if has_active_autopilot then
        
        local is_ad_steering = AD_vehicle and AD_vehicle.is_autodrive_steering and AD_vehicle.is_autodrive_steering(state, dir)
        local is_takeover = (dir ~= defines.riding.direction.straight) and not is_ad_steering
        if is_takeover then
          state.pending_stop = nil
          state.last_autodrive_rs = nil
          state.steering_direction = nil
          if vehicle and vehicle.valid and vehicle.type == "car" and AD_vehicle and AD_vehicle.restore_base_friction then
            AD_vehicle.restore_base_friction(vehicle, state)
          end
          AD_path.remove_path(state, {"AUTODRIVE-messages.player-driving"}, { brake = false })
          if is_commander then
            state.has_player_driver = true
            return true
          end
          AD_vehicle.remove_vehicle(state, { player_override = true })
          return true
        end
      else
        
        local speed = math.abs(vehicle.speed or 0)
        local is_wasd = (accel ~= defines.riding.acceleration.nothing) or (dir ~= defines.riding.direction.straight)
        if is_wasd then
          state.pending_stop = nil
          if vehicle and vehicle.valid and vehicle.type == "car" and AD_vehicle and AD_vehicle.restore_base_friction then
            AD_vehicle.restore_base_friction(vehicle, state)
          end
          if is_commander then
            state.has_player_driver = true
            return false
          end
          local is_heli = AD_vehicle and AD_vehicle.is_helicopter_entity and AD_vehicle.is_helicopter_entity(vehicle)
          if speed < 0.01 or is_heli then
            AD_path.remove_path(state, {"AUTODRIVE-messages.player-driving"}, { brake = false })
            AD_vehicle.remove_vehicle(state, { player_override = true })
            return true
          end
        end
      end
    end

    return false
  end
end
