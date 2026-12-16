




return function(driving)

  
  
  
  
  
  driving.master_get_vehicle_deceleration = function(vehicle, state)
    if state and state.dynamic_decel and state.dynamic_decel >= 0.00015 and state.dynamic_decel <= 0.0150 then
      return state.dynamic_decel
    end
    if not (vehicle and vehicle.valid) then return 0.0016 end

    local proto = vehicle.prototype
    local w = proto and proto.weight
    local weight = (w and w > 0) and w or 1000.0

    
    local f_mod = 1.0
    if vehicle.type == "car" then
      local f = vehicle.friction_modifier
      if f ~= nil then f_mod = f end
    end
    f_mod = math.max(0.0, math.min(10.0, f_mod))

    
    
    
    local weight_ratio = 700.0 / math.max(300.0, weight)
    local a_brake = 0.0012 * math.sqrt(weight_ratio)

    
    local grip_factor = math.max(0.1, math.min(2.5, f_mod))
    local a_friction = 0.00015 * grip_factor

    local a_total = a_brake + a_friction
    return math.max(0.00015, math.min(0.0040, a_total))
  end

  
  
  
  
  
  
  
  
  
  
  
  driving.master_calculate_path_distance = function(vehicle_pos, path, target_wpt, max_lookahead)
    if not vehicle_pos then return 0.0 end
    local max_dist = max_lookahead or 200.0

    local function get_xy(pt)
      if not pt then return nil end
      local pos = pt.position or pt
      return pos.x, pos.y
    end

    local tgt_x, tgt_y = get_xy(target_wpt)

    if not (path and #path > 0) then
      if tgt_x and tgt_y then
        local dx = tgt_x - vehicle_pos.x
        local dy = tgt_y - vehicle_pos.y
        return math.sqrt(dx * dx + dy * dy)
      end
      return 0.0
    end

    local total_dist = 0.0
    local prev_x = vehicle_pos.x
    local prev_y = vehicle_pos.y

    for i = 1, #path do
      local node = path[i]
      local nx, ny = get_xy(node)
      if nx and ny then
        local dx = nx - prev_x
        local dy = ny - prev_y
        local d = math.sqrt(dx * dx + dy * dy)
        total_dist = total_dist + d
        prev_x = nx
        prev_y = ny

        if total_dist > max_dist then
          return total_dist
        end

        if tgt_x and tgt_y then
          local d_tgt = math.sqrt((nx - tgt_x)^2 + (ny - tgt_y)^2)
          if d_tgt <= 1.8 then
            return total_dist
          end
        end
        if node == target_wpt
           or (target_wpt and target_wpt.id and (node.waypoint_id == target_wpt.id or node.id == target_wpt.id))
           or (node.is_loop_waypoint and target_wpt and target_wpt.waypoint_idx and node.waypoint_idx == target_wpt.waypoint_idx) then
          return total_dist
        end
      end
    end

    if tgt_x and tgt_y then
      local dx = tgt_x - prev_x
      local dy = tgt_y - prev_y
      total_dist = total_dist + math.sqrt(dx * dx + dy * dy)
    end

    return total_dist
  end

  
  
  
  
  
  
  
  
  
  
  
  
  
  driving.master_calculate_deceleration_limit = function(vehicle, current_speed, dist_to_target, target_end_speed, margin, state, override_lookahead)
    target_end_speed = target_end_speed or 0.0
    margin = margin or 0.0
    dist_to_target = math.max(0.0, dist_to_target or 0.0)

    local a_decel = driving.master_get_vehicle_deceleration(vehicle, state)
    local v_curr = math.max(0.0, current_speed or 0.0)

    local lookahead
    if override_lookahead and override_lookahead > 0 then
      lookahead = override_lookahead + margin
    else
      
      local delta_v_sq = math.max(0.0, v_curr * v_curr - target_end_speed * target_end_speed)
      local brake_dist = delta_v_sq / (2.0 * a_decel)
      lookahead = math.max(15.0, brake_dist + margin + 5.0)
    end

    if dist_to_target > lookahead then
      return nil, false
    end

    local d_eff = math.max(0.0, dist_to_target - margin)
    local v_kinematic_sq = target_end_speed * target_end_speed + 2.0 * a_decel * d_eff
    local v_kinematic = math.sqrt(math.max(0.0, v_kinematic_sq))

    return v_kinematic, true
  end

  
  
  
  
  
  
  
  
  
  
  driving.master_get_braking_distance = function(vehicle, current_speed, target_speed, state)
    target_speed = target_speed or 0.0
    local cur_spd = math.abs(current_speed or (vehicle and vehicle.speed) or 0.0)
    if cur_spd <= target_speed then return 0.0 end

    local a_decel = driving.master_get_vehicle_deceleration(vehicle, state)
    local delta_v_sq = math.max(0.0, cur_spd * cur_spd - target_speed * target_speed)
    local dist = delta_v_sq / (2.0 * a_decel)
    return dist + 1.0
  end

  local LOOKAHEAD_CACHE_TTL = 30

  local function is_speed_cache_valid(cached_tick, cached_mode, cached_takeoff, cached_sgen, dirty, state, tick, sgen)
    if not state or dirty or not cached_tick then return false end
    if cached_sgen ~= sgen or cached_mode ~= state.drive_mode then return false end
    local cur_takeoff = (state.is_taking_off and true or false)
    if cached_takeoff ~= cur_takeoff then return false end
    return tick >= cached_tick and (tick - cached_tick) < LOOKAHEAD_CACHE_TTL
  end

  local function eval_vehicle_max_fuel_speed(vehicle, state, proto_override)
    local train = vehicle.train
    if train and train.valid then
      return math.max(math.abs(train.max_forward_speed or 0), math.abs(train.max_backward_speed or 0))
    end

    local is_override_flying = (proto_override and proto_override.valid)
                           and (AD_vehicle and AD_vehicle.is_flying_vehicle and AD_vehicle.is_flying_vehicle(proto_override))
    local mod_cap = is_override_flying
                and (1000.0 / 216.0)
                 or ((AD_vehicle and AD_vehicle.get_max_speed and AD_vehicle.get_max_speed(vehicle)) or (100.0 / 216.0))
    if not is_override_flying and state and state.drive_mode == "convoy" then
      local convoy_cap = (mod.settings and mod.settings.convoy_max_speed_tiles)
                      or ((mod.settings and mod.settings.convoy_max_speed) and (mod.settings.convoy_max_speed / 216.0))
                      or mod_cap
      mod_cap = math.min(mod_cap, convoy_cap)
    end

    if vehicle.type ~= "car" and not (proto_override and proto_override.valid) then
      return mod_cap
    end

    
    local fuel_speed_mult = 1.0
    local burner = vehicle.burner
    if burner and burner.valid then
      local burning = burner.currently_burning
      local item_proto = burning and burning.name
      local q_proto = burning and burning.quality
      if not item_proto then
        local inv = burner.inventory or (vehicle.get_fuel_inventory and vehicle.get_fuel_inventory())
        if inv and inv.valid and not inv.is_empty() then
          for i = 1, #inv do
            local stack = inv[i]
            if stack and stack.valid_for_read then
              item_proto = stack.prototype
              q_proto = stack.quality
              break
            end
          end
        end
      end
      if item_proto then
        local fuel_qual = (q_proto and q_proto.level) or 0
        local base_mult = item_proto.fuel_top_speed_multiplier or 1.0
        local qual_bonus = item_proto.fuel_top_speed_multiplier_quality_bonus or 0.0
        fuel_speed_mult = math.max(0.1, base_mult + qual_bonus * fuel_qual)
      end
    end

    
    local exo_mult = 1.0
    if vehicle.grid and vehicle.grid.valid then
      for _, eq in pairs(vehicle.grid.equipment) do
        if eq.valid and eq.type == "movement-bonus-equipment" then
          exo_mult = exo_mult + (eq.movement_bonus or 0.0)
        end
      end
    end

    
    local proto = (proto_override and proto_override.valid) and proto_override or vehicle.prototype
    local ptype = (proto and proto.type) or vehicle.type
    local pname = (proto and proto.name) or vehicle.name
    local pmap = mod and mod.prototypes and mod.prototypes.vehicles and mod.prototypes.vehicles.map
              and mod.prototypes.vehicles.map[ptype] and mod.prototypes.vehicles.map[ptype][pname]
    local consumption = (proto and proto.consumption) or 0.0
    local p_eff = (proto and proto.effectivity) or 1.0
    local b_eff = (proto and proto.burner_prototype and proto.burner_prototype.effectivity) or 1.0
    local raw_energy = (pmap and pmap.raw_accel_energy_per_tick) or (consumption * p_eff * b_eff)

    local v_fuel = mod_cap
    if raw_energy and raw_energy > 0 then
      local weight = math.max(100.0, (pmap and pmap.weight) or (proto and proto.weight) or 1000.0)
      local friction_force = (pmap and pmap.friction_force) or (proto and proto.friction_force) or 0.002
      local terrain_mod = (pmap and pmap.terrain_friction_modifier) or (proto and proto.terrain_friction_modifier) or 1.0
      local eff_friction = math.max(0.0001, math.min(0.5, friction_force * (1.0 + terrain_mod * (0.8 - 1.0))))
      local f_mod = 1.0 - eff_friction
      local f_sq = f_mod * f_mod
      local accel_energy = raw_energy * fuel_speed_mult
      local max_energy = (f_sq < 0.99999) and (accel_energy * f_sq / (1.0 - f_sq)) or (accel_energy * 100000.0)
      local v_tiles_sec = math.sqrt(math.max(0.0, max_energy / (0.5 * weight))) * exo_mult
      v_fuel = v_tiles_sec / 60.0
    end

    return (mod_cap and mod_cap > 0) and math.min(v_fuel, mod_cap) or v_fuel
  end

  
  
  
  
  
  
  
  
  
  
  driving.master_get_vehicle_max_fuel_speed = function(vehicle, state, proto_override)
    if not (vehicle and vehicle.valid) then return 0.0, nil end

    if proto_override and proto_override.valid then
      return eval_vehicle_max_fuel_speed(vehicle, state, proto_override), nil
    end

    local tick = (game and game.tick) or 0
    local sgen = (mod.settings_generation or 0)
    if state and state.fuel_speed_val ~= nil
       and is_speed_cache_valid(state.fuel_speed_tick, state.fuel_speed_mode, state.fuel_speed_takeoff, state.fuel_speed_sgen, state.fuel_speed_dirty, state, tick, sgen) then
      return state.fuel_speed_val, nil
    end

    local v_max = eval_vehicle_max_fuel_speed(vehicle, state, nil)
    if state then
      state.fuel_speed_tick = tick
      state.fuel_speed_val = v_max
      state.fuel_speed_mode = state.drive_mode
      state.fuel_speed_takeoff = (state.is_taking_off and true or false)
      state.fuel_speed_sgen = sgen
      state.fuel_speed_dirty = nil
    end
    return v_max, nil
  end

  
  
  
  
  
  
  
  
  
  driving.master_get_fixed_lookahead_distance = function(vehicle, state)
    if not (vehicle and vehicle.valid) then return 15.0, 0.0 end

    local tick = (game and game.tick) or 0
    local sgen = (mod.settings_generation or 0)
    if state and state.fixed_lookahead_dist ~= nil
       and is_speed_cache_valid(state.fixed_lookahead_tick, state.fixed_lookahead_mode, state.fixed_lookahead_takeoff, state.fixed_lookahead_sgen, state.fixed_lookahead_dirty, state, tick, sgen) then
      return state.fixed_lookahead_dist, state.fixed_lookahead_v_max or 0.0
    end

    local v_max = driving.master_get_vehicle_max_fuel_speed(vehicle, state)
    local full_brake_dist = driving.master_get_braking_distance(vehicle, v_max, 0.0, nil)
    local fixed_dist = math.max(15.0, full_brake_dist)

    if state then
      state.fixed_lookahead_tick = tick
      state.fixed_lookahead_v_max = v_max
      state.fixed_lookahead_dist = fixed_dist
      state.fixed_lookahead_mode = state.drive_mode
      state.fixed_lookahead_takeoff = (state.is_taking_off and true or false)
      state.fixed_lookahead_sgen = sgen
      state.fixed_lookahead_dirty = nil
    end
    return fixed_dist, v_max
  end

  
  
  
  
  
  
  
  
  
  
  driving.master_get_final_approach_rings = function(vehicle, state, mtype)
    if not (vehicle and vehicle.valid) then return nil end
    if state and state.is_taking_off then return nil end

    mtype = mtype or (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground"
    local _, _, v_size = AD_vehicle and AD_vehicle.master_get_vehicle_buffer and AD_vehicle.master_get_vehicle_buffer(vehicle, state)
    local v_radius = (v_size and v_size * 0.5) or (state and state.radius) or 1.5

    if mtype == "flying" then
      return {
        r1 = 20.0,
        v1 = 0.35,
        r2 = 11.0,
        v2 = 0.18,
        r3 = 5.0,
        v3 = 0.07,
        r_core = 1.2,
      }
    elseif mtype == "water" then
      return {
        r1 = math.max(12.0, v_radius + 7.0),
        v1 = 0.22,
        r2 = math.max(7.0, v_radius + 4.0),
        v2 = 0.11,
        r3 = math.max(3.5, v_radius + 2.0),
        v3 = 0.04,
        r_core = 0.8,
      }
    end

    return {
      r1 = math.max(8.0, v_radius + 5.0),
      v1 = 0.28,
      r2 = math.max(4.0, v_radius + 2.5),
      v2 = 0.14,
      r3 = 1.8,
      v3 = 0.05,
      r_core = 0.5,
    }
  end

  
  
  
  
  
  
  
  
  
  
  driving.master_evaluate_ring_speed_cap = function(dist_to_center, cur_speed, rings)
    if not (rings and dist_to_center) then
      return nil, false, false, nil, nil
    end

    local spd = math.abs(cur_speed or 0.0)
    local ring_cap, in_inner, ring_idx
    if dist_to_center <= rings.r3 then
      ring_cap, in_inner, ring_idx = rings.v3, true, 3
    elseif dist_to_center <= rings.r2 then
      ring_cap, in_inner, ring_idx = rings.v2, false, 2
    elseif dist_to_center <= rings.r1 then
      ring_cap, in_inner, ring_idx = rings.v1, false, 1
    else
      return nil, false, false, nil, nil
    end

    local speed_buffer = math.max(0.025, ring_cap * 0.18)
    local hard_cap = ring_cap + speed_buffer
    return ring_cap, in_inner, (spd > ring_cap), ring_idx, hard_cap
  end

  
  
  
  
  
  
  
  
  
  
  
  driving.master_clamp_ring_overspeed = function(vehicle, state, ring_cap, hard_cap)
    if not (vehicle and vehicle.valid and vehicle.type == "car" and ring_cap) then
      return false
    end

    local limit = hard_cap or (ring_cap + math.max(0.025, ring_cap * 0.18))
    local raw_spd = vehicle.speed or 0
    local abs_spd = math.abs(raw_spd)
    if abs_spd <= limit then
      return false
    end

    local sign = (raw_spd < 0) and -1 or 1
    local excess = abs_spd - ring_cap
    local step = math.max(0.02, excess * 0.40)
    local next_spd = math.max(ring_cap, abs_spd - step)

    vehicle.speed = sign * next_spd
    if state then
      state.last_v_speed = next_spd
    end
    return true
  end

  
  
  
  
  
  
  
  
  
  
  
  
  driving.master_apply_flying_friction = function(vehicle, state, pdata, dist, is_hard_stop, target_speed)
    if not (vehicle and vehicle.valid and vehicle.type == "car") then return end
    if state and state.is_taking_off then return end
    pdata = pdata or (AD_vehicle and AD_vehicle.master_get_prototype_data and AD_vehicle.master_get_prototype_data(vehicle, state))
    local base_f = (pdata and pdata.base_friction) or (AD_vehicle and AD_vehicle.get_base_friction and AD_vehicle.get_base_friction(vehicle, state)) or 1.0
    local cur_f = vehicle.friction_modifier or base_f
    local friction_horizon = (state and state.active_ring_r1) or 12.0

    local target_f = base_f
    if is_hard_stop then
      target_f = 20.0
    elseif dist and dist <= friction_horizon then
      local progress = math.max(0.0, math.min(1.0, 1.0 - (dist / friction_horizon)))
      target_f = base_f + (22.0 - base_f) * (progress * progress)
    elseif target_speed and target_speed >= 0 then
      local cur_v_spd = math.abs(vehicle.speed or 0)
      if cur_v_spd > target_speed then
        local speed_ratio = math.min(1.0, (cur_v_spd - target_speed) / math.max(0.01, cur_v_spd))
        target_f = base_f + (15.0 - base_f) * speed_ratio
      end
    end

    local max_step = (is_hard_stop or (state and state.active_ring_overspeed)) and 2.0 or 0.8
    local next_f = cur_f
    if cur_f < target_f then
      next_f = math.min(target_f, cur_f + max_step)
    elseif cur_f > target_f then
      next_f = math.max(target_f, cur_f - (max_step * 1.5))
    end

    if math.abs(next_f - cur_f) > 0.01 then
      vehicle.friction_modifier = next_f
    end
  end

  
  
  
  
  
  
  
  
  driving.master_restore_flying_friction = function(vehicle, state, pdata)
    if not (vehicle and vehicle.valid and vehicle.type == "car") then return end
    pdata = pdata or (AD_vehicle and AD_vehicle.master_get_prototype_data and AD_vehicle.master_get_prototype_data(vehicle, state))
    local base_f = (pdata and pdata.base_friction) or (AD_vehicle and AD_vehicle.get_base_friction and AD_vehicle.get_base_friction(vehicle, state)) or 1.0
    local cur_f = vehicle.friction_modifier or base_f
    if cur_f > base_f then
      local next_f = math.max(base_f, cur_f - 1.5)
      vehicle.friction_modifier = next_f
    end
  end

  
  
  
  
  
  
  
  
  
  
  
  
  driving.master_brake_to_speed = function(state, vehicle, target_speed, dist_to_target, is_hard_stop, flags)
    if not (vehicle and vehicle.valid) then return false, true end
    target_speed = target_speed or 0.0

    local pdata = AD_vehicle and AD_vehicle.master_get_prototype_data and AD_vehicle.master_get_prototype_data(vehicle, state)
    local mtype = (pdata and pdata.mtype) or (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground"
    local is_spider = (pdata and pdata.is_spider) or (state and state.is_spider) or (vehicle.type == "spider-vehicle")
    local cur_spd = vehicle.speed or 0.0
    local abs_spd = math.abs(cur_spd)

    
    
    if mtype == "flying" then
      driving.master_apply_flying_friction(vehicle, state, pdata, dist_to_target, is_hard_stop, target_speed)
      if is_spider then
        if target_speed <= 0.005 and (is_hard_stop or abs_spd <= 0.005 or (dist_to_target and dist_to_target <= 1.0)) then
          vehicle.autopilot_destination = nil
          if vehicle.stop_spider then vehicle.stop_spider() end
          return false, true
        end
        return true, false
      end
    end

    
    if is_spider and mtype ~= "flying" then
      if target_speed <= 0.005 and (is_hard_stop or abs_spd <= 0.005 or (dist_to_target and dist_to_target <= 1.0)) then
        vehicle.autopilot_destination = nil
        if vehicle.stop_spider then vehicle.stop_spider() end
        return false, true
      end
      return true, false
    end

    
    if vehicle.type == "car" then
      
      if target_speed <= 0.005 and (is_hard_stop or abs_spd <= 0.005 or (state and state.arrived and not state.pending_stop)) then
        driving.master_hold_vehicle_stop(state, vehicle, true)
        return false, true
      end

      local deadband = 0.003
      local allow_dir = flags and flags.allow_other_direction
      local dir = (flags and flags.direction ~= nil) and flags.direction
               or ((allow_dir and vehicle.riding_state) and vehicle.riding_state.direction)
               or defines.riding.direction.straight
      
      if abs_spd > target_speed + deadband then
        local brake_accel = defines.riding.acceleration.braking

        vehicle.riding_state = {
          acceleration = brake_accel,
          direction = dir
        }
        if state then
          state.last_autodrive_rs = vehicle.riding_state
        end
        return true, false

      
      else
        vehicle.riding_state = {
          acceleration = defines.riding.acceleration.nothing,
          direction = dir
        }
        if state then
          state.last_autodrive_rs = vehicle.riding_state
        end
        return false, true
      end
    end

    return false, true
  end

  local SPIDER_BRAKE_STICKERS = {
    [1] = (AD and AD.brake_sticker_r1_name) or "autodrive-brake-sticker-r1",
    [2] = (AD and AD.brake_sticker_r2_name) or "autodrive-brake-sticker-r2",
    [3] = (AD and AD.brake_sticker_r3_name) or "autodrive-brake-sticker-r3",
  }

  local function is_our_brake_sticker(sticker_name)
    for _, n in ipairs(SPIDER_BRAKE_STICKERS) do
      if sticker_name == n then return true end
    end
    return false
  end

  
  
  
  
  driving.master_clear_spider_ring_stickers = function(vehicle, state)
    if state then
      state.active_brake_sticker_idx = nil
      state.active_brake_sticker_tick = nil
    end
    if not (vehicle and vehicle.valid) then return end
    local stickers = vehicle.stickers
    if not stickers then return end
    for _, st in ipairs(stickers) do
      if st and st.valid and is_our_brake_sticker(st.name) then
        st.destroy()
      end
    end
  end

  
  
  
  
  driving.master_apply_spider_ring_sticker = function(vehicle, state, ring_idx)
    if not (vehicle and vehicle.valid and vehicle.surface and vehicle.surface.valid) then return end
    local target_name = SPIDER_BRAKE_STICKERS[ring_idx]
    if not target_name then
      driving.master_clear_spider_ring_stickers(vehicle, state)
      return
    end

    local tick = (game and game.tick) or 0
    if state and state.active_brake_sticker_idx == ring_idx and state.active_brake_sticker_tick
       and (tick - state.active_brake_sticker_tick) < 90 then
      return
    end

    
    local stickers = vehicle.stickers
    if stickers then
      for _, st in ipairs(stickers) do
        if st and st.valid and is_our_brake_sticker(st.name) then
          st.destroy()
        end
      end
    end

    vehicle.surface.create_entity({
      name = target_name,
      position = vehicle.position,
      force = vehicle.force,
      target = vehicle,
    })

    if state then
      state.active_brake_sticker_idx = ring_idx
      state.active_brake_sticker_tick = tick
    end
  end

  
  
  
  
  
  driving.master_hold_vehicle_stop = function(state, vehicle, force_zero, flags)
    if not (vehicle and vehicle.valid) then return end
    local is_spider = state and (state.is_spider or vehicle.type == "spider-vehicle")
    if is_spider then
      driving.master_clear_spider_ring_stickers(vehicle, state)
      vehicle.autopilot_destination = nil
      if vehicle.stop_spider then
        vehicle.stop_spider()
      end
      return
    end

    if vehicle.type == "car" then
      local cur_speed = math.abs(vehicle.speed or 0)
      local mtype = AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle) or "ground"
      local keep_steering = flags and flags.keep_steering
      local hold_dir = (flags and flags.direction ~= nil) and flags.direction or defines.riding.direction.straight

      if force_zero or (state and state.arrived) or cur_speed <= 0.005 then
        if state and not keep_steering then
          state.steering_direction = nil
          state.steering_needs_crawl = nil
          state.is_turning_in_place = nil
        end
        vehicle.speed = 0
        if mtype == "flying" then
          if vehicle.friction_modifier ~= 50.0 then
            vehicle.friction_modifier = 50.0
          end
        elseif AD_vehicle and AD_vehicle.restore_base_friction then
          AD_vehicle.restore_base_friction(vehicle, state)
        end

        local driver = vehicle.get_driver()
        local has_real_driver = driver and driver.valid and not (AD and AD.is_dummy and AD.is_dummy(driver))
        local hold_accel = (has_real_driver or keep_steering) and defines.riding.acceleration.nothing or defines.riding.acceleration.braking

        vehicle.riding_state = {
          acceleration = hold_accel,
          direction = hold_dir
        }
        if state then
          state.last_autodrive_rs = vehicle.riding_state
          if has_real_driver then
            state.riding_state = nil
          end
        end
      else
        
        driving.master_brake_to_speed(state, vehicle, 0.0, nil, false, flags)
      end
    end
  end

end
