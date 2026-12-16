


return function(common_vehicle)

  
  local AuraGeometry = require("scripts.vehicles.movement.aura_geometry")
  
  local AuraRescue   = require("scripts.vehicles.movement.aura_rescue")
  
  local Validator    = require("scripts.vehicle_groups.validator")

  
  local get_obb = AuraGeometry.get_obb
  local check_obb_intersection = AuraGeometry.check_obb_intersection

  
  common_vehicle.find_clear_rescue_point = AuraRescue.find_clear_rescue_point
  common_vehicle.can_start_rescue = AuraRescue.can_start_rescue
  common_vehicle.finish_rescue = AuraRescue.finish_rescue
  common_vehicle.request_rescue_slot = AuraRescue.can_start_rescue
  common_vehicle.release_rescue_slot = AuraRescue.finish_rescue
  common_vehicle.scan_surroundings = AuraRescue.scan_surroundings
  common_vehicle.is_in_hazard = AuraRescue.is_in_hazard
  common_vehicle.get_hazard_count = AuraRescue.get_hazard_count
  common_vehicle.is_rear_sector_clear = AuraRescue.is_rear_sector_clear

  
  
  
  
  
  
  
  
  
  local function has_active_movement_order(state)
    
    if not state then return false end
    
    
    
    
    return (state.goal ~= nil) or
           (state.saved_main_goal ~= nil) or
           (state.is_rescue_routing == true) or
           (state.path ~= nil and #state.path > 0) or
           (state.follow ~= nil) or
           (state.follow_vehicle_id ~= nil) or
           (state.follow_player_index ~= nil) or
           (state.drive_mode == "follow_player") or
           (state.drive_mode == "convoy" and state.convoy_status == "driving")
  end
  common_vehicle.has_active_movement_order = has_active_movement_order

  
  
  
  
  
  
  
  
  
  local function is_flying_or_spider(vehicle_or_state)
    
    if not vehicle_or_state then return false end
    
    local get_mtype = (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type)
      or (common_vehicle and common_vehicle.master_get_vehicle_movement_type)
    if get_mtype then
      local mtype = get_mtype(vehicle_or_state)
      return mtype == "flying" or mtype == "spider"
    end
    return false
  end
  common_vehicle.is_flying_or_spider = is_flying_or_spider

  
  
  
  
  
  
  
  
  
  local function is_real_player_driver(ent)
    if not (ent and ent.valid) then return false end
    if ent.object_name == "LuaPlayer" then return true end
    if ent.object_name == "LuaEntity" then
      
      if AD and AD.is_dummy and AD.is_dummy(ent) then return false end
      return (ent.player ~= nil or ent.associated_player ~= nil)
    end
    return false
  end

  
  
  
  
  
  
  
  
  
  common_vehicle.has_active_aura_goal = function(state)
    if not state then return false end
    
    if is_flying_or_spider(state) then
      return false
    end

    
    if state.arrived then
      return false
    end

    
    
    
    
    
    if (state.hot_aura_ticks and state.hot_aura_ticks > 0)
       or (state.touch_push_ticks and state.touch_push_ticks > 0)
       or (state.aura_override_ticks and state.aura_override_ticks > 0)
       or state.is_rescue_routing then
      return true
    end

    
    
    
    if state.is_awaiting_engine_path or state.path_request or state.is_awaiting_extension_path or state.is_awaiting_queue or (state.status == "waiting_path") then
      return false
    end
    
    local gdata_aura = state.launch_group_id and mod.group_launches and mod.group_launches[state.launch_group_id]
    if gdata_aura and ((state.launch_group_index or 1) > (gdata_aura.current_index or 1)) then
      return false
    end
    
    if state.repath_after_tick and state.repath_after_tick > game.tick then
      
      if not (state.hot_aura_ticks and state.hot_aura_ticks > 0) and not state.is_rescue_routing then
        return false
      end
    end
    
    if state.initial_departure_delay and state.initial_departure_delay > game.tick then
      return false
    end
    
    if state.drive_mode == "convoy" and (state.convoy_status == "waiting_master_path" or state.convoy_status == "waiting_launch_turn" or state.convoy_status == "waiting_entry_path" or state.convoy_status == "waiting_departure") then
      return false
    end
    
    local is_escort = (state.follow or state.follow_vehicle_id or state.drive_mode == "follow_player" or state.drive_mode == "follow_vehicle")
    
    if is_escort and not (state.path and #state.path > 0) then
      return false
    end

    
    
    
    
    
    if (state.rescue_target or (state.rescue_ticks and state.rescue_ticks > 0) or (state.active_stuck_push and state.active_stuck_push > 0) or (state.stuck_ticks and state.stuck_ticks > 0)) then
      return true
    end

    
    local has_movement_task = (state.goal and (state.path and #state.path > 0))
      or ((state.follow or state.follow_vehicle_id or state.follow_player_index or state.drive_mode == "follow_player" or state.drive_mode == "follow_vehicle" or state.drive_mode == "convoy") and (state.path and #state.path > 0))
    if has_movement_task then
      local vehicle = state.entity
      
      if vehicle and vehicle.valid and vehicle.speed and math.abs(vehicle.speed) > 0.05 then
        return false
      end

      
      local stuck_score
      if AD_driving and AD_driving.get_stuck_level then
        stuck_score = AD_driving.get_stuck_level(state, vehicle)
      else
        stuck_score = state.stuck_level or 0
      end

      
      if stuck_score >= 4 then
        return true
      end
    end

    return false
  end

  
  
  
  
  
  
  
  
  
  
  
  common_vehicle.can_run_hot_aura = function(state, vehicle)
    if not (state and mod) then return false end
    vehicle = vehicle or state.entity
    
    if is_flying_or_spider(state or vehicle) then
      return false
    end

    
    if mod.hot_aura_tick ~= game.tick then
      mod.hot_aura_tick = game.tick
      mod.hot_aura_count = 0
    end
    mod.hot_aura_count = mod.hot_aura_count or 0

    
    if state.last_hot_aura_tick and (game.tick - state.last_hot_aura_tick < 1) then
      return false
    end

    
    
    local is_convoy_head = state.convoy_index and (state.convoy_index <= 2)
    local is_priority = is_convoy_head or (state.stuck_level and state.stuck_level >= 380) or state.is_rescue_routing

    
    if is_priority then
      if mod.hot_aura_count < 10 then
        mod.hot_aura_count = mod.hot_aura_count + 1
        state.last_hot_aura_tick = game.tick
        return true
      end
    else
      
      if mod.hot_aura_count < 10 then
        mod.hot_aura_count = mod.hot_aura_count + 1
        state.last_hot_aura_tick = game.tick
        return true
      end
    end

    return false
  end

  
  
  
  
  
  
  common_vehicle.apply_vehicle_separation_aura = function(state)

    
    
    
    
    local vehicle = state and state.entity
    if not (vehicle and vehicle.valid) then return end

    
    local driver_a = vehicle.get_driver()
    if is_real_player_driver(driver_a) and not (state.path and #state.path > 0) then
      return
    end

    
    if is_flying_or_spider(state or vehicle) then
      state.hot_aura_ticks = nil
      state.touch_push_ticks = nil
      state.aura_override_ticks = nil
      state.stuck_points = 0
      state.stuck_level = 0
      state.stuck_ticks = 0
      state.stationary_ticks = 0
      state.is_rescue_active = nil
      if state.aura_render_id and state.aura_render_id.valid then
        state.aura_render_id.destroy()
        state.aura_render_id = nil
      end
      if state.stuck_gauge_ids and AD_driving and AD_driving.clear_stuck_gauge then
        AD_driving.clear_stuck_gauge(state)
      end
      return
    end

    
    if not (mod.vehicles and vehicle.unit_number and mod.vehicles[vehicle.unit_number]) then
      return
    end

    
    local is_escort = (state.follow or state.follow_vehicle_id or state.drive_mode == "follow_player" or state.drive_mode == "follow_vehicle")
    if is_escort and not (state.path and #state.path > 0) then
      if state.stuck_ticks and state.stuck_ticks > 0 then
        state.stuck_ticks = 0
        state.stuck_points = 0
      end
      if state.stuck_gauge_ids and AD_driving and AD_driving.clear_stuck_gauge then
        AD_driving.clear_stuck_gauge(state)
      end
      return
    end

    
    local stuck_level = (AD_driving and AD_driving.get_stuck_level and AD_driving.get_stuck_level(state, vehicle)) or (state.stuck_level or 0)

    
    if state.touch_push_ticks and state.touch_push_ticks > 0 and stuck_level < 4 then
      stuck_level = 4
    end
    if state.hot_aura_ticks and state.hot_aura_ticks > 0 and stuck_level < 4 then
      stuck_level = 4
    end
    if state.is_rescue_routing and stuck_level < 300 then
      stuck_level = 300
    end
    if stuck_level >= 300 and (not state.hot_aura_ticks or state.hot_aura_ticks < 40) then
      state.hot_aura_ticks = 40
    end

    
    if stuck_level < 4 then
      state.is_rescue_active = nil
      if state.aura_render_id and state.aura_render_id.valid then
        state.aura_render_id.destroy()
        state.aura_render_id = nil
      end
      if AD_sensors and AD_sensors.thought and AD_sensors.thought.clear_state then
        AD_sensors.thought.clear_state(state, "stuck")
      end
      return
    end

    
    if not common_vehicle.has_active_aura_goal(state) then
      if state.aura_render_id and state.aura_render_id.valid then
        state.aura_render_id.destroy()
        state.aura_render_id = nil
      end
      if AD_sensors and AD_sensors.thought and AD_sensors.thought.clear_scanner_debug then
        AD_sensors.thought.clear_scanner_debug(state)
      elseif state.scanner_debug_renderings then
        for _, rid in ipairs(state.scanner_debug_renderings) do
          if rid and rid.valid then rid.destroy() end
        end
        state.scanner_debug_renderings = nil
      end
      state.hot_aura_ticks = nil
      state.touch_push_ticks = nil
      state.aura_override_ticks = nil
      state.riding_state = nil
      common_vehicle.brake(state, {allow_other_direction = true})
      return
    end

    
    
    
    local surface = vehicle.surface
    local pos_a = vehicle.position

    
    local mtype = (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle))
      or (common_vehicle and common_vehicle.master_get_vehicle_movement_type and common_vehicle.master_get_vehicle_movement_type(vehicle))
      or "ground"

    
    local m_a = common_vehicle.master_get_vehicle_metrics(vehicle, state)
    local v_w_a = m_a and m_a.width or 3.0
    local v_h_a = m_a and m_a.height or 3.0
    local v_size_a = m_a and m_a.size or 3.0

    
    local is_hot_timer = (state.hot_aura_ticks and state.hot_aura_ticks > 0) or false
    local is_severe_a = state.severe_stuck or (stuck_level >= 380) or false
    local is_hot = is_hot_timer or (stuck_level >= 300) or is_severe_a

    
    if is_hot then
      local d = state.occupants and state.occupants.dummy
      if not (d and d.valid) and AD_vehicle and AD_vehicle.update_vehicle_dummy then
        AD_vehicle.update_vehicle_dummy(vehicle, state)
      end
    end

    
    
    
    local is_takeoff = (state.is_taking_off == true)
    local is_sep_supported = (mtype == "ground" or mtype == "water") and not is_takeoff
    local sep_enabled
    if mod and mod.settings and mod.settings.separation_enabled ~= nil then
      sep_enabled = mod.settings.separation_enabled
    else
      local sep_setting = settings and settings.global and settings.global["autodrive-separation-enabled"]
      sep_enabled = (not sep_setting or sep_setting.value)
    end
    local use_predictive_sep = is_sep_supported and (AD_driving and AD_driving.separation ~= nil) and sep_enabled
    if stuck_level >= 4 and use_predictive_sep then
      
      if state.aura_render_id and state.aura_render_id.valid then
        state.aura_render_id.destroy()
        state.aura_render_id = nil
      end
      state.touch_push_ticks = nil
    end

    if stuck_level >= 4 and not use_predictive_sep then
      
      if state.aura_render_id and state.aura_render_id.valid then
        state.aura_render_id.destroy()
        state.aura_render_id = nil
      end

      
      local search_radius = v_size_a + 2.0
      local nearby = surface.find_entities_filtered{
        position = pos_a,
        radius = search_radius,
        type = {"car", "spider-vehicle"},
      }

      local obb_a_base = get_obb(pos_a, v_w_a, v_h_a, vehicle.orientation, 0.2)
      local physical_touch_count = 1
      local carte_blanche_unit = vehicle.unit_number

      
      for _, other in pairs(nearby) do
        if other.valid and other.unit_number ~= vehicle.unit_number then
          if not is_flying_or_spider(other) then
            local other_state = mod.vehicles[other.unit_number]
            local driver_other = other.get_driver()
            local is_other_player_manual = is_real_player_driver(driver_other) and (not (other_state and other_state.path and #other_state.path > 0))

            if not is_other_player_manual then
              if not other_state then
                local sensor_cnt = (AD_sensors and AD_sensors.sensor_list and #AD_sensors.sensor_list > 0 and #AD_sensors.sensor_list) or 1
                other_state = {
                  id = other.unit_number,
                  entity = other,
                  unit_number = other.unit_number,
                  surface = other.surface,
                  tick_distributor = other.unit_number % sensor_cnt,
                  cleanup_after_tick = game.tick + 180,
                }
                mod.vehicles[other.unit_number] = other_state
              end

              local pos_b = other.position
              local dist_ab = math.sqrt((pos_b.x - pos_a.x)^2 + (pos_b.y - pos_a.y)^2)
              local m_b = common_vehicle.master_get_vehicle_metrics(other, other_state)
              local v_w_b = m_b and m_b.width or 3.0
              local v_h_b = m_b and m_b.height or 3.0
              local v_size_b = m_b and m_b.size or 3.0
              local max_center_margin_b = (v_size_a + v_size_b) / 2.0 + 2.0

              local is_same_convoy = (state.drive_mode == "convoy" and other_state and other_state.drive_mode == "convoy" and state.convoy_id == other_state.convoy_id)

              if dist_ab <= max_center_margin_b and not is_same_convoy then
                local obb_b_base = get_obb(pos_b, v_w_b, v_h_b, other.orientation, 0.2)
                local is_contact = check_obb_intersection(obb_a_base, obb_b_base)
                if is_contact then
                  physical_touch_count = physical_touch_count + 1
                  if other.unit_number < carte_blanche_unit then
                    carte_blanche_unit = other.unit_number
                  end
                end
              end
            end
          end
        end
      end

      
      local is_cluster_jam = (physical_touch_count >= 3)
      local has_carte_blanche = is_cluster_jam and (vehicle.unit_number == carte_blanche_unit)
      local was_in_touch = (state.touch_push_ticks and state.touch_push_ticks > 0)
      local any_touch_found = false

      
      for _, other in pairs(nearby) do
        if other.valid and other.unit_number ~= vehicle.unit_number then
          if not is_flying_or_spider(other) then
            local other_state = mod.vehicles[other.unit_number]
            local driver_b = other.get_driver()
            local is_b_player_manual = is_real_player_driver(driver_b) and (not (other_state and other_state.path and #other_state.path > 0))

            if not is_b_player_manual then
              local pos_b = other.position
              local m_b = common_vehicle.master_get_vehicle_metrics(other, other_state)
              local v_w_b = m_b and m_b.width or 3.0
              local v_h_b = m_b and m_b.height or 3.0
              local v_size_b = m_b and m_b.size or 3.0

              local cdx = pos_b.x - pos_a.x
              local cdy = pos_b.y - pos_a.y
              local cdist = math.sqrt(cdx * cdx + cdy * cdy)
              local max_center_margin = (v_size_a + v_size_b) / 2.0 + 2.0

              local is_severe_b = (other_state and other_state.stuck_level and other_state.stuck_level >= 380) or false
              local is_other_rescue_routing = (other_state and other_state.is_rescue_routing) or false
              local is_rescue_mode = is_cluster_jam or is_severe_a or is_severe_b or state.is_rescue_routing or is_other_rescue_routing or has_carte_blanche

              if cdist <= max_center_margin then
                local trigger_margin = is_rescue_mode and 0.8 or 0.1
                local obb_a_trigger = get_obb(pos_a, v_w_a, v_h_a, vehicle.orientation, trigger_margin)
                local obb_b_trigger = get_obb(pos_b, v_w_b, v_h_b, other.orientation, trigger_margin)
                local is_trigger_touch, _, _ = check_obb_intersection(obb_a_trigger, obb_b_trigger)

                local push_margin = is_rescue_mode and 0.8 or 0.2
                local obb_a_push = get_obb(pos_a, v_w_a, v_h_a, vehicle.orientation, push_margin)
                local obb_b_push = get_obb(pos_b, v_w_b, v_h_b, other.orientation, push_margin)
                local is_intersecting, overlap_depth, push_axis = check_obb_intersection(obb_a_push, obb_b_push)

                local touch_found = false
                local max_overlap = 0

                local is_both_in_hot_push = (state.touch_push_ticks and state.touch_push_ticks > 0)
                                        and (other_state and other_state.touch_push_ticks and other_state.touch_push_ticks > 0)
                local is_other_parked = other_state and other_state.arrived and (not other_state.path or #other_state.path == 0)

                if is_trigger_touch then
                  touch_found = true
                  any_touch_found = true
                  max_overlap = math.max(0.1, overlap_depth)
                  state.touch_push_ticks = 20
                  if other_state and not is_other_parked then
                    other_state.touch_push_ticks = 20
                  end
                elseif is_both_in_hot_push and is_intersecting then
                  touch_found = true
                  any_touch_found = true
                  max_overlap = overlap_depth
                end

                if touch_found and max_overlap >= 0.01 then
                  local nx, ny
                  if push_axis and (push_axis.x ~= 0 or push_axis.y ~= 0) then
                    nx = push_axis.x
                    ny = push_axis.y
                    if (nx * cdx + ny * cdy) < 0 then
                      nx = -nx
                      ny = -ny
                    end
                  elseif cdist >= 0.001 then
                    nx = cdx / cdist
                    ny = cdy / cdist
                  else
                    local rand_angle = math.random() * 2 * math.pi
                    nx = math.cos(rand_angle)
                    ny = math.sin(rand_angle)
                  end

                  local push_step = is_rescue_mode and math.min(0.10, math.max(0.03, max_overlap * 0.40)) or math.min(0.05, math.max(0.02, max_overlap * 0.30))

                  if not state.is_spider and vehicle.speed and math.abs(vehicle.speed) > 0.005 then
                    vehicle.speed = vehicle.speed * 0.5
                  end
                  if other and other.valid and not (other_state and other_state.is_spider) and other.speed and math.abs(other.speed) > 0.005 then
                    other.speed = other.speed * 0.5
                  end

                  local base_angle = math.atan2(ny, nx)
                  local angle_offsets = {0, math.pi / 6, -math.pi / 6, math.pi / 3, -math.pi / 3, math.pi / 2, -math.pi / 2}
                  local moved = false

                  
                  for _, ang_off in ipairs(angle_offsets) do
                    local test_ang = base_angle + ang_off
                    local test_nx = math.cos(test_ang) * push_step
                    local test_ny = math.sin(test_ang) * push_step
                    local cand_pos_b = {
                      x = pos_b.x + test_nx,
                      y = pos_b.y + test_ny
                    }
                    local partner_a = vehicle and vehicle.unit_number
                    if not is_other_parked and Validator and Validator.is_valid_aura_shift(other.surface, cand_pos_b, other, partner_a, mtype) then
                      other.teleport(cand_pos_b)
                      moved = true
                      state.touch_push_ticks = 20
                      if other_state then
                        other_state.touch_push_ticks = 20
                      end
                      break
                    end
                  end

                  
                  if not moved then
                    for _, ang_off in ipairs(angle_offsets) do
                      local test_ang = base_angle + ang_off
                      local test_nx = math.cos(test_ang) * push_step
                      local test_ny = math.sin(test_ang) * push_step
                      local cand_pos_a = {
                        x = pos_a.x - test_nx,
                        y = pos_a.y - test_ny
                      }
                      local partner_b = other and other.unit_number
                      if Validator and Validator.is_valid_aura_shift(vehicle.surface, cand_pos_a, vehicle, partner_b, mtype) then
                        vehicle.teleport(cand_pos_a)
                        moved = true
                        state.touch_push_ticks = 20
                        if other_state and not is_other_parked then
                          other_state.touch_push_ticks = 20
                        end
                        break
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end

      
      if was_in_touch and not any_touch_found then
        state.touch_push_ticks = nil
        if AD_driving and AD_driving.reset_stuck then
          AD_driving.reset_stuck(state, vehicle)
        end
      end
    end

    
    
    
    local rescue_pt = nil
    if stuck_level >= 300 then
      if AuraRescue and AuraRescue.can_start_rescue and AuraRescue.can_start_rescue(vehicle, state) then
      
      if (state.unstick_attempts or 0) >= 6 then
        state.is_rescue_active = nil
        state.stuck_points = 0
        state.stuck_ticks = 0
        state.unstick_attempts = 0
        state.riding_state = nil
        state.aura_override_ticks = nil
        state.repath_after_tick = nil
        state.rescue_candidates = nil
        state.rescue_origin = nil
        state.last_unstick_attempt_tick = nil
        state.last_reverse_attempt_tick = nil
        if AD_sensors and AD_sensors.thought and AD_sensors.thought.clear_state then
          AD_sensors.thought.clear_state(state, "stuck")
        end
        if common_vehicle.brake then
          common_vehicle.brake(state)
        end
        return
      end

      
      if not state.is_rescue_active then
        state.is_rescue_active = true
        if AD_sensors and AD_sensors.thought and AD_sensors.thought.request_state then
          AD_sensors.thought.request_state(state, "stuck", 60)
        end
      end

      
      local method, pull_vec, pull_dist
      if state.is_rescue_routing and state.goal then
        rescue_pt = state.goal
        local dx = rescue_pt.x - pos_a.x
        local dy = rescue_pt.y - pos_a.y
        local d = math.sqrt(dx * dx + dy * dy)
        pull_dist = d
        pull_vec = (d > 0.001) and { x = dx / d, y = dy / d } or { x = 0, y = 0 }
      else
        rescue_pt, method, pull_vec, pull_dist = AuraRescue.find_clear_rescue_point(vehicle, state)
      end

      
      if rescue_pt and pull_vec and (pull_vec.x ~= 0 or pull_vec.y ~= 0) then
        local push_step = 0.10
        local cand_pos = {
          x = pos_a.x + pull_vec.x * push_step,
          y = pos_a.y + pull_vec.y * push_step
        }
        local cur_d = pull_dist or math.sqrt((rescue_pt.x - pos_a.x)^2 + (rescue_pt.y - pos_a.y)^2)
        local cand_d = math.sqrt((rescue_pt.x - cand_pos.x)^2 + (rescue_pt.y - cand_pos.y)^2)
        local into_vehicle = AD_driving and AD_driving.separation and AD_driving.separation.shift_into_vehicle
        if cand_d < cur_d and not (into_vehicle and into_vehicle(vehicle, cand_pos)) then
          vehicle.teleport(cand_pos)
          pos_a = cand_pos
        end

        local forward_x = math.sin((vehicle.orientation or 0) * 2 * math.pi)
        local forward_y = -math.cos((vehicle.orientation or 0) * 2 * math.pi)
        local dot = forward_x * pull_vec.x + forward_y * pull_vec.y
        local accel = (dot < -0.2) and defines.riding.acceleration.reversing or defines.riding.acceleration.accelerating
        local steer = defines.riding.direction.straight
        if not (state.aura_override_ticks and state.aura_override_ticks > 0) then
          state.aura_override_ticks = (accel == defines.riding.acceleration.reversing) and 6 or 2
          state.riding_state = { acceleration = accel, direction = steer }
        end
      end

      
      if not rescue_pt and stuck_level < 380 then
        if not state.last_reverse_attempt_tick or (game.tick - state.last_reverse_attempt_tick >= 45) then
          if not (state.aura_override_ticks and state.aura_override_ticks > 0) then
            if AuraRescue.is_rear_sector_clear and AuraRescue.is_rear_sector_clear(vehicle, state) then
              state.aura_override_ticks = 30
              state.riding_state = {
                acceleration = defines.riding.acceleration.reversing,
                direction = defines.riding.direction.straight
              }
              state.last_reverse_attempt_tick = game.tick
              state.unstick_attempts = (state.unstick_attempts or 0) + 1
            end
          end
        end
      end
      end
    end

    
    
    
    if stuck_level >= 380 and not state.is_taking_off and not state.locked_airplane_route then
      if not (state.is_rescue_routing and state.path) and AuraRescue and AuraRescue.can_start_rescue and AuraRescue.can_start_rescue(vehicle, state) then
        state.unstick_attempts = (state.unstick_attempts or 0) + 1
        local routed_to_rescue = false
        if rescue_pt and AD_path then
          local main_goal = state.saved_main_goal or state.goal
          state.saved_main_goal = main_goal
          state.is_rescue_routing = true
          state.rescue_routing_start_tick = game.tick
          state.goal = rescue_pt
          state.last_target_goal = rescue_pt
          state.stuck_ticks = 60
          state.rescue_target = nil
          state.rescue_ticks = nil
          state.stuck_monitoring_until = game.tick + 180

          AD_path.render_target(state)
          if AD_path.start_driving_path then
            state.riding_state = nil
            state.aura_override_ticks = nil
            AD_path.start_driving_path(state, vehicle, { { position = rescue_pt } })
            routed_to_rescue = true
          end
        end

        if state.is_patrol and AD_path and AD_path.invalidate_loop_cache then
          AD_path.invalidate_loop_cache(state)
        end
        if not routed_to_rescue then
          state.repath_after_tick = game.tick + 35
        else
          state.repath_after_tick = nil
        end
      end
    end

    
    
    
    if (stuck_level == nil or stuck_level == 0) and not (state.hot_aura_ticks and state.hot_aura_ticks > 0) then
      state.unstick_attempts = 0
      state.last_unstick_attempt_tick = nil
      state.last_reverse_attempt_tick = nil
      if AD_sensors and AD_sensors.thought and AD_sensors.thought.clear_state then
        AD_sensors.thought.clear_state(state, "stuck")
      end
    end

  end

  
  common_vehicle.apply_aura = common_vehicle.apply_vehicle_separation_aura
  common_vehicle.apply_unified_vehicle_aura = common_vehicle.apply_vehicle_separation_aura

end
