



local RemoteOrders = {}

local function sanitize_position(pos)
  if not pos then return nil end
  if (type(pos) == "userdata" or type(pos) == "table") and pos.valid and pos.position then
    return { x = pos.position.x, y = pos.position.y }
  end
  if type(pos) == "table" then
    local x = pos.x or pos[1]
    local y = pos.y or pos[2]
    if type(x) == "number" and type(y) == "number" then
      return { x = x, y = y }
    end
  end
  return nil
end

local function parse_target(target)
  if not target then return nil end

  
  if (type(target) == "userdata" or type(target) == "table") and target.valid and target.position then
    return { kind = "entity", entity = target, point = { x = target.position.x, y = target.position.y } }
  end

  
  if type(target) == "table" and (target.x or (type(target[1]) == "number" and type(target[2]) == "number")) then
    local single_pt = sanitize_position(target)
    if single_pt then
      return { kind = "point", point = single_pt }
    end
  end

  
  if type(target) == "table" and #target > 0 then
    local points = {}
    for _, item in ipairs(target) do
      local pt = sanitize_position(item)
      if pt then
        table.insert(points, pt)
      end
    end
    if #points > 0 then
      return { kind = "array", points = points }
    end
  end

  local fallback_pt = sanitize_position(target)
  if fallback_pt then
    return { kind = "point", point = fallback_pt }
  end

  return nil
end

local function normalize_vehicles(arg)
  local list = {}
  if not arg then return list end

  local function add_one(v)
    if not v then return end
    local ent = nil
    if type(v) == "number" then
      local st = mod.vehicles and mod.vehicles[v]
      ent = (st and st.entity) or nil
    elseif (type(v) == "userdata" or type(v) == "table") and v.valid then
      ent = v
    end

    if ent and ent.valid then
      local v_id = ent.unit_number
      local state = mod.vehicles and mod.vehicles[v_id]
      if not state and AD_vehicle and AD_vehicle.add_vehicle then
        state = AD_vehicle.add_vehicle({
          entity = ent,
          owner = (ent.last_user and ent.last_user.index) or (game and game.players and game.players[1] and game.players[1].index)
        })
      end
      if state then
        table.insert(list, { vehicle = ent, state = state })
      end
    end
  end

  if type(arg) == "userdata" or (type(arg) == "table" and arg.valid) then
    add_one(arg)
  elseif type(arg) == "number" then
    add_one(arg)
  elseif type(arg) == "table" then
    for _, item in ipairs(arg) do
      add_one(item)
    end
  end

  return list
end

local function prepare_vehicle_order(v_item, is_loop, is_shift)
  local vehicle = v_item.vehicle
  local state = v_item.state

  state.is_driving = false
  state.pending_stop = nil
  state.arrived = nil
  state.follow = nil
  if state.drive_mode == "follow_player" then
    state.drive_mode = nil
  end

  if AD_vehicle and AD_vehicle.check_helicopter_takeoff then
    AD_vehicle.check_helicopter_takeoff(vehicle, nil, state)
  end

  local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle) or "ground"
  if mtype == "water" then
    state.shore_departure_grace_until = game.tick + 60
    state.water_order_tick = game.tick
    state.water_stuck = nil
    state.last_water_goal_check = nil
    state.hot_aura_ticks = nil
    state.aura_override_ticks = nil
    state.rescue_ticks = nil
    state.rescue_target = nil
    state.stuck_points = 0
    state.stuck_ticks = 0
    state.unstick_attempts = 0
    state.severe_stuck = nil
    state.rescue_cycle_count = nil
    state.riding_state = nil
  end

  if AD_driving and AD_driving.reset_stuck then
    AD_driving.reset_stuck(state, vehicle)
  end

  state.last_patrol_click_tick = is_loop and game.tick or nil
  state.patrol_finalized = nil
  state.patrol_remote_released = nil
  state.reached_penultimate_waypoint = nil
  state.is_queue_order = is_shift and true or nil
  state.last_queue_click_tick = is_shift and game.tick or nil
end




