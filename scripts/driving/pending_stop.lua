


return function(driving)
  local STOP_SPEED_THRESHOLD = 0.005

  local function clear_spider_autopilot(state, vehicle)
    if AD_vehicle and AD_vehicle.clear_autopilot_destinations then
      AD_vehicle.clear_autopilot_destinations(state)
    else
      vehicle.autopilot_destination = nil
    end
    if AD_driving and AD_driving.master_clear_spider_ring_stickers then
      AD_driving.master_clear_spider_ring_stickers(vehicle, state)
    end
    if vehicle.stop_spider then
      vehicle.stop_spider()
    end
  end

  local function finish_stop_cleanup(state, vehicle, stop_info)
    local mode = stop_info and stop_info.mode
    if mode == "clear_orders" then
      if AD_vehicle and AD_vehicle.clear_vehicle_orders then
        AD_vehicle.clear_vehicle_orders(state, { brake = true })
      elseif AD_vehicle and AD_vehicle.reset_vehicle then
        AD_vehicle.reset_vehicle(state)
      end
      if vehicle and vehicle.valid and vehicle.type == "spider-vehicle" then
        vehicle.autopilot_destination = nil
      end
      if AD_gui and AD_gui.update_guis then
        AD_gui.update_guis(state)
      end
    else
      if AD_vehicle and AD_vehicle.reset_vehicle then
        AD_vehicle.reset_vehicle(state)
      end
    end

    if AD_gui_vehicles and AD_gui_vehicles.refresh_activity_states then
      for _, p in pairs(game.connected_players) do
        AD_gui_vehicles.refresh_activity_states(p)
      end
    end
  end

  driving.request_graceful_stop = function(state, mode, player_index)
    if not state then return end
    local vehicle = state.entity
    if not (vehicle and vehicle.valid) then return end

    state.pending_stop = {
      mode = mode or "reset",
      player_index = player_index,
    }

    if vehicle.type == "spider-vehicle" or state.is_spider then
      clear_spider_autopilot(state, vehicle)
    end

    if driving.master_brake_to_speed then
      local _, at_target = driving.master_brake_to_speed(state, vehicle, 0.0, nil, false, { allow_other_direction = false })
      if at_target and math.abs(vehicle.speed or 0) <= STOP_SPEED_THRESHOLD then
        local stop_info = state.pending_stop
        state.pending_stop = nil
        finish_stop_cleanup(state, vehicle, stop_info)
      end
    end
  end

  driving.handle_pending_stop = function(state, vehicle)
    if not (state and state.pending_stop) then return false end
    if not (vehicle and vehicle.valid) then
      state.pending_stop = nil
      return false
    end

    local is_spider = state.is_spider or (vehicle.type == "spider-vehicle")
    if is_spider then
      if vehicle.autopilot_destination ~= nil or (vehicle.autopilot_destinations and #vehicle.autopilot_destinations > 0) then
        clear_spider_autopilot(state, vehicle)
      end
    end

    local at_target = false
    if driving.master_brake_to_speed then
      local _, done = driving.master_brake_to_speed(state, vehicle, 0.0, nil, false, { allow_other_direction = false })
      at_target = done and (math.abs(vehicle.speed or 0) <= STOP_SPEED_THRESHOLD)
    else
      at_target = (math.abs(vehicle.speed or 0) <= STOP_SPEED_THRESHOLD)
    end

    if at_target then
      local stop_info = state.pending_stop
      state.pending_stop = nil
      finish_stop_cleanup(state, vehicle, stop_info)
    end

    return true
  end
end
