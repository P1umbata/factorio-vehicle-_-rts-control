





return function(driving)

  
  
  
  
  
  
  
  
  
  
  
  
  
  driving.master_get_turn_profile = function(vehicle, state, speed_override, pdata, proto_override)
    local has_override = (speed_override ~= nil) or (proto_override ~= nil)
    local tick = (game and game.tick) or 0
    if not has_override and state and state.turn_profile_cache and state.turn_profile_cache.tick == tick then
      return state.turn_profile_cache
    end

    pdata = pdata
         or (vehicle and vehicle.valid and AD_vehicle and AD_vehicle.master_get_prototype_data and AD_vehicle.master_get_prototype_data(vehicle, state))
         or nil

    local is_spider = (pdata and pdata.is_spider)
                   or (state and state.is_spider)
                   or (vehicle and vehicle.valid and vehicle.type == "spider-vehicle")
                   or false

    local use_proto = (proto_override and proto_override.valid) and proto_override or nil
    local steering_mode = (not use_proto and pdata and pdata.steering_mode) or nil
    local can_turn_in_place = (not use_proto and pdata and pdata.can_turn_in_place) or nil
    if not steering_mode then
      local tank_driving = (not use_proto and pdata and pdata.tank_driving == true) or false
      if not is_spider and not tank_driving then
        local chk_proto = use_proto or (vehicle and vehicle.valid and vehicle.type == "car" and vehicle.prototype) or nil
        if chk_proto and chk_proto.tank_driving == true then
          tank_driving = true
        end
      end
      steering_mode = is_spider and "spider" or (tank_driving and "tank" or "car")
      can_turn_in_place = (steering_mode ~= "car")
    end

    local rot_speed = (use_proto and use_proto.rotation_speed) or (pdata and pdata.rotation_speed) or 0.015
    local omega = (not use_proto and pdata and pdata.turn_rate_rad) or (rot_speed * 2.0 * math.pi)
    local v_eff = math.abs(speed_override or (vehicle and vehicle.valid and vehicle.speed) or 0.0)
    local turn_radius = (steering_mode == "car" and v_eff > 0.0 and omega > 0.0) and (v_eff / omega) or 0.0

    local cruise_speed = 0.0
    if vehicle and vehicle.valid then
      if driving.master_get_vehicle_max_fuel_speed then
        cruise_speed = driving.master_get_vehicle_max_fuel_speed(vehicle, state, use_proto) or 0.0
      elseif AD_vehicle and AD_vehicle.get_max_speed then
        cruise_speed = AD_vehicle.get_max_speed(vehicle) or 0.0
      end
    end
    local cruise_turn_radius = (steering_mode == "car" and cruise_speed > 0.0 and omega > 0.0) and (cruise_speed / omega) or 0.0

    local profile = {
      tick = tick,
      steering_mode = steering_mode,
      rotation_speed = rot_speed,
      turn_rate_rad = omega,
      turn_radius = turn_radius,
      cruise_speed = cruise_speed,
      cruise_turn_radius = cruise_turn_radius,
      can_turn_in_place = (can_turn_in_place == true),
    }

    if not has_override and state then
      state.turn_profile_cache = profile
    end

    return profile
  end

  
  
  
  
  
  
  driving.master_uses_native_steering = function(vehicle, state, pdata)
    if not (vehicle and vehicle.valid and vehicle.type == "car") then
      return false
    end
    if state and state.is_taking_off then
      return false
    end

    pdata = pdata or (AD_vehicle and AD_vehicle.master_get_prototype_data and AD_vehicle.master_get_prototype_data(vehicle, state))
    local mtype = (pdata and pdata.mtype)
               or (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle))
               or "ground"
    return mtype == "flying"
  end

  
  
  
  local function compute_steering_angles(state, vehicle, target_pos)
    local dx = target_pos.x - vehicle.position.x
    local dy = target_pos.y - vehicle.position.y
    local target_orient = (math.atan2(dx, -dy) / (2.0 * math.pi)) % 1.0

    if state and state.sep and state.sep.bias and state.sep.bias ~= 0 and state.sep.tick == game.tick then
      target_orient = (target_orient + state.sep.bias) % 1.0
    end

    local cur_orient = vehicle.orientation or 0.0
    local diff = (target_orient - cur_orient + 0.5) % 1.0 - 0.5
    return target_orient, diff, cur_orient
  end

  
  
  
  
  
  
  
  
  driving.master_compute_native_steering = function(state, vehicle, target_pos, pdata)
    local straight = defines.riding.direction.straight
    if not (vehicle and vehicle.valid and vehicle.position and target_pos and target_pos.x and target_pos.y) then
      return straight, 0.0, false, false
    end

    local _, diff = compute_steering_angles(state, vehicle, target_pos)
    local abs_diff = math.abs(diff)
    local profile = driving.master_get_turn_profile(vehicle, state, nil, pdata)
    local deadband = math.max(0.002, (profile.rotation_speed or 0.015) * 0.5)

    local raw_speed = vehicle.speed or 0.0
    local abs_spd = math.abs(raw_speed)
    local was_turning = (state and state.is_turning_in_place == true)
    local turn_in_place = false
    if profile.can_turn_in_place then
      if (abs_spd <= 0.03 and abs_diff > 0.08) or (was_turning and abs_diff > 0.04) then
        turn_in_place = true
      end
    end

    if abs_diff <= deadband then
      return straight, abs_diff, false, false
    end

    local dir = (diff > 0.0) and defines.riding.direction.right or defines.riding.direction.left
    if profile.steering_mode == "car" and raw_speed < -0.001 then
      dir = (dir == defines.riding.direction.right) and defines.riding.direction.left or defines.riding.direction.right
    end

    local needs_crawl = (profile.steering_mode == "car") and (abs_spd < 0.03)
    return dir, abs_diff, needs_crawl, turn_in_place
  end

  
  
  
  
  
  
  
  driving.master_apply_steering = function(state, vehicle, target_pos, pdata)
    if not (vehicle and vehicle.valid and vehicle.position and target_pos and target_pos.x and target_pos.y) then
      return
    end

    pdata = pdata or (AD_vehicle and AD_vehicle.master_get_prototype_data and AD_vehicle.master_get_prototype_data(vehicle, state))
    local profile = driving.master_get_turn_profile(vehicle, state, nil, pdata)

    
    if profile.steering_mode == "spider" then
      if state then
        state.steering_direction = nil
        state.steering_needs_crawl = nil
        state.is_turning_in_place = nil
      end
      return
    end

    
    if driving.master_uses_native_steering(vehicle, state, pdata) then
      local dir, _, needs_crawl, turn_in_place = driving.master_compute_native_steering(state, vehicle, target_pos, pdata)
      if state then
        state.steering_direction = dir
        state.steering_needs_crawl = needs_crawl
        state.is_turning_in_place = turn_in_place or nil
      end
      return
    end

    
    local mtype = (pdata and pdata.mtype)
               or (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle))
               or "ground"
    local is_takeoff = (state and state.is_taking_off == true)

    
    if profile.can_turn_in_place and (mtype == "ground" or mtype == "amphibious") and not is_takeoff then
      local dir, _, _, turn_in_place = driving.master_compute_native_steering(state, vehicle, target_pos, pdata)
      if turn_in_place then
        local can_turn = driving.separation and driving.separation.can_turn_to
        if dir ~= defines.riding.direction.straight and can_turn then
          local cur_orient = vehicle.orientation or 0.0
          local sign = (dir == defines.riding.direction.right) and 1 or -1
          local step = profile.rotation_speed or 0.015
          local next_orient = (cur_orient + sign * step) % 1.0
          if not can_turn(state, vehicle, next_orient) then
            dir = defines.riding.direction.straight
          end
        end
        if state then
          state.steering_direction = dir
          state.steering_needs_crawl = nil
          state.is_turning_in_place = true
        end
        return
      end
    end

    
    if state then
      state.steering_direction = nil
      state.steering_needs_crawl = nil
      state.is_turning_in_place = nil
    end

    local target_orient, diff, cur_orient = compute_steering_angles(state, vehicle, target_pos)
    local abs_diff = math.abs(diff)
    local min_step = math.max(0.004, profile.rotation_speed or 0.015)
    local max_step = math.max(min_step, (abs_diff > 0.20) and 0.025 or 0.018)
    local turn_step = math.min(abs_diff, math.max(min_step, math.min(max_step, abs_diff * 0.25)))

    local new_orient
    if abs_diff <= 0.006 then
      new_orient = target_orient
    else
      new_orient = (cur_orient + (diff > 0.0 and turn_step or -turn_step)) % 1.0
    end

    local can_turn = driving.separation and driving.separation.can_turn_to
    if can_turn and not can_turn(state, vehicle, new_orient) then
      local half = (cur_orient + (diff > 0.0 and 1 or -1) * turn_step * 0.25) % 1.0
      if can_turn(state, vehicle, half) then
        vehicle.orientation = half
        driving.separation.turned(state, half)
      end
    else
      vehicle.orientation = new_orient
      if driving.separation and driving.separation.turned then
        driving.separation.turned(state, new_orient)
      end
    end
  end

end
