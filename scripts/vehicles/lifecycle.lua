


return function(common_vehicle)

  
  common_vehicle.get_base_friction = function(vehicle, state)
    if not (vehicle and vehicle.valid and vehicle.type == "car") then return 1.0 end
    mod.base_friction = mod.base_friction or {}
    local proto_name = vehicle.name
    if proto_name and mod.base_friction[proto_name] then
      return mod.base_friction[proto_name]
    end
    if vehicle.type == "car" then
      local f_mod = vehicle.friction_modifier
      if f_mod and f_mod > 0 and f_mod < 40.0 then
        if proto_name then
          mod.base_friction[proto_name] = f_mod
        end
        return f_mod
      end
    end
    return 1.0
  end

  common_vehicle.restore_base_friction = function(vehicle, state)
    if not (vehicle and vehicle.valid and vehicle.type == "car") then return end
    local base_f = common_vehicle.get_base_friction(vehicle, state)
    if vehicle.friction_modifier ~= base_f then
      vehicle.friction_modifier = base_f
    end
  end

  
  common_vehicle.clear_autopilot_destinations = function(state)
    local vehicle = state and (state.entity or state)
    if vehicle and vehicle.valid and vehicle.type == "spider-vehicle" then
      vehicle.autopilot_destination = nil
      pcall(function() vehicle.autopilot_destinations = {} end)
    end
  end

  
  common_vehicle.clear_vehicle_orders = function(state, options)
    if not state then return end
    options = options or AD.EMPTY_TAB

    state.order_generation = (state.order_generation or 0) + 1

    local vehicle = state.entity

    
    if AD_path and AD_path.cancel_active_path_requests then
      AD_path.cancel_active_path_requests(state)
    end

    state.is_awaiting_engine_path = nil
    state.is_awaiting_queue = nil
    state.path_request = nil
    state.path_request_tick = nil
    if state.status == "waiting_path" then
      state.status = nil
    end

    
    if AD_path and AD_path.remove_path_rendering then
      AD_path.remove_path_rendering(state)
    end
    if AD_path and AD_path.remove_target_rendering then
      AD_path.remove_target_rendering(state)
    end
    if state.convoy_id and mod.active_convoys and mod.active_convoys[state.convoy_id] then
      local cdata = mod.active_convoys[state.convoy_id]
      if AD_path and AD_path.release_convoy_vehicle_points then
        AD_path.release_convoy_vehicle_points(cdata, state.id, { release_patrol = true })
      end
    end

    
    state.path = nil
    state.goal = nil
    state.target_speed = nil
    state.active_destination = nil
    state.arrived = nil
    state.departed = nil
    state.exit_routed = nil
    state.pending_stop = nil
    state.is_driving = false
    if not options.keep_follow then
      local had_follow = (state.follow_vehicle_id ~= nil or state.follow ~= nil)
      if state.follow_vehicle_id and mod.vehicles then
        local l_state = mod.vehicles[state.follow_vehicle_id]
        if l_state and l_state.escort_followers then
          l_state.escort_followers[state.id] = nil
        end
      end
      state.follow_vehicle_id = nil
      state.follow_type = nil
      state.follow = nil
      state.follow_order = nil
      state.trail_node_id = nil
      if state.drive_mode == "follow_player" or state.drive_mode == "follow_vehicle" then
        state.drive_mode = nil
      end
      if had_follow and common_vehicle and common_vehicle.update_all_escort_lines then
        common_vehicle.update_all_escort_lines()
      end
    end
    state.cleanup_after_tick = nil
    state.initial_departure_delay = nil
    state.repath_after_tick = nil
    state.failed_path_delay_applied = nil
    state.is_awaiting_engine_path = nil
    state.is_awaiting_queue = nil
    if state.status == "waiting_path" then
      state.status = nil
    end
    state.is_awaiting_extension_path = nil
    state.pending_extensions = nil
    state.order_queue = nil
    state.is_queue_order = nil
    state.last_queue_click_tick = nil
    state.saved_main_goal = nil
    state.is_rescue_routing = nil
    state.rescue_routing_start_tick = nil
    state.is_rescue_active = nil
    state.is_waiting_rescue = nil
    if common_vehicle and common_vehicle.finish_rescue then
      common_vehicle.finish_rescue(state.entity, state)
    end
    state.radial_pairs = nil
    state.radial_dep_point = nil
    state.radial_arr_point = nil
    state.departure_nudge_ticks = nil
    state.departure_nudge_vec = nil
    state.departure_nudge_step = nil
    state.sep = nil
    state.water_near_goal_since = nil
    state.circuit_goal = nil
    if state.circuit and state.circuit.last_circuit_goal then
      state.circuit.last_circuit_goal = nil
    end
    state.path_when_chunk = nil
    if AD_path and AD_path.remove_vehicle_from_chunk_requests then
      AD_path.remove_vehicle_from_chunk_requests(state)
    end

    
    state.launch_group_id = nil
    state.launch_group_index = nil
    state.launch_group_advanced = nil

    
    if AD_path and AD_path.cleanup_wait_waypoints then
      AD_path.cleanup_wait_waypoints(state, state.id)
    end
    state.waypoint_wait_until_tick = nil
    state.waypoint_waiting_pos = nil
    state.is_patrol = nil
    state.patrol_spots = nil
    state.patrol_full_path = nil
    state.cached_loop_path = nil
    state.patrol_cached_loop = nil
    state.in_patrol_approach = nil
    state.initial_start_spot = nil
    state.loop_waypoints = nil
    state.waypoints_by_id = nil
    state.target_waypoint = nil
    state.target_waypoint_id = nil
    state.next_wpt_uid = nil
    state.loop_index = nil
    state.loop_cache = nil
    state.loop_round = nil
    state.patrol_tail_idx = nil
    state.last_patrol_buffer_tick = nil
    state.patrol_finalized = nil
    state.patrol_remote_released = nil
    state.reached_penultimate_waypoint = nil
    state.patrol_player_index = nil
    state.rendered_loop_legs = nil
    state.rendered_finalized_legs = nil

    
    if state.convoy_id then
      local c_id = state.convoy_id
      state.convoy_id = nil
      state.convoy_status = nil
      state.convoy_leader = nil
      state.convoy_front = nil
      state.convoy_rear = nil
      state.convoy_slot = nil

      if mod.active_convoys and mod.active_convoys[c_id] then
        local cdata = mod.active_convoys[c_id]
        if options.force_clear_all_convoy or options.clear_whole_convoy then
          cdata.vehicles = {}
          if AD_path and AD_path.master_destroy_network then
            AD_path.master_destroy_network("c_" .. tostring(c_id), nil, { force_destroy = true })
          end
          if AD_path and AD_path.cleanup_wait_waypoints then
            AD_path.cleanup_wait_waypoints(cdata)
          end
          if AD_path and AD_path.clear_convoy_trunk then
            AD_path.clear_convoy_trunk(cdata)
          end
          mod.active_convoys[c_id] = nil
        elseif AD_driving and AD_driving.convoy and AD_driving.convoy.handle_convoy_vehicle_loss then
          AD_driving.convoy.handle_convoy_vehicle_loss(state.id, c_id)
        else
          if not cdata.vehicles or #cdata.vehicles <= 1 then
            cdata.vehicles = {}
            if AD_path and AD_path.master_destroy_network then
              AD_path.master_destroy_network("c_" .. tostring(c_id), nil, { force_destroy = true })
            end
            if AD_path and AD_path.cleanup_wait_waypoints then
              AD_path.cleanup_wait_waypoints(cdata)
            end
            if AD_path and AD_path.clear_convoy_trunk then
              AD_path.clear_convoy_trunk(cdata)
            end
            mod.active_convoys[c_id] = nil
          end
        end
      end
    end
    if state.drive_mode == "convoy" and not options.keep_convoy_mode then
      state.drive_mode = "goto_point"
    end

    
    if vehicle and vehicle.valid then
      if vehicle.type == "spider-vehicle" or state.is_spider then
        if options.brake then
          if common_vehicle.clear_autopilot_destinations then
            common_vehicle.clear_autopilot_destinations(state)
          else
            vehicle.autopilot_destination = nil
            pcall(function() vehicle.autopilot_destinations = {} end)
          end
        end
      elseif options.brake then
        if common_vehicle.brake then
          common_vehicle.brake(state, {allow_other_direction = true})
        end
      end
    end

    
    if not (options and (options.keep_passenger or options.keep_dummy)) and not (state and state.follow) then
      common_vehicle.release_transport_dummy(vehicle, state, options)
    end
    end

  
  common_vehicle.reset_vehicle = function(state, flags)

    local keep_gui            = flags and flags.keep_gui
    local not_loading_vehicle = not (flags and flags.loading_vehicle)
    local vehicle = state.entity

    if not (vehicle and vehicle.valid) then
      common_vehicle.remove_vehicle(state)
      return
    end

    if AD_path and AD_path.cleanup_wait_waypoints then
      AD_path.cleanup_wait_waypoints(state, state.id)
    end
    AD_path.remove_path_rendering(state)

    mod.vehicles[state.id] = {
      id = state.id,
      entity = state.entity,
      force = state.entity.force,
      grid_id = state.grid_id,
      is_spider = state.is_spider,
      tick_distributor = state.tick_distributor or ((state.id or (vehicle and vehicle.unit_number) or 0) % ((AD_sensors and AD_sensors.sensor_list and #AD_sensors.sensor_list > 0 and #AD_sensors.sensor_list) or 1)),
      thought_circle = state.thought_circle,
      thought_corners = state.thought_corners,
      custom_corner_colors = state.custom_corner_colors,
      custom_corner_config = state.custom_corner_config,
      last_thought_status = state.last_thought_status,
      custom_name = state.custom_name,
      owner = state.owner,
      occupants = common_vehicle.get_occupants(vehicle),
      crashed_until_tick = state.crashed_until_tick,
      notify = not_loading_vehicle and state.notify or nil,
      arrived = state.arrived,
      departed = state.departed,
      follow = state.follow,
      follow_vehicle_id = state.follow_vehicle_id,
      follow_type = state.follow_type,
      drive_mode = state.drive_mode,
      escort_followers = state.escort_followers,
      has_player_driver = state.has_player_driver,
      follow_order = state.follow_order,
      trail_node_id = state.trail_node_id,
      group = not_loading_vehicle and state.group or nil,
      group_surface = not_loading_vehicle and state.group_surface or nil,
      leader = not_loading_vehicle and AD_vehiclegroup.is_leader(state) or nil,
      circuit = SHORTWAVE and state.circuit or nil,
      selected = not_loading_vehicle and state.selected or nil,
      path_when_chunk = state.path_when_chunk,
      last_target_goal = state.last_target_goal,
      is_taking_off = state.is_taking_off,
      takeoff_until_tick = state.takeoff_until_tick,
      takeoff_min_tick = state.takeoff_min_tick,
      takeoff_started_tick = state.takeoff_started_tick,
      land_not_before_tick = state.land_not_before_tick,
    }
    state = mod.vehicles[state.id]

    if GCKI and mod.GCKI_prototypes and mod.GCKI_prototypes[vehicle.name] then
      for k, v in pairs(common_vehicle.get_GCKI_locker_owner(vehicle)) do
        state[k] = v
      end
    end

    common_vehicle.stop(state, flags)

    local keep_dummy = (flags and (flags.keep_dummy or flags.keep_passenger)) or (state and (state.follow ~= nil or state.follow_vehicle_id ~= nil))
    if not keep_dummy then
      common_vehicle.release_transport_dummy(vehicle, state, flags)
      if state.occupants and not next(state.occupants) then
        state.occupants = nil
      end
    end

    if vehicle.type ~= "car" then
      AD_sensors.follow.check_spider_following(state)
    end

    if not keep_gui then
      AD_gui.gui_vehicle_publish(state)
    end

    return state
  end

  
  common_vehicle.update_vehicle_gui = function(vehicle, player)

    local state = common_vehicle.is_autodrive_vehicle(vehicle) and mod.vehicles[vehicle.unit_number]
    if not state then
      return
    end

    player = AD.ascertain_player(player)
    if not (player and player.valid) then
      return
    end

    if player.opened == vehicle then
      mod.player_opened_guis = mod.player_opened_guis or {}
      mod.player_opened_guis[player.index] = vehicle
      player.opened = nil
    end

  end

  
  common_vehicle.remove_vehicle = function(state, flags)

    local keep_color            = flags and flags.keep_color
    local keep_gui              = flags and flags.keep_gui
    local keep_camera           = flags and flags.keep_camera
    local keep_map              = flags and flags.keep_map
    local keep_custom_name      = flags and flags.keep_custom_name
    local ignore_GCKI           = flags and flags.ignore_GCKI
    local dying                 = flags and flags.dying
    local dont_tell_CustomColor = flags and flags.dont_tell_CustomColor

    AD_vehiclegroup.remove_from_group(state)

    if AD_path and AD_path.cleanup_wait_waypoints then
      AD_path.cleanup_wait_waypoints(state, state.id)
    end

    if common_vehicle and common_vehicle.finish_rescue then
      common_vehicle.finish_rescue(state.entity, state)
    end

    if not (flags and flags.idle_cleanup) and state.convoy_id and AD_driving and AD_driving.convoy and AD_driving.convoy.handle_convoy_vehicle_loss then
      AD_driving.convoy.handle_convoy_vehicle_loss(state.id, state.convoy_id)
    end
    if state.convoy_id and mod.active_convoys and mod.active_convoys[state.convoy_id] then
      local cdata = mod.active_convoys[state.convoy_id]
      if AD_path and AD_path.release_convoy_vehicle_points then
        AD_path.release_convoy_vehicle_points(cdata, state.id, { release_patrol = true })
      end
    end

    if state.escort_followers and mod.vehicles then
      for f_id in pairs(state.escort_followers) do
        local f_state = mod.vehicles[f_id]
        if f_state and f_state.follow_vehicle_id == state.id then
          f_state.follow_vehicle_id = nil
          f_state.follow_type = nil
          if f_state.drive_mode == "follow_vehicle" then
            f_state.drive_mode = nil
          end
          if common_vehicle and common_vehicle.brake then
            common_vehicle.brake(f_state)
          end
        end
      end
      state.escort_followers = nil
    end

    if state.follow_vehicle_id and mod.vehicles then
      local l_state = mod.vehicles[state.follow_vehicle_id]
      if l_state and l_state.escort_followers then
        l_state.escort_followers[state.id] = nil
      end
      state.follow_vehicle_id = nil
      state.follow_type = nil
    end

    if state.circuit then
      state.circuit.channel = nil
      if state.circuit.link and state.circuit.link.valid then
        state.circuit.link.destroy()
      end
    end
    if SHORTWAVE then
      AD_sensors.circuit.shortwave_state(state)
    end

    AD_path.remove_path_rendering(state)
    if AD_path and AD_path.remove_target_rendering then
      AD_path.remove_target_rendering(state)
    end

    local vehicle = state.entity
    common_vehicle.set_owner(state.id, nil, {ignore_GCKI = ignore_GCKI or dying})

    if vehicle and vehicle.valid then
      if vehicle.type == "car" then
        common_vehicle.restore_base_friction(vehicle, state)
      elseif vehicle.type == "spider-vehicle" or state.is_spider then
        if common_vehicle.clear_autopilot_destinations then
          common_vehicle.clear_autopilot_destinations(state)
        else
          vehicle.autopilot_destination = nil
          pcall(function() vehicle.autopilot_destinations = {} end)
        end
      end
      if not dying and common_vehicle.check_helicopter_landing then
        common_vehicle.check_helicopter_landing(vehicle, state, nil, flags)
      end

      if not keep_color then
        common_vehicle.reset_color(vehicle, {ignore_GCKI = ignore_GCKI})
      end

      if not (dying or dont_tell_CustomColor or vehicle.type ~= "car") then
        AD.remote_call("CustomColor", "unblock_vehicle", vehicle, script.mod_name)
      end

      common_vehicle.release_transport_dummy(vehicle, state, { dying = dying })

      local char = state.occupants and state.occupants.driver
      if char and char.valid and char.name == AD.dummy_passenger_name and not char.player then
        char.destroy()
      end
    end

    if state.path_request then
      mod.path_requests[state.path_request] = nil
    end

    if AD_path and AD_path.cancel_queued_engine_request and state.id then
      AD_path.cancel_queued_engine_request(state.id)
    end

    if state.path_when_chunk then
      AD_path.remove_vehicle_from_chunk_requests(state)
    end

    if state.selected then
      common_vehicle.remove_vehicle_selected_rendering(state.entity)
    end

    if AD_sensors and AD_sensors.thought and AD_sensors.thought.destroy_thought then
      AD_sensors.thought.destroy_thought(state)
    else
      if state.thought_circle and state.thought_circle.valid then
        state.thought_circle.destroy()
        state.thought_circle = nil
      end
      if state.thought_corners then
        for _, pair in pairs(state.thought_corners) do
          if pair.h and pair.h.valid then pair.h.destroy() end
          if pair.v and pair.v.valid then pair.v.destroy() end
        end
        state.thought_corners = nil
      end
      state.last_thought_status = nil
    end

    local is_named = mod.named_vehicles.by_id and mod.named_vehicles.by_id[state.id]
    if is_named and not keep_custom_name then
      local passon_flags = {
        ignore_GCKI = dying and common_vehicle.is_GCKI_vehicle(vehicle),
        keep_gui = true,
        dying = dying,
      }
      common_vehicle.remove_vehicle_name(state.id, passon_flags, script.mod_name)
    end

    if not keep_gui then
      AD_gui.gui_vehicle_unpublish(state, {
        keep_camera = keep_camera,
        keep_map = keep_map,
        keep_color = keep_color,
        ignore_GCKI = ignore_GCKI,
        dying = dying
      })
    end

    
    local force_name = (state.force and state.force.valid and state.force.name)
                    or (vehicle and vehicle.valid and vehicle.force and vehicle.force.valid and vehicle.force.name)
    if force_name and mod.force_data then
      local f_data = mod.force_data[force_name]
      if f_data and f_data.vehicles then
        f_data.vehicles[state.id] = nil

        if not next(f_data.vehicles) then
          f_data.vehicles = nil
        end
      end
    end

    
    if mod.vehicles and state.id then
      mod.vehicles[state.id] = nil
    end

    if not (AD_events.helper.is_on_tick_needed and AD_events.helper.is_on_tick_needed()) then
      local keep_events = false
      for _, p_data in pairs(mod.player_data) do
        if p_data.show_on_camera then
          keep_events = true
          break
        end
      end

      if not keep_events then
        AD_events.helper.disable_optional_events(AD_event_lists.optional_events)
      end
    end

    if not dying and not next(mod.vehicles) then
      AD_custom_input.helper.check_optional_events()
    end

  end

  
  common_vehicle.is_combat_dummy_needed_remotely = function(vehicle)
    if not (vehicle and vehicle.valid) then return false end
    local iface = (remote.interfaces["vehicle-_-auto-shooting"] and "vehicle-_-auto-shooting")
               or (remote.interfaces["better_vehicle_auto_shooting"] and "better_vehicle_auto_shooting")
    if iface and remote.interfaces[iface]["is_dummy_needed"] then
      local ok, needed = pcall(remote.call, iface, "is_dummy_needed", vehicle)
      if ok and needed then
        return true
      end
    end
    return false
  end

  
  common_vehicle.release_transport_dummy = function(vehicle, state, options)
    local dying = options and options.dying
    local preserve_for_combat = (not dying) and common_vehicle.is_combat_dummy_needed_remotely(vehicle)

    if vehicle and vehicle.valid then
      local passenger = vehicle.get_passenger()
      if passenger and passenger.valid and AD.is_dummy(passenger) then
        if not preserve_for_combat then
          passenger.destroy()
        end
      end
    end

    if state and state.occupants and state.occupants.dummy then
      local d = state.occupants.dummy
      if d.valid and AD.is_dummy(d) and not preserve_for_combat then
        d.destroy()
      end
      state.occupants.dummy = nil
    end
  end

  
  common_vehicle.has_transport_dummy_goal = function(vehicle, state)
    if not (vehicle and vehicle.valid) then return false end
    if vehicle.type ~= "car" then return false end

    state = state or (mod.vehicles and mod.vehicles[vehicle.unit_number])
    if not state then return false end

    local mtype = (common_vehicle.master_get_vehicle_movement_type and common_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground"
    if mtype == "spider" or mtype == "flying" or state.is_spider then return false end
    if common_vehicle.is_flying_vehicle and common_vehicle.is_flying_vehicle(vehicle) then return false end

    local passenger = vehicle.get_passenger()
    local driver = vehicle.get_driver()

    local is_player_driver = driver and driver.valid and ((driver.object_name == "LuaPlayer") or (driver.object_name == "LuaEntity" and not AD.is_dummy(driver) and (driver.player or driver.associated_player)))
    local is_player_passenger = passenger and passenger.valid and ((passenger.object_name == "LuaPlayer") or (passenger.object_name == "LuaEntity" and not AD.is_dummy(passenger) and (passenger.player or passenger.associated_player)))
    local is_aai_driver = driver and driver.valid and driver.name and driver.name:find("%-_%-")

    if is_aai_driver or is_player_passenger or is_player_driver then
      return false
    end

    local is_hot_aura = (
      (state.hot_aura_ticks and state.hot_aura_ticks > 0) or
      (state.touch_push_ticks and state.touch_push_ticks > 0) or
      (state.aura_override_ticks and state.aura_override_ticks > 0) or
      (state.stuck_level and state.stuck_level >= 380) or
      state.is_rescue_routing or
      (state.stuck_points and state.stuck_points >= 3)
    )

    return (
      state.pending_stop ~= nil or
      is_hot_aura or
      (state.path and #state.path > 0) or
      state.is_driving or
      (state.goal ~= nil and not state.arrived) or
      state.path_request ~= nil or
      state.is_awaiting_engine_path or
      state.repath_after_tick ~= nil or
      state.initial_departure_delay ~= nil or
      (state.order_queue and #state.order_queue > 0) or
      state.is_patrol or
      (state.loop_waypoints and #state.loop_waypoints >= 2) or
      (state.patrol_spots and #state.patrol_spots >= 2) or
      (state.drive_mode == "convoy" and state.convoy_status ~= "waiting_master_path" and state.convoy_status ~= "arrived" and not state.arrived) or
      (state.follow ~= nil or state.follow_vehicle_id ~= nil)
    ) and true or false
  end

  
  common_vehicle.update_vehicle_dummy = function(vehicle, state)
    if not (vehicle and vehicle.valid) then return end
    if vehicle.type ~= "car" and vehicle.type ~= "spider-vehicle" then return end

    state = state or (mod.vehicles and mod.vehicles[vehicle.unit_number])

    local mtype = (common_vehicle.master_get_vehicle_movement_type and common_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground"
    local is_spider = (mtype == "spider" or vehicle.type == "spider-vehicle" or (state and state.is_spider))
    local is_flying = (mtype == "flying" or (common_vehicle.is_flying_vehicle and common_vehicle.is_flying_vehicle(vehicle)))

    if is_spider or is_flying then
      common_vehicle.release_transport_dummy(vehicle, state)
      return
    end

    local passenger = vehicle.get_passenger()
    local driver = vehicle.get_driver()

    local is_player_driver = driver and driver.valid and ((driver.object_name == "LuaPlayer") or (driver.object_name == "LuaEntity" and not AD.is_dummy(driver) and (driver.player or driver.associated_player)))
    local is_player_passenger = passenger and passenger.valid and ((passenger.object_name == "LuaPlayer") or (passenger.object_name == "LuaEntity" and not AD.is_dummy(passenger) and (passenger.player or passenger.associated_player)))

    
    local is_aai_driver = driver and driver.valid and driver.name and driver.name:find("%-_%-")
    if is_aai_driver then
      common_vehicle.release_transport_dummy(vehicle, state)
      return
    end

    if is_player_passenger then
      if state and state.occupants then
        state.occupants.dummy = nil
      end
      return
    end

    if is_player_driver then
      
      common_vehicle.release_transport_dummy(vehicle, state)
      return
    end

    local has_destination_goal = common_vehicle.has_transport_dummy_goal(vehicle, state)

    if has_destination_goal then
      if passenger and passenger.valid and AD.is_dummy(passenger) then
        if state then
          state.occupants = state.occupants or {}
          state.occupants.dummy = passenger
        end
      else
        if not (passenger and passenger.valid) and not (vehicle.get_passenger() and vehicle.get_passenger().valid) then
          local dummy = vehicle.surface.create_entity({
            name = AD.dummy_gate_name,
            position = vehicle.position,
            force = vehicle.force,
          })
          if dummy and dummy.valid then
            if AD.is_vehicle_recolor_enabled and AD.is_vehicle_recolor_enabled() then
              dummy.color = AD.colors.selected or {r = 0.05, g = 0.05, b = 0.05, a = 1.0}
            elseif vehicle.color then
              dummy.color = vehicle.color
            end
            vehicle.set_passenger(dummy)
            if vehicle.get_passenger() == dummy then
              if state then
                state.occupants = state.occupants or {}
                state.occupants.dummy = dummy
              end
            else
              dummy.destroy()
            end
          end
        end
      end
    else
      
      if not (state and (state.follow or state.follow_vehicle_id)) then
        common_vehicle.release_transport_dummy(vehicle, state)
      end
    end
  end

  
  
  
  common_vehicle.master_has_activity = function(state_or_vehicle)
    if not state_or_vehicle then return false end
    local state, vehicle
    if state_or_vehicle.object_name == "LuaEntity" then
      vehicle = state_or_vehicle
      local v_id = vehicle.valid and vehicle.unit_number
      state = v_id and mod.vehicles and mod.vehicles[v_id]
    else
      state = state_or_vehicle
      vehicle = state.entity
    end

    if state then
      if (state.pending_stop ~= nil)
        or (state.path and #state.path > 0)
        or (state.goal ~= nil and not state.arrived)
        or state.is_driving
        or state.follow ~= nil
        or state.follow_vehicle_id ~= nil
        or state.follow_player_index ~= nil
        or (state.escort_followers and next(state.escort_followers) ~= nil)
        or state.is_patrol
        or (state.loop_waypoints and #state.loop_waypoints >= 2)
        or (state.patrol_spots and #state.patrol_spots >= 2)
        or (state.order_queue and #state.order_queue > 0)
        or state.path_request ~= nil
        or state.is_awaiting_engine_path
        or state.is_awaiting_extension_path
        or state.is_awaiting_queue
        or (state.status == "waiting_path")
        or (state.hot_aura_ticks and state.hot_aura_ticks > 0)
        or (state.touch_push_ticks and state.touch_push_ticks > 0)
        or (state.aura_override_ticks and state.aura_override_ticks > 0)
        or (state.repath_after_tick and state.repath_after_tick > game.tick)
        or (state.initial_departure_delay and state.initial_departure_delay > game.tick)
        or (state.launch_group_id and mod.group_launches and mod.group_launches[state.launch_group_id])
        or state.is_taking_off
        or state.is_rescue_routing
        or (state.drive_mode == "convoy" and state.convoy_status ~= "waiting_master_path")
      then
        return true
      end
    end

    if vehicle and vehicle.valid then
      if vehicle.speed and math.abs(vehicle.speed) > 0.001 then
        return true
      end
      if vehicle.type == "spider-vehicle" then
        if (vehicle.autopilot_destinations and #vehicle.autopilot_destinations > 0) or vehicle.autopilot_destination ~= nil then
          return true
        end
      end
    end

    return false
  end
  common_vehicle.has_activity = common_vehicle.master_has_activity

end
