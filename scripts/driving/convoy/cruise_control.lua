



return function(convoy)

  local cached_limits_tick = nil
  local cached_limits = nil

  local function get_cached_limits()
    if cached_limits_tick ~= game.tick or not cached_limits then
      cached_limits_tick = game.tick
      cached_limits = convoy.get_convoy_speed_limits()
    end
    return cached_limits
  end

  
  
  
  convoy.regulate_speed = function(state, vehicle, target_speed, max_speed)
    local convoy_id = state.convoy_id
    local convoy_data = mod.active_convoys and mod.active_convoys[convoy_id]
    if not (convoy_data and convoy_data.status == "cruising") then
      return target_speed
    end

    local n_vehicles = (convoy_data.vehicles and #convoy_data.vehicles) or 1
    if n_vehicles > 8 then
      state._convoy_cached_speed = nil
      return target_speed
    end

    if state.convoy_status == "waiting_launch_turn" then
      return 0.0
    end

    if convoy_data.waypoint_wait_until_tick and convoy_data.waypoint_wait_until_tick > game.tick then
      state._convoy_cached_speed = 0.0
      return 0.0
    end

    local limits = get_cached_limits()
    local cap_100kmh = limits.cap_100kmh
    local cap_80kmh = limits.cap_80kmh

    max_speed = math.min(max_speed, cap_100kmh)
    target_speed = math.min(target_speed, cap_100kmh)

    
    if state.convoy_index == 1 then
      return math.min(target_speed, max_speed * 0.80, cap_80kmh)
    end

    
    local period = math.max(1, math.ceil(n_vehicles / 2))
    local is_my_turn = ((game.tick + (state.convoy_index or 0)) % period == 0)

    
    
    if (not is_my_turn) and state._convoy_cached_speed then
      return math.min(target_speed, max_speed, state._convoy_cached_speed)
    end

    

    
    local final_slot = state.convoy_slot or convoy_data.target
    local dx_slot = vehicle.position.x - final_slot.x
    local dy_slot = vehicle.position.y - final_slot.y
    if (dx_slot * dx_slot + dy_slot * dy_slot) < 400.0 then
      state.convoy_status = "dispersing"
      state._convoy_cached_speed = nil
      return math.min(target_speed, max_speed)
    end

    
    local front_state = state.convoy_front and mod.vehicles[state.convoy_front]
    local front_entity = front_state and front_state.entity

    local front_active = front_entity and front_entity.valid and front_state and (front_state.convoy_status == "cruising" or front_state.convoy_status == "dispersing" or front_state.arrived ~= nil or not front_state.is_driving)
    if front_active then
      local my_pos = vehicle.position
      local front_pos = front_entity.position
      local dx = front_pos.x - my_pos.x
      local dy = front_pos.y - my_pos.y
      local d_sq = dx * dx + dy * dy

      local dist = math.sqrt(d_sq)
      local leader_speed = (front_entity and front_entity.valid and math.abs(front_entity.speed or 0)) or nil
      local master_speed_fn = (AD_driving and AD_driving.master_calculate_cruise_speed)
      local cruise_speed
      if master_speed_fn then
        cruise_speed = master_speed_fn(dist, leader_speed, max_speed, 3.0, 6.5, nil, cap_100kmh, cap_80kmh)
      else
        if d_sq <= 9.0 then
          cruise_speed = 0.0
        elseif d_sq <= 42.25 then
          cruise_speed = math.min(max_speed * 0.80, cap_80kmh)
        else
          cruise_speed = math.min(max_speed, cap_100kmh)
        end
      end
      state._convoy_cached_speed = cruise_speed
      return math.min(target_speed, cruise_speed)
    end

    state._convoy_cached_speed = nil
    return math.min(target_speed, max_speed, cap_100kmh)
  end

end