RemoteOrders.give_order = function(params)
  if type(params) ~= "table" then
    return false, "Invalid argument: params must be a table"
  end

  local targets_arg = params.vehicles or params.vehicle
  local vehicles = normalize_vehicles(targets_arg)
  if #vehicles == 0 then
    if not targets_arg then
      return false, "Missing 'vehicles' parameter"
    elseif (type(targets_arg) == "userdata" or type(targets_arg) == "table") and targets_arg.valid then
      local has_fuel = AD_vehicle and AD_vehicle.has_fuel and AD_vehicle.has_fuel(targets_arg)
      if not has_fuel then
        return false, "Vehicle '" .. tostring(targets_arg.name) .. "' has no fuel!"
      else
        return false, "Vehicle '" .. tostring(targets_arg.name) .. "' cannot be registered"
      end
    else
      return false, "No valid vehicle entities found"
    end
  end

  local action = string.lower(params.action or "move")
  local queue = (params.queue == true)

  
  if action == "stop" then
    for _, v_item in ipairs(vehicles) do
      v_item.state.follow = nil
      if AD_vehicle and AD_vehicle.clear_vehicle_orders then
        AD_vehicle.clear_vehicle_orders(v_item.state, { brake = true, clear_whole_convoy = true })
      end
      if AD_gui and AD_gui.update_guis then
        AD_gui.update_guis(v_item.state)
      end
    end
    return true
  end

  
  local parsed = parse_target(params.target)
  if not parsed and action ~= "follow" then
    return false, "Missing or invalid target position/entity"
  end

  
  if action == "patrol" then
    local pts = (parsed and parsed.kind == "array" and parsed.points) or { (parsed and parsed.point) }
    if #pts < 1 or not pts[1] then
      return false, "Patrol requires at least 1 destination point"
    end

    for _, v_item in ipairs(vehicles) do
      local state = v_item.state
      local vehicle = v_item.vehicle

      if not queue and AD_vehicle and AD_vehicle.clear_vehicle_orders then
        AD_vehicle.clear_vehicle_orders(state, { brake = false, clear_whole_convoy = true })
      end

      prepare_vehicle_order(v_item, true, false)

      for _, pt in ipairs(pts) do
        if AD_path and AD_path.add_loop_waypoint then
          AD_path.add_loop_waypoint(state, vehicle, pt, vehicle.surface)
        end
      end

      if AD_path and AD_path.finalize_patrol then
        AD_path.finalize_patrol(state, vehicle)
      end
      state.patrol_remote_released = true
    end

    return true
  end

  
  if action == "follow" then
    local leader_ent = (parsed and parsed.kind == "entity" and parsed.entity) or nil
    if not (leader_ent and leader_ent.valid) and game and game.players and #game.players > 0 then
      local first_st = vehicles[1] and vehicles[1].state
      local p_idx = (first_st and first_st.owner) or 1
      leader_ent = game.players[p_idx]
    end

    if not (leader_ent and leader_ent.valid) then
      return false, "Follow action requires target to be a valid LuaEntity or LuaPlayer"
    end

    local p_obj = (leader_ent.object_name == "LuaPlayer" and leader_ent)
               or (leader_ent.player)
               or (leader_ent.associated_player)

    if p_obj then
      local cand_ids = {}
      for _, v_item in ipairs(vehicles) do
        if v_item.vehicle and v_item.vehicle.valid then
          table.insert(cand_ids, v_item.vehicle.unit_number)
        end
      end
      if AD_sensors and AD_sensors.follow and AD_sensors.follow.would_exceed_escort_limit
         and AD_sensors.follow.would_exceed_escort_limit(p_obj.index, nil, cand_ids) then
        return false, "Escort limit exceeded (maximum 20 vehicles)"
      end
    end

    for _, v_item in ipairs(vehicles) do
      local state = v_item.state
      local vehicle = v_item.vehicle

      if not queue and AD_vehicle and AD_vehicle.clear_vehicle_orders then
        AD_vehicle.clear_vehicle_orders(state, { brake = false, clear_whole_convoy = true })
      end

      prepare_vehicle_order(v_item, false, queue)

      if p_obj then
        
        state.follow = p_obj.index
        if AD_vehicle and AD_vehicle.reset_vehicle then
          state = AD_vehicle.reset_vehicle(state) or state
        end
        if AD_sensors and AD_sensors.follow and AD_sensors.follow.check_follow then
          AD_sensors.follow.check_follow(state)
        end
        if AD_gui and AD_gui.update_guis then
          AD_gui.update_guis(state)
        end
      else
        local lead_pos = { x = leader_ent.position.x, y = leader_ent.position.y }
        if AD_path and AD_path.append_order_to_vehicle then
          AD_path.append_order_to_vehicle(state, vehicle, lead_pos, lead_pos, vehicle.surface)
        end
      end
    end

    return true
  end

  
  if action == "move" then
    local pts = (parsed.kind == "array" and parsed.points) or { parsed.point }

    
    if params.convoy and #vehicles >= 2 and AD_driving and AD_driving.convoy and AD_driving.convoy.init_convoy then
      local first_pt = pts[1]
      local event_dummy = { surface = vehicles[1].vehicle.surface, is_shift = queue }
      local started = AD_driving.convoy.init_convoy(
        vehicles, first_pt, event_dummy, nil, nil, true, nil, event_dummy.surface.index, nil, nil, true
      )
      if started then
        if #pts > 1 and AD_driving.convoy.append_order_to_convoy then
          local cid = vehicles[1].state and vehicles[1].state.convoy_id
          if cid then
            for i = 2, #pts do
              AD_driving.convoy.append_order_to_convoy(cid, pts[i], event_dummy, nil, nil, true, nil, event_dummy.surface.index, nil, nil, false)
            end
          end
        end
        return true
      end
    end

    
    for _, v_item in ipairs(vehicles) do
      local state = v_item.state
      local vehicle = v_item.vehicle

      if not queue and AD_vehicle and AD_vehicle.clear_vehicle_orders then
        AD_vehicle.clear_vehicle_orders(state, { brake = false, clear_whole_convoy = true })
      end

      prepare_vehicle_order(v_item, false, queue)

      for _, pt in ipairs(pts) do
        if AD_path and AD_path.append_order_to_vehicle then
          AD_path.append_order_to_vehicle(state, vehicle, pt, pt, vehicle.surface)
        end
      end
    end

    return true
  end

  return false, "Unknown action: " .. tostring(action)
