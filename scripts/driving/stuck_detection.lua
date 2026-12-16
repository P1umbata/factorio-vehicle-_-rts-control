local AuraRescue = require("scripts.vehicles.movement.aura_rescue")

return function(driving)
  
  
  
  
  
  

  local function is_stuck_gauge_enabled(player)
    if AD and AD.settings_data then
      return AD.settings_data.get_visual("show_stuck_arcs", player, false)
    end
    if mod and mod.settings and mod.settings.visual_show_stuck_arcs ~= nil then
      return mod.settings.visual_show_stuck_arcs
    end
    return false
  end

  local function clear_stuck_gauge(state)
    if state and state.stuck_gauge_ids then
      for _, rid in ipairs(state.stuck_gauge_ids) do
        if rid and rid.valid then
          rid.destroy()
        end
      end
      state.stuck_gauge_ids = nil
    end
  end
  driving.clear_stuck_gauge = clear_stuck_gauge

  local function is_flying_or_spider(vehicle, state)
    if state and (state.is_spider or state.movement_type == "flying" or state.movement_type == "spider" or state.is_taking_off or state.locked_airplane_route) then
      return true
    end
    if not (vehicle and vehicle.valid) then return false end
    if vehicle.type == "spider-vehicle" then return true end
    if AD_vehicle then
      if AD_vehicle.is_flying_or_spider and AD_vehicle.is_flying_or_spider(vehicle) then
        return true
      end
      if AD_vehicle.is_spider_vehicle and AD_vehicle.is_spider_vehicle(vehicle) then
        return true
      end
      if AD_vehicle.is_flying_vehicle and AD_vehicle.is_flying_vehicle(vehicle) then
        return true
      end
      if AD_vehicle.master_get_vehicle_movement_type then
        local mtype = AD_vehicle.master_get_vehicle_movement_type(vehicle)
        if mtype == "flying" or mtype == "spider" then
          return true
        end
      end
    end
    return false
  end
  driving.is_flying_or_spider = is_flying_or_spider

  local function render_stuck_circular_gauge(vehicle, state, stuck_level)
    clear_stuck_gauge(state)
    if is_flying_or_spider(vehicle, state) then
      return
    end
    if not is_stuck_gauge_enabled(state and (state.owner or state.player or state.player_index)) then
      return
    end
    if not (vehicle and vehicle.valid and state and state.goal and not state.arrived) then
      return
    end
    local is_escort = (state.follow or state.follow_vehicle_id or state.drive_mode == "follow_player" or state.drive_mode == "follow_vehicle")
    if is_escort and (not stuck_level or stuck_level <= 0 or not (state.path and #state.path > 0)) then
      return
    end
    if not (rendering and rendering.draw_arc) then
      return
    end

    local c_box = vehicle.prototype and vehicle.prototype.collision_box or vehicle.collision_box
    local v_w = (c_box and c_box.right_bottom and c_box.left_top) and math.abs(c_box.right_bottom.x - c_box.left_top.x) or 3.0
    local v_h = (c_box and c_box.right_bottom and c_box.left_top) and math.abs(c_box.right_bottom.y - c_box.left_top.y) or 3.0
    local r_v = math.max(v_w, v_h) / 2.0 + 0.6

    local total_dashes = 20
    local active_dashes = 0
    if stuck_level and stuck_level > 0 then
      active_dashes = math.min(total_dashes, math.ceil(stuck_level / (400 / total_dashes)))
    end

    local segment_angle = (2 * math.pi) / total_dashes
    local dash_length = segment_angle * 0.70 
    local start_base = -math.pi * 0.5 
    local cfg_color = mod and mod.settings and mod.settings.visual_stuck_arcs_color
    local raw_red = cfg_color or {r = 1.0, g = 0.15, b = 0.15, a = 0.90}
    local raw_bg  = {r = 0.35, g = 0.35, b = 0.38, a = 0.20}
    local red_color = (AD and AD.premultiply_color) and AD.premultiply_color(raw_red, 1.0, 0.90)
      or {r = raw_red.r * (raw_red.a or 0.90), g = raw_red.g * (raw_red.a or 0.90), b = raw_red.b * (raw_red.a or 0.90), a = raw_red.a or 0.90}
    local bg_color = (AD and AD.premultiply_color) and AD.premultiply_color(raw_bg, 1.0, 0.20)
      or {r = raw_bg.r * 0.20, g = raw_bg.g * 0.20, b = raw_bg.b * 0.20, a = 0.20}

    local new_ids = {}
    for i = 1, total_dashes do
      local is_active = (i <= active_dashes)
      local dash_color = is_active and red_color or bg_color
      local a_start = start_base + (i - 1) * segment_angle
      local r_arc = rendering.draw_arc{
        color = dash_color,
        max_radius = r_v + 0.10,
        min_radius = r_v - 0.06,
        start_angle = a_start,
        angle = dash_length,
        target = vehicle,
        surface = vehicle.surface,
        time_to_live = 25,
        draw_on_ground = true
      }
      table.insert(new_ids, r_arc)
    end
    state.stuck_gauge_ids = new_ids
  end
  driving.render_stuck_circular_gauge = render_stuck_circular_gauge

  local function calculate_stuck_score(state, vehicle)
    
    if is_flying_or_spider(vehicle, state) then
      state.stuck_monitoring_until = nil
      state.stuck_ticks = 0
      state.last_pos_check = nil
      state.pos_10s_check = nil
      state.stuck_points = 0
      state.stuck_level = 0
      state.stationary_ticks = 0
      clear_stuck_gauge(state)
      return 0
    end

    
    if state.arrived or not state.goal or not state.path or state.is_awaiting_engine_path or state.path_request then
      state.stuck_monitoring_until = nil
      state.stuck_ticks = 0
      state.last_pos_check = nil
      state.pos_10s_check = nil
      state.stuck_points = 0
      state.stationary_ticks = 0
      return 0
    end

    local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle) or "ground"

    
    if state.drive_mode == "convoy" then
      if state.convoy_status == "waiting_launch_turn" or state.convoy_status == "waiting_master_path" then
        state.stuck_ticks = 0
        state.stuck_points = 0
        state.last_pos_check = nil
        state.pos_10s_check = nil
        state.stationary_ticks = 0
        return 0
      elseif state.convoy_index and state.convoy_index > 1 and state.convoy_front then
        local front_member = mod.vehicles and mod.vehicles[state.convoy_front]
        if front_member and front_member.entity and front_member.entity.valid then
          local d_to_front = AD_calc.get_distance(vehicle.position, front_member.entity.position)
          if d_to_front <= 25.0 then
            state.stuck_ticks = 0
            state.stuck_points = 0
            state.last_pos_check = nil
            state.pos_10s_check = nil
            state.stationary_ticks = 0
            return 0
          end
        end
      end
    end

    
    if state.drive_mode == "follow_player" or state.drive_mode == "follow_vehicle" or state.follow or state.follow_vehicle_id then
      if not state.path or #state.path == 0 then
        state.stuck_ticks = 0
        state.stuck_points = 0
        state.last_pos_check = nil
        state.pos_10s_check = nil
        state.stationary_ticks = 0
        clear_stuck_gauge(state)
        return 0
      end
      if state.target_speed and state.target_speed <= 0.01 then
        state.stuck_ticks = 0
        state.stuck_points = 0
        state.last_pos_check = nil
        state.pos_10s_check = nil
        state.stationary_ticks = 0
        clear_stuck_gauge(state)
        return 0
      end
    end

    
    if state.rescue_target and (state.rescue_ticks or 0) > 0 then
      state.stationary_ticks = 0
      return 0
    end

    
    if state.is_rescue_routing and state.rescue_routing_start_tick and (game.tick - state.rescue_routing_start_tick) > 300 then
      state.is_rescue_routing = nil
      state.rescue_routing_start_tick = nil
    end

    
    if state.path_request or state.is_awaiting_engine_path or state.is_rescue_routing or
       (state.waypoint_wait_until_tick and game.tick < state.waypoint_wait_until_tick) or
       (state.initial_departure_delay and game.tick < state.initial_departure_delay) or
       (state.repath_after_tick and game.tick < state.repath_after_tick) then
      state.stuck_ticks = 0
      state.last_pos_check = nil
      state.stationary_ticks = 0
      return 0
    end

    
    if driving.separation and driving.separation.is_waiting and driving.separation.is_waiting(state) then
      state.stuck_ticks = 0
      state.stuck_points = 0
      state.stationary_ticks = 0
      state.pos_10s_check = nil
      state.last_eval_pos = nil
      state.last_stuck_tick = game.tick
      return 0
    end

    
    local curr_pos = vehicle.position
    local goal_pos = state.goal
    local curr_goal_dist = math.sqrt((curr_pos.x - goal_pos.x)^2 + (curr_pos.y - goal_pos.y)^2)
    local goal_rad = math.max(3.5, (state.radius or 1.5) + 2.0)
    local is_near_goal = curr_goal_dist <= goal_rad
    local is_acceleration_grace = state.departed and ((game.tick - state.departed) <= 60)
    local is_shore_departure_grace = (mtype == "water") and state.shore_departure_grace_until and (game.tick <= state.shore_departure_grace_until)
    local is_shore_docking_grace = (mtype == "water") and state.shore_docking_grace_until and (game.tick <= state.shore_docking_grace_until)

    if is_near_goal or is_acceleration_grace or is_shore_departure_grace or is_shore_docking_grace then
      state.stuck_points = 0
      state.stuck_ticks = 0
      state.pos_10s_check = nil
      state.stationary_ticks = 0
      return 0
    end

    
    
    
    local is_macro_severe = false
    if not state.pos_10s_check then
      state.pos_10s_check = {
        goal_dist = curr_goal_dist,
        x = curr_pos.x,
        y = curr_pos.y,
        tick = game.tick
      }
    elseif game.tick - state.pos_10s_check.tick >= 600 then
      local progress_towards_goal = state.pos_10s_check.goal_dist - curr_goal_dist
      local pos_moved_10s = math.sqrt((curr_pos.x - state.pos_10s_check.x)^2 + (curr_pos.y - state.pos_10s_check.y)^2)

      state.pos_10s_check = {
        goal_dist = curr_goal_dist,
        x = curr_pos.x,
        y = curr_pos.y,
        tick = game.tick
      }

      local target_wpt = state.path and state.path[1]
      local nav_tgt_speed = state.nav_target_speed or (target_wpt and target_wpt.speed_cap)
      local cur_v_speed = math.abs(vehicle.speed or 0)
      local is_meeting_target = nav_tgt_speed and (nav_tgt_speed > 0) and (cur_v_speed >= nav_tgt_speed * 0.6)
      local is_braking = state.is_actively_braking or (state.driving_action == "brake") or (state.driving_action == "stop")
      local sep_give_up = driving.separation and driving.separation.has_given_up and driving.separation.has_given_up(state)

      if (sep_give_up or not (is_braking or is_meeting_target)) and (progress_towards_goal < 1.5 or pos_moved_10s < 1.0) then
        is_macro_severe = true
      end
    end

    
    local is_reversing_or_pathing = (state.aura_override_ticks and state.aura_override_ticks > 0) or state.path_request or state.repath_after_tick
    if is_reversing_or_pathing then
      state.last_eval_pos = { x = curr_pos.x, y = curr_pos.y }
      state.last_stuck_tick = game.tick
      return state.stuck_level or 0
    end

    
    
    
    local dt = 20
    if state.last_stuck_tick then
      dt = math.max(1, math.min(60, game.tick - state.last_stuck_tick))
    end
    state.last_stuck_tick = game.tick

    local last_pos = state.last_eval_pos or curr_pos
    local dist_moved = math.sqrt((curr_pos.x - last_pos.x)^2 + (curr_pos.y - last_pos.y)^2)
    state.last_eval_pos = { x = curr_pos.x, y = curr_pos.y }

    
    local cur_v_speed = math.abs(vehicle.speed or 0)
    local target_wpt = state.path and state.path[1]
    local nav_tgt_speed = state.nav_target_speed or (target_wpt and target_wpt.speed_cap)
    local is_meeting_target = nav_tgt_speed and (nav_tgt_speed > 0) and (cur_v_speed >= nav_tgt_speed * 0.6)

    
    local is_braking = state.is_actively_braking or (state.driving_action == "brake") or (state.driving_action == "stop")
      or (vehicle.riding_state and (vehicle.riding_state.acceleration == defines.riding.acceleration.braking or vehicle.riding_state.acceleration == defines.riding.acceleration.reversing))
    local is_coasting = (state.driving_action == "coast") or (vehicle.riding_state and vehicle.riding_state.acceleration == defines.riding.acceleration.nothing)
    local is_accelerating = (state.driving_action == "accelerate") or (vehicle.riding_state and vehicle.riding_state.acceleration == defines.riding.acceleration.accelerating)

    local sep_give_up = driving.separation and driving.separation.has_given_up and driving.separation.has_given_up(state)
    local stationary_thresh = 0.005 * dt
    local fast_thresh = 0.02 * dt
    if dist_moved >= fast_thresh or is_meeting_target then
      
      state.stationary_ticks = 0
      if is_meeting_target and state.pos_10s_check then
        state.pos_10s_check.tick = game.tick
      end
    elseif not sep_give_up and (is_braking or is_coasting) then
      
      
      state.stationary_ticks = math.max(0, (state.stationary_ticks or 0) - dt)
      if state.pos_10s_check then
        state.pos_10s_check.tick = game.tick
      end
    elseif dist_moved < stationary_thresh and (is_accelerating or sep_give_up) then
      
      state.stationary_ticks = math.min(240, (state.stationary_ticks or 0) + dt)
    else
      
      state.stationary_ticks = math.max(0, (state.stationary_ticks or 0) - dt * 2)
    end

    
    
    
    
    local raw_score = math.floor(((state.stationary_ticks or 0) / 240) * 400)

    if is_macro_severe then
      raw_score = math.max(raw_score, 380)
    end

    local score = math.min(400, math.max(0, raw_score))

    
    if score >= 300 then
      state.stuck_points = 3
    elseif score >= 200 then
      state.stuck_points = 2
    elseif score >= 100 then
      state.stuck_points = 1
    else
      state.stuck_points = 0
    end

    return score
  end

  driving.get_stuck_level = function(vehicle_or_state, maybe_vehicle)
    local state, vehicle
    if maybe_vehicle then
      state, vehicle = vehicle_or_state, maybe_vehicle
    elseif vehicle_or_state and vehicle_or_state.valid and vehicle_or_state.unit_number then
      vehicle = vehicle_or_state
      state = mod.vehicles and mod.vehicles[vehicle.unit_number]
    else
      state = vehicle_or_state
      vehicle = state and state.entity
    end

    if not (vehicle and vehicle.valid and state) then
      return 0
    end

    local tick = game and game.tick
    if tick and state._stuck_eval_tick == tick and state.stuck_level ~= nil then
      return state.stuck_level
    end

    if is_flying_or_spider(vehicle, state) then
      state.stuck_monitoring_until = nil
      state.stuck_ticks = 0
      state.last_pos_check = nil
      state.pos_10s_check = nil
      state.stuck_points = 0
      state.stuck_level = 0
      state.stationary_ticks = 0
      state._stuck_eval_tick = tick
      clear_stuck_gauge(state)
      return 0
    end

    local score = calculate_stuck_score(state, vehicle)
    state.stuck_level = score
    state._stuck_eval_tick = tick

    if state.goal and not state.arrived and score > 0 then
      render_stuck_circular_gauge(vehicle, state, score)
    else
      clear_stuck_gauge(state)
    end

    return score
  end

  
  driving.reset_stuck = function(vehicle_or_state, maybe_vehicle)
    local state, vehicle
    if maybe_vehicle then
      state, vehicle = vehicle_or_state, maybe_vehicle
    elseif vehicle_or_state and vehicle_or_state.valid and vehicle_or_state.unit_number then
      vehicle = vehicle_or_state
      state = mod.vehicles and mod.vehicles[vehicle.unit_number]
    else
      state = vehicle_or_state
      vehicle = state and state.entity
    end

    if not state then return end

    state.stationary_ticks = 0
    state.stuck_points = 0
    state.stuck_level = 0
    state.stuck_ticks = 0
    state.unstick_attempts = 0
    state.last_unstick_attempt_tick = nil
    state._stuck_eval_tick = nil
    state.last_stuck_tick = game.tick
    state.is_obstacle_escaping = nil
    state.bounced_positions = nil
    state.last_rescue_dist = nil
    state.last_rescue_safe_pos = nil
    state.rescue_bounce_count = nil
    state.rescue_stall_count = nil
    state.stuck_monitoring_until = nil
    state.is_rescue_active = nil

    if vehicle and vehicle.valid then
      state.last_eval_pos = { x = vehicle.position.x, y = vehicle.position.y }
      state.last_pos_check = { x = vehicle.position.x, y = vehicle.position.y, tick = game.tick }
    else
      state.last_eval_pos = nil
      state.last_pos_check = nil
    end

    
    local is_escort = (state.follow or state.follow_vehicle_id or state.drive_mode == "follow_player" or state.drive_mode == "follow_vehicle")
    if vehicle and vehicle.valid and state.goal and not state.arrived and not is_escort then
      render_stuck_circular_gauge(vehicle, state, 0)
    else
      clear_stuck_gauge(state)
    end

    if AD_sensors and AD_sensors.thought then
      if AD_sensors.thought.clear_state then
        AD_sensors.thought.clear_state(state, "stuck")
      end
      if AD_sensors.thought.clear_scanner_debug then
        AD_sensors.thought.clear_scanner_debug(state)
      end
    end
  end

  
  driving.handle_stuck_detection = function(state, vehicle)
    if is_flying_or_spider(vehicle, state) then
      if state then
        state.stuck_monitoring_until = nil
        state.stuck_ticks = 0
        state.last_pos_check = nil
        state.pos_10s_check = nil
        state.stuck_points = 0
        state.stuck_level = 0
        state.stationary_ticks = 0
        state._stuck_eval_tick = game and game.tick
        clear_stuck_gauge(state)
      end
      return 0
    end
    return driving.get_stuck_level(state, vehicle)
  end
  driving.clear_stuck = driving.reset_stuck
end
