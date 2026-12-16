




return function(common_path)

  local GROUND_FRICTION = 2.5
  local LANDING_SPEED_RATIO = 0.85
  local WATER_MIN_SPEED_MULT = 1.05
  local TURN_RADIUS_MARGIN = 1.6

  
  
  
  local function get_raven_settings()
    local spd_kmh = (settings.global and settings.global["raven2-liftoff-speed"] and settings.global["raven2-liftoff-speed"].value) or 50.0
    local liftoff_dist = (settings.global and settings.global["raven2-liftoff-distance"] and settings.global["raven2-liftoff-distance"].value) or 15.0
    return spd_kmh / 215.0, liftoff_dist
  end

  
  
  
  
  common_path.get_raven_liftoff_speed = function()
    local liftoff_spd = get_raven_settings()
    return liftoff_spd
  end

  
  
  
  local function get_ground_prototype(vehicle)
    local proto = vehicle and vehicle.valid and vehicle.prototype or nil
    local v_name = vehicle and vehicle.valid and vehicle.name or ""
    if v_name:find("raven2") and prototypes and prototypes.entity then
      local ground_name = v_name:find("%-fast") and "raven2-1-fast" or "raven2-1"
      if prototypes.entity[ground_name] then
        proto = prototypes.entity[ground_name]
      end
    end
    local mask = proto and proto.collision_mask
    local layers = mask and (mask.layers or mask)
    return proto, layers
  end

  
  
  
  local function build_16_candidate_angles(base_angle)
    local step_22_5 = math.pi / 8
    return {
      base_angle,
      base_angle + step_22_5,
      base_angle - step_22_5,
      base_angle + (step_22_5 * 2),
      base_angle - (step_22_5 * 2),
      base_angle + (step_22_5 * 3),
      base_angle - (step_22_5 * 3),
      base_angle + (step_22_5 * 4),
      base_angle - (step_22_5 * 4),
      base_angle + (step_22_5 * 5),
      base_angle - (step_22_5 * 5),
      base_angle + (step_22_5 * 6),
      base_angle - (step_22_5 * 6),
      base_angle + (step_22_5 * 7),
      base_angle - (step_22_5 * 7),
      base_angle + math.pi,
    }
  end

  
  
  
  local function calculate_turn_distance(vehicle, proto, target_angle, liftoff_spd)
    if not (target_angle and vehicle and vehicle.valid and vehicle.orientation) then
      return 0.0
    end
    local target_orient = (target_angle / (2 * math.pi) + 0.25) % 1.0
    local d_orient = math.abs(vehicle.orientation - target_orient)
    if d_orient > 0.5 then d_orient = 1.0 - d_orient end
    local rot_spd = (proto and proto.rotation_speed) or 0.005
    local turn_ticks = math.ceil(d_orient / math.max(0.001, rot_spd))
    return turn_ticks * math.min(liftoff_spd * 0.4, 0.10)
  end

  
  
  
  local function cancel_airplane_route(state, vehicle, message_key)
    local p = (state and state.owner and game.players[state.owner])
           or (vehicle and vehicle.valid and vehicle.last_user)
           or (game.players and game.players[1])
    if p and p.valid and p.create_local_flying_text and vehicle and vehicle.valid then
      p.create_local_flying_text{
        position = vehicle.position,
        text = {"AUTODRIVE-messages." .. message_key},
        color = { r = 1.0, g = 0.25, b = 0.25 }
      }
    end

    if state then
      state.path = nil
      state.goal = nil
      state.is_taking_off = nil
      state.runway_end = nil
      state.landing_start = nil
      state.locked_airplane_route = nil
      if common_path.remove_path_rendering then
        common_path.remove_path_rendering(state)
      end
      if AD_vehicle and AD_vehicle.remove_vehicle then
        AD_vehicle.remove_vehicle(state)
      end
    end
  end

  
  
  
  
  
  
  
  
  
  
  
  
  
  
  common_path.master_calculate_takeoff_distance = function(vehicle, target_angle, target_liftoff_spd, liftoff_dist_tiles)
    if not (vehicle and vehicle.valid) then return 25.0, 25.0 end

    
    local def_spd, def_dist = get_raven_settings()
    local liftoff_spd = target_liftoff_spd or def_spd
    local liftoff_dist = liftoff_dist_tiles or def_dist
    local min_water_speed = liftoff_spd * LANDING_SPEED_RATIO * WATER_MIN_SPEED_MULT

    local proto = vehicle.prototype
    local mass = proto.weight or 500.0
    local native_accel = (proto.consumption or 8333.33) * (proto.effectivity or 0.00034)
    local base_friction = proto.friction_force or 0.0035

    
    local fuel_mult = 1.0
    local thrust_pct = 1.0
    if vehicle.burner then
      local burning = vehicle.burner.currently_burning
      if burning then
        local item_proto = burning.name
        local base_bonus = (item_proto and item_proto.fuel_acceleration_multiplier) or 1.0
        local qual_bonus = (item_proto and item_proto.fuel_acceleration_multiplier_quality_bonus) or 0.0
        local qual_level = (burning.quality and burning.quality.level) or 0
        fuel_mult = base_bonus + qual_bonus * qual_level
      elseif vehicle.burner.heat and vehicle.burner.heat_capacity and vehicle.burner.heat_capacity > 0 then
        thrust_pct = vehicle.burner.heat / vehicle.burner.heat_capacity
      else
        thrust_pct = 0.5
      end
    end

    
    local exo_mult = 1.0
    if vehicle.grid then
      for _, eq in pairs(vehicle.grid.equipment) do
        if eq.type == "movement-bonus-equipment" then
          local charge = (eq.max_energy > 0) and (eq.energy / eq.max_energy) or 0
          exo_mult = exo_mult + eq.movement_bonus * charge
        end
      end
    end

    
    local sim_spd = math.abs(vehicle.speed or 0)
    local engine_spd = 0.0
    local accel_dist = 0.0
    local water_accel_dist = (sim_spd >= min_water_speed) and 0.0 or nil
    local max_ticks = 400
    local tick_count = 0

    while sim_spd < liftoff_spd and tick_count < max_ticks do
      tick_count = tick_count + 1
      engine_spd = math.min(1.0, engine_spd + (0.033 + sim_spd / 9.0))
      local d_spd = engine_spd * thrust_pct * native_accel * fuel_mult * exo_mult / mass / 2.1
      sim_spd = math.max(0.01, sim_spd + d_spd)

      
      local friction_factor = math.max(0.0, GROUND_FRICTION * (1.25 - math.pow(1.0 + (sim_spd / liftoff_spd) * 0.05, 33) / 4.1))
      sim_spd = sim_spd * (1.0 - base_friction * friction_factor)

      accel_dist = accel_dist + sim_spd
      if water_accel_dist == nil and sim_spd >= min_water_speed then
        water_accel_dist = accel_dist
      end
    end

    if water_accel_dist == nil then
      water_accel_dist = accel_dist
    end

    
    local turn_dist = calculate_turn_distance(vehicle, proto, target_angle, liftoff_spd)

    
    local total_dist = math.max(25.0, turn_dist + accel_dist + liftoff_dist + 10.0)
    local v_mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle)
    local ground_dist
    if v_mtype == "amphibious" and math.abs(vehicle.speed or 0) >= min_water_speed then
      ground_dist = 0.0
    else
      ground_dist = math.min(total_dist, turn_dist + water_accel_dist + 2.0)
    end
    return total_dist, ground_dist
  end

  
  
  
  
  
  
  
  
  
  
  
  common_path.master_calculate_landing_distance = function(vehicle, target_liftoff_spd)
    if not (vehicle and vehicle.valid) then return 15.0 end

    local def_spd = get_raven_settings()
    local liftoff_spd = target_liftoff_spd or def_spd
    local landing_spd = liftoff_spd * LANDING_SPEED_RATIO

    local ground_proto = get_ground_prototype(vehicle)
    local mass = (ground_proto and ground_proto.weight) or 500.0
    local braking_force = (ground_proto and ground_proto.braking_force) or ((50 * 1000) / 60)
    local base_friction = (ground_proto and ground_proto.friction_force) or 0.0035

    local sim_spd = landing_spd
    local brake_dist = 0.0
    local max_ticks = 300
    local tick_count = 0
    local brake_loss = braking_force / math.max(1.0, mass * 600.0)

    while sim_spd > 0.001 and tick_count < max_ticks do
      tick_count = tick_count + 1
      local friction_loss = base_friction * GROUND_FRICTION * sim_spd
      sim_spd = math.max(0.0, sim_spd - brake_loss - friction_loss)
      brake_dist = brake_dist + sim_spd
    end

    
    return math.max(12.0, brake_dist + 6.0)
  end

  
  
  
  common_path.orientation_to_angle = function(orientation)
    return ((orientation or 0.0) - 0.25) * 2.0 * math.pi
  end

  
  
  
  
  local function get_flying_prototype(vehicle)
    local v_name = vehicle and vehicle.valid and vehicle.name or ""
    if v_name:find("raven2") and not v_name:find("raven2%-2") and prototypes and prototypes.entity then
      local fly_name = v_name:find("%-fast") and "raven2-2-fast" or "raven2-2"
      local fly_proto = prototypes.entity[fly_name]
      if fly_proto and fly_proto.valid then
        return fly_proto
      end
    end
    return nil
  end

  
  
  
  
  common_path.get_airplane_min_turn_speed = function()
    local def_spd = get_raven_settings()
    return math.max(0.28, def_spd * 1.15)
  end

  
  
  
  
  
  
  
  
  
  
  local function resolve_flight_entry_and_radius(vehicle, state, from_pos, start_angle, target_pos, end_angle)
    local fly_proto = get_flying_prototype(vehicle)
    local profile = (AD_driving and AD_driving.master_get_turn_profile)
                and AD_driving.master_get_turn_profile(vehicle, state, nil, nil, fly_proto)
                 or nil
    local omega = (profile and profile.turn_rate_rad and profile.turn_rate_rad > 0.0)
              and profile.turn_rate_rad
               or (0.015 * 2.0 * math.pi)
    local min_turn_spd = common_path.get_airplane_min_turn_speed()
    local cruise_spd = (profile and profile.cruise_speed and profile.cruise_speed > 0.0) and profile.cruise_speed or min_turn_spd
    local v_turn = math.min(cruise_spd, min_turn_spd * 1.25)
    local r_compact = (math.max(min_turn_spd, v_turn) / omega) * TURN_RADIUS_MARGIN

    local is_flying_now = (not fly_proto) and vehicle and vehicle.valid
    local cur_spd = is_flying_now and math.abs(vehicle.speed or 0.0) or 0.0
    if not (is_flying_now and cur_spd > v_turn and from_pos and target_pos) then
      return from_pos, r_compact, 0.0
    end

    local dx = target_pos.x - from_pos.x
    local dy = target_pos.y - from_pos.y
    local dist_to_target = math.sqrt(dx * dx + dy * dy)
    local ang_to_target = (dist_to_target > 0.01) and math.atan2(dy, dx) or start_angle
    local two_pi = 2.0 * math.pi
    local d_ang_target = math.abs((ang_to_target - start_angle + math.pi) % two_pi - math.pi)
    local d_ang_end = end_angle and math.abs((end_angle - start_angle + math.pi) % two_pi - math.pi) or 0.0

    
    if d_ang_target <= 0.15 and d_ang_end <= 0.15 then
      return from_pos, r_compact, 0.0
    end

    local d_brake = (AD_driving and AD_driving.master_get_braking_distance)
                and AD_driving.master_get_braking_distance(vehicle, cur_spd, v_turn, state)
                 or 0.0

    if dist_to_target > (d_brake + 2.0 * r_compact) and d_brake >= 6.0 then
      local entry_pos = {
        x = from_pos.x + math.cos(start_angle) * d_brake,
        y = from_pos.y + math.sin(start_angle) * d_brake,
      }
      return entry_pos, r_compact, d_brake
    end

    
    if dist_to_target > 0.0 and AD_driving and AD_driving.master_get_vehicle_deceleration then
      local a_decel = AD_driving.master_get_vehicle_deceleration(vehicle, state)
      local v_reach_sq = math.max(0.0, cur_spd * cur_spd - 2.0 * a_decel * (dist_to_target * 0.35))
      local v_reach = math.sqrt(v_reach_sq)
      v_turn = math.max(v_turn, math.min(cur_spd, v_reach))
    end

    return from_pos, (math.max(min_turn_spd, v_turn) / omega) * TURN_RADIUS_MARGIN, 0.0
  end

  
  
  
  
  common_path.build_airplane_flight_segment = function(vehicle, state, from_pos, from_angle, landing_start, goal_pos)
    local target_pos = landing_start or goal_pos
    if not (from_pos and target_pos) then return {} end

    local end_angle = nil
    if landing_start and goal_pos and goal_pos.x and goal_pos.y then
      local ldx = goal_pos.x - landing_start.x
      local ldy = goal_pos.y - landing_start.y
      if (ldx * ldx + ldy * ldy) > 0.0001 then
        end_angle = math.atan2(ldy, ldx)
      end
    end

    local fdx = target_pos.x - from_pos.x
    local fdy = target_pos.y - from_pos.y
    local start_angle = from_angle or math.atan2(fdy, fdx)
    local entry_pos, turn_radius, brake_dist = resolve_flight_entry_and_radius(
      vehicle, state, from_pos, start_angle, target_pos, end_angle
    )
    local arc_step = math.max(6.0, turn_radius * 0.30)
    local straight_step = (common_path.get_flying_segment_length and common_path.get_flying_segment_length(vehicle, state)) or 40.0

    local dubins_pts = common_path.generate_dubins_path(
      entry_pos, start_angle, target_pos, end_angle, turn_radius, arc_step, straight_step
    )
    if brake_dist <= 0.0 then
      return dubins_pts
    end

    local brake_pts = {
      { position = { x = from_pos.x, y = from_pos.y } },
      { position = { x = entry_pos.x, y = entry_pos.y } },
    }
    if common_path.subdivide_long_segments then
      brake_pts = common_path.subdivide_long_segments(brake_pts, straight_step)
    end
    for i = 2, #dubins_pts do
      table.insert(brake_pts, dubins_pts[i])
    end
    return brake_pts
  end

  
  
  
  
  
  
  
  
  
  
  
  common_path.plan_airplane_landing_strip = function(vehicle, state, approach_from_pos, goal_pos, bounding_box, avoid_rocks, avoid_trees, preferred_heading)
    if not (vehicle and vehicle.valid and approach_from_pos and goal_pos) then return nil end

    local check_rocks = (avoid_rocks ~= false)
    local check_trees = (avoid_trees ~= false)
    local _, ground_layers = get_ground_prototype(vehicle)

    
    if vehicle.surface and vehicle.surface.valid and common_path.master_validate_point then
      local can_land_goal = common_path.master_validate_point(vehicle.surface, goal_pos, vehicle, state, {
        mtype = "ground",
        mask_layers = ground_layers,
        avoid_rocks = check_rocks,
        avoid_trees = check_trees,
      })
      if not can_land_goal then
        return nil
      end
    end

    local def_spd = get_raven_settings()
    local landing_dist = common_path.master_calculate_landing_distance(vehicle, def_spd)

    local dx = approach_from_pos.x - goal_pos.x
    local dy = approach_from_pos.y - goal_pos.y
    local dist_to_goal = math.sqrt(dx * dx + dy * dy)
    local approach_angle = (dist_to_goal > 0.01) and math.atan2(dy, dx) or 0.0
    local candidate_angles = build_16_candidate_angles(approach_angle)

    local candidates = {}
    local use_dubins_score = (preferred_heading ~= nil) and (common_path.measure_dubins_length ~= nil)
    for idx, ang in ipairs(candidate_angles) do
      local c_touch = {
        x = goal_pos.x + math.cos(ang) * landing_dist,
        y = goal_pos.y + math.sin(ang) * landing_dist
      }
      local score = idx
      if use_dubins_score then
        local landing_dir = ang + math.pi
        local entry_pos, turn_radius, brake_dist = resolve_flight_entry_and_radius(
          vehicle, state, approach_from_pos, preferred_heading, c_touch, landing_dir
        )
        score = brake_dist + common_path.measure_dubins_length(entry_pos, preferred_heading, c_touch, landing_dir, turn_radius)
      end
      candidates[idx] = { touch = c_touch, score = score, idx = idx }
    end

    if use_dubins_score then
      table.sort(candidates, function(a, b)
        if math.abs(a.score - b.score) > 0.5 then
          return a.score < b.score
        end
        return a.idx < b.idx
      end)
    end

    local approved_landing_start = nil

    for _, cand in ipairs(candidates) do
      local c_touch = cand.touch
      local test_ray = {
        { position = c_touch },
        { position = { x = goal_pos.x, y = goal_pos.y } }
      }
      local is_clear = common_path.master_validate_direct_path(
        test_ray,
        vehicle,
        state,
        bounding_box,
        check_rocks,
        check_trees,
        {
          override_mtype = "ground",
          override_mask_layers = ground_layers,
          full_buffer = true
        }
      )
      if is_clear then
        approved_landing_start = c_touch
        break
      end
    end

    if not approved_landing_start then
      return nil
    end

    return approved_landing_start, landing_dist
  end

  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  common_path.plan_airplane_takeoff = function(state, ctx, bounding_box, avoid_rocks, avoid_trees)
    local vehicle = (state and state.entity) or (ctx and ctx.vehicle)
    if not (vehicle and vehicle.valid and ctx and ctx.goal) then return false end

    
    local pdata = AD_vehicle and AD_vehicle.master_get_prototype_data and AD_vehicle.master_get_prototype_data(vehicle, state)
    local is_flying = (pdata and pdata.is_flying) or (AD_vehicle and AD_vehicle.is_flying_vehicle and AD_vehicle.is_flying_vehicle(vehicle))
    local v_name = vehicle.name
    local is_airplane = (pdata and pdata.is_airplane) or (v_name and v_name:find("raven2") ~= nil)
    if not is_airplane or is_flying then
      return false
    end

    local target_liftoff_spd, liftoff_dist = get_raven_settings()
    local start_pos = { x = vehicle.position.x, y = vehicle.position.y }
    local goal_pos = { x = ctx.goal.x, y = ctx.goal.y }
    local dx = goal_pos.x - start_pos.x
    local dy = goal_pos.y - start_pos.y
    local dist_to_goal = math.sqrt(dx * dx + dy * dy)

    
    if dist_to_goal < 5.0 then
      return false
    end

    local goal_angle = math.atan2(dy, dx)
    local runway_dist_goal = common_path.master_calculate_takeoff_distance(
      vehicle, goal_angle, target_liftoff_spd, liftoff_dist
    )

    local force_takeoff = (state.force_airplane_takeoff == true)
    state.force_airplane_takeoff = nil

    
    
    if not force_takeoff and dist_to_goal <= (runway_dist_goal * 2.0) then
      return false
    end

    local candidate_angles = build_16_candidate_angles(goal_angle)
    local nose_angle = (vehicle.orientation ~= nil) and common_path.orientation_to_angle(vehicle.orientation) or nil
    if nose_angle then
      local two_pi = 2.0 * math.pi
      table.sort(candidate_angles, function(a, b)
        local ga = math.abs((a - goal_angle + math.pi) % two_pi - math.pi)
        local gb = math.abs((b - goal_angle + math.pi) % two_pi - math.pi)
        local na = math.abs((a - nose_angle + math.pi) % two_pi - math.pi)
        local nb = math.abs((b - nose_angle + math.pi) % two_pi - math.pi)
        return (ga + 0.15 * na) < (gb + 0.15 * nb)
      end)
    end
    local _, ground_layers = get_ground_prototype(vehicle)
    local approved_end = nil
    local approved_angle = goal_angle

    
    for _, ang in ipairs(candidate_angles) do
      local cand_runway_dist, cand_ground_dist = common_path.master_calculate_takeoff_distance(
        vehicle, ang, target_liftoff_spd, liftoff_dist
      )
      local cos_a = math.cos(ang)
      local sin_a = math.sin(ang)
      local c_end = {
        x = start_pos.x + cos_a * cand_runway_dist,
        y = start_pos.y + sin_a * cand_runway_dist
      }

      local is_clear = false
      local c_amph = nil

      if cand_ground_dist > 0.5 and cand_ground_dist < (cand_runway_dist - 0.5) then
        c_amph = {
          x = start_pos.x + cos_a * cand_ground_dist,
          y = start_pos.y + sin_a * cand_ground_dist
        }
        local ground_ok = common_path.master_validate_direct_path(
          { { position = start_pos }, { position = c_amph } },
          vehicle, state, bounding_box, avoid_rocks, avoid_trees,
          { is_departure = true, override_mtype = "ground", override_mask_layers = ground_layers }
        )
        if ground_ok then
          is_clear = common_path.master_validate_direct_path(
            { { position = c_amph }, { position = c_end } },
            vehicle, state, bounding_box, avoid_rocks, avoid_trees,
            { override_mtype = "amphibious", override_mask_layers = ground_layers }
          )
        end
      elseif cand_ground_dist <= 0.5 then
        is_clear = common_path.master_validate_direct_path(
          { { position = start_pos }, { position = c_end } },
          vehicle, state, bounding_box, avoid_rocks, avoid_trees,
          { is_departure = true, override_mtype = "amphibious", override_mask_layers = ground_layers }
        )
      else
        is_clear = common_path.master_validate_direct_path(
          { { position = start_pos }, { position = c_end } },
          vehicle, state, bounding_box, avoid_rocks, avoid_trees,
          { is_departure = true, override_mtype = "ground", override_mask_layers = ground_layers }
        )
      end

      if is_clear then
        approved_end = c_end
        approved_angle = ang
        break
      end
    end

    if not approved_end then
      cancel_airplane_route(state, vehicle, "no-takeoff-space")
      return true
    end

    
    
    local approved_landing_start = common_path.plan_airplane_landing_strip(
      vehicle, state, approved_end, goal_pos, bounding_box, avoid_rocks, avoid_trees, approved_angle
    )

    
    
    local full_path = {
      { position = { x = start_pos.x, y = start_pos.y } },
      { position = approved_end }
    }

    local flight_raw = common_path.build_airplane_flight_segment(
      vehicle, state, approved_end, approved_angle, approved_landing_start, goal_pos
    )
    for i = 2, #flight_raw do
      table.insert(full_path, flight_raw[i])
    end

    local last_pt = full_path[#full_path] and full_path[#full_path].position
    if not last_pt or math.abs(last_pt.x - goal_pos.x) > 0.25 or math.abs(last_pt.y - goal_pos.y) > 0.25 then
      table.insert(full_path, { position = goal_pos })
    end

    
    if common_path.remove_path_rendering then
      common_path.remove_path_rendering(state)
    end
    state.path = full_path
    state.is_taking_off = true
    state.locked_airplane_route = true
    state.runway_end = approved_end
    state.landing_start = approved_landing_start
    state.is_driving = true
    state.active_destination = state.goal
    state.departed = game.tick
    state.arrived = nil

    if AD_vehicle and AD_vehicle.restore_base_friction then
      AD_vehicle.restore_base_friction(vehicle, state)
    end

    if common_path.render_target then
      common_path.render_target(state)
    end
    if common_path.render_path then
      common_path.render_path(state)
    end

    if AD_vehicle and AD_vehicle.notify then
      AD_vehicle.notify(state, {"AUTODRIVE-messages.takeoff-started"})
    end

    if common_path.advance_group_launch_queue then
      common_path.advance_group_launch_queue(state)
    end

    return true
  end

end