end




RemoteOrders.get_order_status = function(arg)
  local vehicles = normalize_vehicles(arg)
  if #vehicles == 0 then return nil end

  local v_item = vehicles[1]
  local state = v_item.state
  local vehicle = v_item.vehicle

  local act = "idle"
  if state.is_patrol then
    act = "patrol"
  elseif state.drive_mode == "convoy" then
    act = "convoy"
  elseif state.is_driving and not state.arrived then
    act = "move"
  end

  return {
    valid = true,
    unit_number = vehicle.unit_number,
    action = act,
    is_driving = (state.is_driving and not state.arrived) or false,
    arrived = state.arrived or false,
    current_goal = state.goal and { x = state.goal.x, y = state.goal.y } or nil,
    destination = state.active_destination and { x = state.active_destination.x, y = state.active_destination.y } or nil,
    queue_length = (state.pending_extensions and #state.pending_extensions) or 0,
    is_patrol = state.is_patrol or false,
    convoy_id = state.convoy_id or nil,
  }
end





RemoteOrders.get_selected_id = function(player_arg)
  local player = nil
  if type(player_arg) == "number" then
    player = game and game.players and game.players[player_arg]
  elseif (type(player_arg) == "userdata" or type(player_arg) == "table") and player_arg.valid then
    if player_arg.object_name == "LuaPlayer" then
      player = player_arg
    elseif player_arg.object_name == "LuaEntity" then
      return player_arg.unit_number
    end
  end

  if not (player and player.valid) and game and game.players and #game.players > 0 then
    player = game.players[1]
  end

  if not (player and player.valid) then
    return nil, "Invalid player"
  end

  local target = player.selected
  if not (target and target.valid) then
    return nil, "No entity selected under cursor"
  end

  local is_veh = ((target.type == "car" or target.type == "spider-vehicle")
                  and not (AD_vehicle and AD_vehicle.is_excluded_vehicle and AD_vehicle.is_excluded_vehicle(target)))
              or (AD_vehicle and AD_vehicle.is_autodrive_vehicle and AD_vehicle.is_autodrive_vehicle(target))

  if not is_veh then
    return nil, "Selected entity '" .. tostring(target.name) .. "' is not a vehicle"
  end

  local v_id = target.unit_number
  local state = mod.vehicles and mod.vehicles[v_id]
  if not state and AD_vehicle and AD_vehicle.add_vehicle then
    state = AD_vehicle.add_vehicle({
      entity = target,
      owner = player.index
    })
  end

  return v_id
end

return RemoteOrders
