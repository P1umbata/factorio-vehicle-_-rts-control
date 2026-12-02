



return function(common_path)

  
  
  
  
  
  
  
  
  
  
  
  
  
  common_path.master_calculate_takeoff_distance = function(vehicle, target_angle, target_liftoff_spd, liftoff_dist_tiles)
    if not (vehicle and vehicle.valid) then return 25.0 end

    
    local liftoff_spd = target_liftoff_spd
    if not liftoff_spd then
      local spd_kmh = (settings.global and settings.global["raven2-liftoff-speed"] and settings.global["raven2-liftoff-speed"].value) or 50.0
      liftoff_spd = spd_kmh / 215.0
    end
    local liftoff_dist = liftoff_dist_tiles
    if not liftoff_dist then
      liftoff_dist = (settings.global and settings.global["raven2-liftoff-distance"] and settings.global["raven2-liftoff-distance"].value) or 15.0
    end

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
    local max_ticks = 400
    local tick_count = 0

    while sim_spd < liftoff_spd and tick_count < max_ticks do
      tick_count = tick_count + 1
      engine_spd = math.min(1.0, engine_spd + (0.033 + sim_spd / 9.0))
      local d_spd = engine_spd * thrust_pct * native_accel * fuel_mult * exo_mult / mass / 2.1
      sim_spd = math.max(0.01, sim_spd + d_spd)

      
      local friction_factor = math.max(0.0, 2.5 * (1.25 - math.pow(1.0 + (sim_spd / liftoff_spd) * 0.05, 33) / 4.1))
      sim_spd = sim_spd * (1.0 - base_friction * friction_factor)

      accel_dist = accel_dist + sim_spd
    end

    
    local turn_dist = 0.0
    if target_angle and vehicle.orientation then
      local target_orient = (target_angle / (2 * math.pi) + 0.25) % 1.0
      local d_orient = math.abs(vehicle.orientation - target_orient)
      if d_orient > 0.5 then d_orient = 1.0 - d_orient end
      local rot_spd = proto.rotation_speed or 0.005
      local turn_ticks = math.ceil(d_orient / math.max(0.001, rot_spd))
      turn_dist = turn_ticks * math.min(liftoff_spd * 0.4, 0.10)
    end

    
    local total_dist = turn_dist + accel_dist + liftoff_dist + 5.0
    return math.max(25.0, total_dist)
  end

  
  
  
  
  
  
  
  
  
  
  
  
  
  
  common_path.plan_airplane_takeoff = function(state, ctx, bounding_box, avoid_rocks, avoid_trees)
    local vehicle = (state and state.entity) or (ctx and ctx.vehicle)
    if not (vehicle and vehicle.valid and ctx and ctx.goal) then return false end

    
    local v_name = vehicle.name
    if not (v_name and v_name == "raven2-1") then
      return false
    end

    
    local liftoff_spd_kmh = (settings.global and settings.global["raven2-liftoff-speed"] and settings.global["raven2-liftoff-speed"].value) or 50.0
    local target_liftoff_spd = liftoff_spd_kmh / 215.0

    local liftoff_dist = 15.0
    if settings.global and settings.global["raven2-liftoff-distance"] then
      liftoff_dist = settings.global["raven2-liftoff-distance"].value or 15.0
    end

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

    
    
    if dist_to_goal < runway_dist_goal then
      local direct_ground_test = {
        { position = { x = start_pos.x, y = start_pos.y } },
        { position = { x = goal_pos.x, y = goal_pos.y } }
      }
      local is_ground_clear = common_path.master_validate_direct_path(
        direct_ground_test, vehicle, state, bounding_box, avoid_rocks, avoid_trees
      )
      if is_ground_clear then
        return false
      end
    end

    local step_22_5 = math.pi / 8

    
    local candidate_angles = {
      goal_angle,                       
      goal_angle + step_22_5,           
      goal_angle - step_22_5,           
      goal_angle + (step_22_5 * 2),     
      goal_angle - (step_22_5 * 2),     
      goal_angle + (step_22_5 * 3),     
      goal_angle - (step_22_5 * 3),     
      goal_angle + (step_22_5 * 4),     
      goal_angle - (step_22_5 * 4),     
      goal_angle + (step_22_5 * 5),     
      goal_angle - (step_22_5 * 5),     
      goal_angle + (step_22_5 * 6),     
      goal_angle - (step_22_5 * 6),     
      goal_angle + (step_22_5 * 7),     
      goal_angle - (step_22_5 * 7),     
      goal_angle + math.pi,             
    }

    local approved_end = nil

    
    for _, ang in ipairs(candidate_angles) do
      local cand_runway_dist = common_path.master_calculate_takeoff_distance(
        vehicle, ang, target_liftoff_spd, liftoff_dist
      )
      local c_end = {
        x = start_pos.x + math.cos(ang) * cand_runway_dist,
        y = start_pos.y + math.sin(ang) * cand_runway_dist
      }
      local test_path = {
        { position = { x = start_pos.x, y = start_pos.y } },
        { position = c_end }
      }

      local is_clear = common_path.master_validate_direct_path(
        test_path, vehicle, state, bounding_box, avoid_rocks, avoid_trees, { is_departure = true }
      )

      if is_clear then
        approved_end = c_end
        break
      end
    end

    
    if not approved_end then
      local p = (state.owner and game.players[state.owner]) or vehicle.last_user or (game.players and game.players[1])
      if p and p.valid and p.create_local_flying_text then
        p.create_local_flying_text{
          position = vehicle.position,
          text = {"AUTODRIVE-messages.no-takeoff-space"},
          color = { r = 1.0, g = 0.25, b = 0.25 }
        }
      end

      
      state.path = nil
      state.goal = nil
      state.is_taking_off = nil
      if common_path.remove_path_rendering then
        common_path.remove_path_rendering(state)
      end
      if AD_vehicle and AD_vehicle.remove_vehicle then
        AD_vehicle.remove_vehicle(state)
      end
      return true
    end

    
    local full_path = {
      { position = { x = start_pos.x, y = start_pos.y } },
      { position = approved_end }
    }

    local flight_raw = {
      { position = approved_end },
      { position = goal_pos }
    }
    if common_path.subdivide_long_segments then
      flight_raw = common_path.subdivide_long_segments(flight_raw, 40.0)
    end

    for i = 2, #flight_raw do
      table.insert(full_path, flight_raw[i])
    end

    
    if common_path.remove_path_rendering then
      common_path.remove_path_rendering(state)
    end
    state.path = full_path
    state.is_taking_off = true
    state.runway_end = approved_end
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
