


local Dispatcher = {}

function Dispatcher.launch_formation_group(departure_queue, event, player, chunk_exists, chunk_pos, s, x, y)
  if not (departure_queue and #departure_queue > 0) then return end

  local group_id = tostring(game.tick) .. "_" .. tostring(math.random(1000, 9999))
  local mod_group_launches = mod.group_launches or {}
  mod.group_launches = mod_group_launches
  local group_queue = {}

  local is_loop = (event and (event.is_loop or event.is_ctrl or event.ctrl or event.control)) and true or false
  local is_shift = (event and (event.is_shift or event.shift)) and true or false

  
  for _, item in ipairs(departure_queue) do
    local sv = item.sv
    local vehicle = sv.vehicle
    local vid = vehicle and vehicle.valid and vehicle.unit_number
    local state_v = (vid and mod.vehicles and mod.vehicles[vid]) or sv.state
    local assigned_goal = item.assigned_goal
    local i = item.dep_idx

    
    if AD_vehicle and AD_vehicle.clear_vehicle_orders then
      AD_vehicle.clear_vehicle_orders(state_v, {brake = false, keep_passenger = true})
    end
    state_v = (vid and mod.vehicles and mod.vehicles[vid]) or state_v
    sv.state = state_v

    state_v.launch_group_id = group_id
    state_v.launch_group_index = i
    state_v.launch_group_advanced = nil
    state_v.goal = assigned_goal
    state_v.last_target_goal = assigned_goal
    state_v.last_aura_tick = game.tick + (i % 30)
    state_v.is_queue_order = is_shift and true or nil
    state_v.last_queue_click_tick = is_shift and game.tick or nil
    state_v.is_patrol = is_loop and true or nil
    state_v.in_patrol_approach = is_loop and true or nil
    state_v.last_patrol_click_tick = is_loop and game.tick or nil
    state_v.patrol_player_index = is_loop and (event and event.player_index or (player and player.index)) or nil
    state_v.patrol_finalized = nil
    state_v.patrol_remote_released = nil
    state_v.reached_penultimate_waypoint = nil
    if is_loop then
      local vid = vehicle and vehicle.valid and vehicle.unit_number
      local net_id = vid and ("v_" .. tostring(vid))
      local wpt1 = { x = assigned_goal.x, y = assigned_goal.y, is_loop_waypoint = true, network_id = net_id }
      local nid, node = nil, nil
      if net_id and AD_path and AD_path.master_create_node and vehicle and vehicle.valid then
        nid, node = AD_path.master_create_node(net_id, vehicle.surface, vehicle.force, wpt1, nil, { is_patrol = true })
        wpt1 = node or wpt1
        wpt1.id = nid or wpt1.id
        if AD_path.master_bind_vehicle_target then
          AD_path.master_bind_vehicle_target(vid, net_id, nid)
        end
      elseif AD_path and AD_path.ensure_waypoint_model then
        wpt1 = AD_path.ensure_waypoint_model(wpt1, state_v)
      end
      state_v.patrol_spots = { wpt1 }
      state_v.loop_waypoints = state_v.patrol_spots
      state_v.target_waypoint_id = nid or wpt1.id
      state_v.loop_index = 1
      state_v.patrol_tail_idx = 1
    else
      if state_v.id and AD_path and AD_path.master_destroy_network then
        AD_path.master_destroy_network("v_" .. tostring(state_v.id))
      end
      state_v.patrol_spots = nil
      state_v.loop_waypoints = nil
      state_v.loop_index = nil
    end
    state_v.loop_round = is_loop and 1 or nil
    state_v.loop_cache = nil
    state_v.initial_start_spot = (vehicle and vehicle.valid) and { x = vehicle.position.x, y = vehicle.position.y } or nil
    state_v.arrived = nil
    state_v.cleanup_after_tick = nil
    state_v.departed = nil
    state_v.failed_path_delay_applied = nil
    state_v.drive_mode = "goto_point"
    state_v.manual_goal = true
    state_v.radius = 0.5
    state_v.clearance = nil
    local wave_delay = item.wave_delay or 0
    if wave_delay > 0 then
      state_v.initial_departure_delay = game.tick + wave_delay
      state_v.wave_index = item.wave_idx
    else
      state_v.initial_departure_delay = nil
      state_v.wave_index = item.wave_idx or 1
    end
    state_v.repath_after_tick = nil

    if state_v.escort_followers then
      for f_id in pairs(state_v.escort_followers) do
        local f_state = mod.vehicles and mod.vehicles[f_id]
        if f_state and f_state.entity and f_state.entity.valid and f_state.follow_vehicle_id == state_v.id then
          f_state.escort_active_move = true
        end
      end
    end

    local is_water = (sv.mtype == "water") or (vehicle and vehicle.valid and AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle) == "water")
    if is_water then
      state_v.shore_departure_grace_until = game.tick + 60
      state_v.water_order_tick = game.tick
      state_v.water_stuck = nil
      state_v.last_water_goal_check = nil
      state_v.hot_aura_ticks = nil
      state_v.aura_override_ticks = nil
      state_v.rescue_ticks = nil
      state_v.rescue_target = nil
      state_v.stuck_points = 0
      state_v.stuck_ticks = 0
      state_v.unstick_attempts = 0
      state_v.severe_stuck = nil
      state_v.rescue_cycle_count = nil
      state_v.riding_state = nil
    end

    if AD_driving and AD_driving.reset_stuck then
      AD_driving.reset_stuck(state_v, vehicle)
    end

    if state_v.circuit_goal then
      state_v.circuit_goal = nil
    end
    if state_v.circuit and state_v.circuit.last_circuit_goal then
      state_v.circuit.last_circuit_goal = nil
    end

    if state_v.path_when_chunk then
      AD_path.remove_vehicle_from_chunk_requests(state_v)
    end

    table.insert(group_queue, {
      state = state_v,
      sv = sv,
      goal = assigned_goal,
      wave_idx = item.wave_idx,
      wave_delay = wave_delay
    })
  end

  local reserve_slots = departure_queue.reserve_slots or {}
  local is_small_group = (#group_queue >= 2 and #group_queue < 8)

  mod.group_launches[group_id] = {
    current_index = 1,
    queue = group_queue,
    reserve_slots = reserve_slots,
    sync_barrier = is_small_group or nil
  }

  
  
  if #group_queue > 0 then
    local first_state = group_queue[1].state
    if chunk_exists then
      local bbox = first_state and first_state.entity and AD_path and AD_path.master_get_expanded_bounding_box and AD_path.master_get_expanded_bounding_box(first_state.entity, first_state)
      AD_path.request_path(first_state, bbox)
    else
      AD_path.add_chunk_request(event.surface, chunk_pos)
      table.insert(mod.generate_chunks[s][x][y], first_state.id)
    end
  end
end

return Dispatcher
