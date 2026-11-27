return function(common_events)
  local helper = common_events.helper

  
  
  
  common_events.on_player_joined_game = function(event)
    AD.entered_event(event)

    local p = event.player_index
    local p_data = mod.player_data[p]

    AD.writeDebugNewBlock("Did we already initialize data for player %s?", {p})
    if p_data and p_data.initialized then
      AD.writeDebug("Yes: removing flag!")
      p_data.initialized = nil
    else
      AD.writeDebug("No: initializing player data!")
      AD_player.init_player(p)
    end

    if AD_player and AD_player.clear_cursor_icons then
      AD_player.clear_cursor_icons(p)
    end
    if AD_player and AD_player.sweep_orphan_cursor_renderings then
      AD_player.sweep_orphan_cursor_renderings(p)
    end

    local player = AD.ascertain_player(p)
    if player and player.valid and AD_player and AD_player.has_remote_control and AD_player.has_remote_control(player) then
      if AD_player.ensure_player_proxy then
        AD_player.ensure_player_proxy(p)
      end
      if AD_player.update_cursor_icons then
        AD_player.update_cursor_icons(p)
      end
    else
      if AD_player and AD_player.destroy_player_proxy then
        AD_player.destroy_player_proxy(p)
      end
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_pre_player_left_game = function(event)
    AD.entered_event(event)
    local player = AD.ascertain_player(event.player_index)
    if AD_gui_vehicles and AD_gui_vehicles.formation_preview and AD_gui_vehicles.formation_preview.hide_preview_frame then
      AD_gui_vehicles.formation_preview.hide_preview_frame(player)
    end
    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_pre_player_removed = function(event)
    AD.entered_event(event)
    local player = AD.ascertain_player(event.player_index)
    if AD_gui_vehicles and AD_gui_vehicles.formation_preview and AD_gui_vehicles.formation_preview.hide_preview_frame then
      AD_gui_vehicles.formation_preview.hide_preview_frame(player)
    end
    AD_player.remove_player(event.player_index)
    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_player_driving_changed_state = function(event)
    AD.entered_event(event)

    local player = AD.ascertain_player(event.player_index)
    local vehicle = event.entity
    local is_supported_vehicle = vehicle and vehicle.valid and (vehicle.type == "car" or vehicle.type == "spider-vehicle")
    local state = is_supported_vehicle and mod.vehicles and mod.vehicles[vehicle.unit_number]

    if is_supported_vehicle then
      AD.writeDebugNewBlock("Getting occupants of %s!", {AD.argprint(vehicle)})
      local occupants = AD_vehicle.get_occupants(vehicle) or AD.EMPTY_TAB
      for role, object in pairs(state and state.occupants or AD.EMPTY_TAB) do
        AD.show("state.occupants."..role, object)
      end
      for role, object in pairs(occupants or AD.EMPTY_TAB) do
        AD.show("occupants."..role, object)
      end

      AD.writeDebugNewBlock("Update state.occupants?")
      if state then
        AD.writeDebug("Yes!")
        state.occupants = next(occupants) and occupants
      else
        AD.writeDebug("No: no state!")
      end

      local is_boarding = player and player.valid and (player.vehicle == vehicle or player.physical_vehicle == vehicle or (vehicle.get_driver() and (vehicle.get_driver() == player or vehicle.get_driver().player == player)) or (vehicle.get_passenger() and (vehicle.get_passenger() == player or vehicle.get_passenger().player == player)))
      if is_boarding then
        if vehicle and vehicle.valid and vehicle.type == "car" and AD_vehicle and AD_vehicle.restore_base_friction then
          AD_vehicle.restore_base_friction(vehicle, state)
        end
        local pass = vehicle.get_passenger()
        if pass and pass.valid and (pass.name == AD.dummy_gate_name or pass.name == AD.dummy_passenger_name) then
          pass.destroy()
          if state and state.occupants then
            state.occupants.dummy = nil
          end
        end

        
        if state and state.escort_followers and next(state.escort_followers) then
          state.has_player_driver = true
          local p_data = mod.player_data and mod.player_data[player.index]
          if p_data then
            p_data.escort_anchor_pos = { x = vehicle.position.x, y = vehicle.position.y }
            p_data.escort_group_moving = true
            p_data._last_turn_leader_orient = vehicle.orientation or 0
          end
          for f_id in pairs(state.escort_followers) do
            local f_state = mod.vehicles and mod.vehicles[f_id]
            if f_state and f_state.entity and f_state.entity.valid and f_state.follow_vehicle_id == state.id then
              f_state.escort_active_move = true
              if AD_sensors and AD_sensors.follow and AD_sensors.follow.check_follow then
                AD_sensors.follow.check_follow(f_state)
              end
            end
          end
        end

        
        if state and state.follow_vehicle_id then
          local l_state = mod.vehicles and mod.vehicles[state.follow_vehicle_id]
          if l_state and l_state.escort_followers then
            l_state.escort_followers[state.id] = nil
          end
          state.follow_vehicle_id = nil
          state.follow_type = nil
          if state.drive_mode == "follow_vehicle" then
            state.drive_mode = nil
          end
        end

        
        if state and state.follow == player.index then
          if AD_vehicle and AD_vehicle.clear_vehicle_orders then
            AD_vehicle.clear_vehicle_orders(state, { brake = false, clear_whole_convoy = false })
          else
            state.follow = nil
            state.follow_order = nil
            state.trail_node_id = nil
            state.drive_mode = nil
          end
          local p_data = mod.player_data and mod.player_data[player.index]
          if p_data and p_data.escort_order then
            p_data.escort_order[state.id] = nil
          end
        end
        if state and AD_gui and AD_gui.gui_vehicle_publish then
          AD_gui.gui_vehicle_publish(state)
        end
      elseif (not player or not player.valid or player.vehicle ~= vehicle) then
        
        if state and state.escort_followers and next(state.escort_followers) then
          state.has_player_driver = false
          local is_mod_controlled = (
            (state.path and #state.path > 0)
            or (state.goal ~= nil)
            or (state.path_request ~= nil)
            or (state.is_awaiting_engine_path == true)
            or (state.is_awaiting_extension_path == true)
            or (state.is_awaiting_queue == true)
            or (state.status == "waiting_path")
            or (state.is_patrol == true)
            or (state.follow ~= nil)
            or (state.follow_vehicle_id ~= nil)
            or (state.drive_mode == "convoy" or state.convoy_id ~= nil)
            or (state.is_moving == true)
            or (math.abs(vehicle.speed or 0) > 0.001)
            or (vehicle.type == "spider-vehicle" and (vehicle.autopilot_destination ~= nil or (vehicle.autopilot_destinations and #vehicle.autopilot_destinations > 0)))
          )
          if not is_mod_controlled then
            for f_id in pairs(state.escort_followers) do
              local f_state = mod.vehicles and mod.vehicles[f_id]
              if f_state and f_state.entity and f_state.entity.valid and f_state.follow_vehicle_id == state.id then
                f_state.escort_active_move = nil
                f_state.target_speed = nil
                f_state.is_shadow_following = nil
                if f_state.path then
                  f_state.path = nil
                  if AD_path and AD_path.remove_path_rendering then
                    AD_path.remove_path_rendering(f_state)
                  end
                end
                if AD_vehicle and AD_vehicle.brake then
                  AD_vehicle.brake(f_state)
                end
              end
            end
          end
        end

        if AD_vehicle and AD_vehicle.update_vehicle_dummy then
          AD_vehicle.update_vehicle_dummy(vehicle, state)
        end
        if state and AD_gui and AD_gui.gui_vehicle_publish then
          AD_gui.gui_vehicle_publish(state)
        end
      end

      AD.writeDebugNewBlock("Try to reset color of %s?", {AD.argprint(vehicle)})
      if GCKI then
        AD.writeDebug("No: will be handled by GCKI!")
      else
        AD_vehicle.reset_color(vehicle, occupants)
      end
    end

    if player and player.valid and player.vehicle and player.vehicle.valid then
      local pv = player.vehicle
      if pv.type == "car" or pv.type == "spider-vehicle" then
        if not (mod.enable_optional_events and mod.enable_optional_events.on_tick) then
          helper.enable_optional_events({"on_tick"})
        end
      end
    end

    if AD_player and AD_player.ensure_player_proxy and mod.players_with_remote and mod.players_with_remote[event.player_index] then
      AD_player.ensure_player_proxy(event.player_index)
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  
  
  
  
  
  common_events.on_selected_entity_changed = function(event)
    local player = game.get_player(event.player_index)
    if not (player and player.valid) then return end

    local cur_ent = player.selected

    mod.player_hovered_vehicle = mod.player_hovered_vehicle or {}
    local prev_v_id = mod.player_hovered_vehicle[event.player_index]
    local cur_v_id = (cur_ent and cur_ent.valid and (cur_ent.type == "car" or cur_ent.type == "spider-vehicle")) and cur_ent.unit_number or nil

    
    if prev_v_id and prev_v_id ~= cur_v_id then
      mod.player_hovered_vehicle[event.player_index] = nil
      local prev_v_state = mod.vehicles and mod.vehicles[prev_v_id]
      local prev_v = prev_v_state and prev_v_state.entity
      if prev_v and prev_v.valid then
        local unseated = mod.unseated_by_hover and mod.unseated_by_hover[prev_v_id]
        if unseated then
          mod.unseated_by_hover[prev_v_id] = nil
          local cur_pass = prev_v.get_passenger()
          local cur_driver = prev_v.get_driver()
          local has_real_player = (cur_driver and cur_driver.valid and not AD.is_dummy(cur_driver) and (cur_driver.object_name == "LuaPlayer" or cur_driver.player)) or
                                  (cur_pass and cur_pass.valid and not AD.is_dummy(cur_pass) and (cur_pass.object_name == "LuaPlayer" or cur_pass.player))
          if not has_real_player and not (cur_pass and cur_pass.valid) then
            if unseated.gate then
              
              if AD_vehicle and AD_vehicle.update_vehicle_dummy then
                AD_vehicle.update_vehicle_dummy(prev_v, prev_v_state)
              end
            end
          end
        end
      end
    end

    
    if not cur_v_id then return end
    mod.player_hovered_vehicle[event.player_index] = cur_v_id

    local ent = cur_ent
    local passenger = ent.get_passenger()
    if not (passenger and passenger.valid and AD.is_dummy(passenger)) then return end

    
    local cur_driver = ent.get_driver()
    local has_player_inside = (player and player.valid and player.vehicle == ent) or
                              (cur_driver and cur_driver.valid and not AD.is_dummy(cur_driver) and (cur_driver.object_name == "LuaPlayer" or cur_driver.player ~= nil))
    if has_player_inside then return end

    local v_state = mod.vehicles and mod.vehicles[cur_v_id]

    if (passenger.name == AD.dummy_gate_name or passenger.name == AD.dummy_passenger_name) and not (v_state and (v_state.follow or v_state.follow_vehicle_id)) then
      
      if math.abs(ent.speed or 0) <= 0.001 then
        passenger.destroy()
        if v_state and v_state.occupants then
          v_state.occupants.dummy = nil
        end
        mod.unseated_by_hover = mod.unseated_by_hover or {}
        mod.unseated_by_hover[cur_v_id] = { gate = true }
      end
    end
  end

  
  
  
  
  common_events.on_pre_player_mined_item = function(event)
    local ent = event.entity
    if ent and ent.valid and ent.name == AD.waypoint_marker_name then
      if AD_path and AD_path.on_marker_mined then
        AD_path.on_marker_mined(event)
      end
      return
    end
    if not (ent and ent.valid and (ent.type == "car" or ent.type == "spider-vehicle")) then return end

    if mod.unseated_by_hover then
      mod.unseated_by_hover[ent.unit_number] = nil
    end

    local passenger = ent.get_passenger()
    if passenger and passenger.valid and AD.is_dummy(passenger) then
      passenger.destroy()
      local state = mod.vehicles and mod.vehicles[ent.unit_number]
      if state and state.occupants then
        state.occupants.dummy = nil
      end
    end

    local driver = ent.get_driver()
    if driver and driver.valid and AD.is_dummy(driver) then
      driver.destroy()
      local state = mod.vehicles and mod.vehicles[ent.unit_number]
      if state and state.occupants then
        state.occupants.driver = nil
      end
    end
  end

  
  
  
  common_events.on_player_changed_force = function(event)
    AD.entered_event(event)

    if mod.expect_playerforce_change then
      local p = event.player_index
      AD.writeDebugNewBlock("Do we expect any player %s to change forces?", {p})
      if mod.expect_playerforce_change[p] then
        AD.writeDebug("Yes: removing mod.expect_playerforce_change[%s]!", {p})
        mod.expect_playerforce_change[p] = nil
        if not next(mod.expect_playerforce_change) then
          AD.writeDebugNewBlock("Removing mod.expect_playerforce_change!")
          mod.expect_playerforce_change = nil
        end
        AD.entered_event(event, "leave", "skipping event for player "..p.."!")
        return
      else
        AD.writeDebug("No: proceeding!")
      end
    end

    local player = game.get_player(event.player_index)
    local p_data = mod.player_data[event.player_index]
    AD.show("player", player)

    local old_force = event.force
    local old_force_data = mod.force_data[old_force.name]
    AD.show("old_force", old_force)
    AD.show("old_force_data", old_force_data)

    local new_force = player.force
    AD.show("new_force", new_force)

    AD.writeDebugNewBlock("Do we have data for the new force?")
    if mod.force_data[new_force.name] then
      AD.writeDebug("Yes!")
    else
      AD.writeDebug("No: initializing force data!")
      AD_force.init_force_data(new_force, {ignore_events = true})
    end
    local new_force_data = mod.force_data[new_force.name]
    AD.show("old_force_data", old_force_data)
    AD.show("new_force_data", new_force_data)

    AD.writeDebugNewBlock("Adjusting shortcut availability for %s!", {AD.argprint(player)})
    AD_force.set_shortcut_available(player)

    if BP_SANDBOXES then
      AD.writeDebugNewBlock("Checking whether player entered/left Blueprint Sandbox!")
      local prefix = "bpsb-sb-f-"
      local reason

      if AD.prefixed(new_force.name, prefix) then
        reason = "changed to"
        AD.writeDebug("Hiding GUIs of %s!", {AD.argprint(player)})
        AD_gui.hide_guis(player)

        if p_data then
          p_data.suspended = true
          AD.writeDebug("Marked %s as suspended!", {AD.argprint(player)})
        end

        if old_force_data then
          old_force_data.suspended_players = old_force_data.suspended_players or {}
          old_force_data.suspended_players[player.index] = true
          AD.writeDebug("Added %s to list of players suspended by %s!", {AD.argprint(player), AD.argprint(old_force)})
        end

      elseif AD.prefixed(old_force.name, prefix) then
        reason = "returned from"
        AD.writeDebug("Unhiding GUIs of %s!", {AD.argprint(player)})
        AD_gui.unhide_guis(player)

        if p_data and p_data.suspended then
          p_data.suspended = nil
          AD.writeDebug("%s is no longer suspended!", {AD.argprint(player)})
        end

        if new_force_data and new_force_data.suspended_players then
          new_force_data.suspended_players[player.index] = nil
          AD.writeDebug("Removed %s from list of players suspended by %s!", {AD.argprint(player), AD.argprint(old_force)})

          if not next(new_force_data.suspended_players) then
            new_force_data.suspended_players = nil
            AD.writeDebug("Removed mod.force_data[%s].suspended_players!", {new_force.name})
          end
        end
      end

      if reason then
        local msg = string.format("%s %s special force of \"blueprint-sandboxes\"",
                                  AD.argprint(player or "nil"), reason)
        AD.entered_event(event, "leave", msg)
        return
      end
    end

    local state, publish

    local function remove_player_from_state()
      local vehicle = state.entity
      if state.owner == player.index then
        AD.writeDebug("Removing owner of %s!", {AD.argprint(vehicle)})
        AD_vehicle.set_owner(vehicle, nil)

        if not (state.circuit and state.circuit.channel) then
          AD.writeDebug("Removing rendering for selected state!")
          AD_vehicle.remove_vehicle_selected_rendering(vehicle)
        end
        publish = true
      end

      if state.follow == player.index then
        state.follow = nil
        AD.writeDebug("Stopped %s from following %s!", {AD.argprint(vehicle), AD.argprint(player)})
        publish = true
      end
      AD.show("publish", publish)

      if publish then
        AD.writeDebug("Updating %s on GUIs!", {AD.argprint(vehicle)})
        AD_gui.gui_vehicle_publish(state)
      else
        AD.writeDebug("Nothing changed for %s!", {AD.argprint(vehicle)})
      end
    end

    AD.writeDebugNewBlock("Is GCKI_keep_vehicles_on_force_change set?")
    if mod.settings.GCKI_keep_vehicles_on_force_change then
      AD.writeDebug("Yes!")
      AD.writeDebug("Checking vehicles belonging to %s for %s!", {AD.argprint(old_force), AD.argprint(player)})

      local wait_for_GCKI

      for v, vehicle in pairs(old_force_data and old_force_data.vehicles or AD.EMPTY_TAB) do
        if not vehicle.valid then
          AD.writeDebug("Removing entry for invalid vehicle with ID %s!", {v})
          old_force_data.vehicles[v] = nil
        elseif mod.vehicles[v] then
          state = mod.vehicles[v]
          publish = nil

          AD.show("state.GCKI_owned_by", state.GCKI_owned_by)
          AD.show("state.GCKI_owned_by == player.index", state.GCKI_owned_by == player.index)
          AD.show("state.GCKI_locked_by", state.GCKI_locked_by)
          AD.show("state.GCKI_locked_by == player.index", state.GCKI_locked_by == player.index)

          if state.GCKI_owned_by == player.index or state.GCKI_locked_by == player.index then
            AD.writeDebug("Ignoring %s: %s is %s in GCKI!", {
              AD.argprint(vehicle), AD.argprint(player),
              state.GCKI_owned_by == player.index and "owner" or "locker"
            })
            wait_for_GCKI = true
          else
            AD.writeDebug("%s has no GCKI data for %s -- removing player from state!",
                          {AD.argprint(vehicle), AD.argprint(player)})
            remove_player_from_state()

            if p_data then
              local v_id = vehicle.unit_number
              if p_data.show_on_camera and p_data.show_on_camera.id == v_id then
                p_data.show_on_camera = nil
              end
              if p_data.show_on_map and p_data.show_on_map.id == v_id then
                p_data.show_on_map = nil
              end
            end
          end
        end
      end

      local passon_flags = {
        force_rebuild = true,
        keep_show_on_camera = true,
        keep_show_on_map = true,
      }
      AD_gui.initialize_guis(player, passon_flags)

      AD.writeDebugNewBlock("Will GCKI fire custom event?")
      local reason
      if wait_for_GCKI then
        AD.writeDebug("Yes!")
        reason = "Waiting for custom event from GCKI!"
      else
        AD.writeDebug("No: checking whether data of old force must be removed!")
        AD_force.init_force_data(old_force, {create_only = true})

        AD.writeDebugNewBlock("Updating optional events!")
        AD_events.helper.update_optional_events_list({dont_create = true})

        reason = "Player has not claimed/locked vehicles in GCKI!"
      end

      AD.entered_event(event, "leave", reason)
      return
    else
      AD.writeDebug("No: %s is not active!", {GCKI and "setting" or "GCKI"})
    end

    AD.writeDebug("Looking for vehicles belonging to %s!", {AD.argprint(player)})

    do
      local old_vehicles = old_force_data and old_force_data.vehicles
      for v, vehicle in pairs(old_vehicles or AD.EMPTY_TAB) do
        state = mod.vehicles[v]
        publish = nil

        if state then
          AD.writeDebug("Removing %s from state of %s!", {AD.argprint(player), AD.argprint(vehicle)})
          remove_player_from_state()
        end
      end
    end

    if p_data then
      if p_data.show_on_camera then
        AD.writeDebug("Removing show_on_camera from data of %s!", AD.argprint(player))
        p_data.show_on_camera = nil
      end
      if p_data.show_on_map then
        AD.writeDebug("Removing show_on_map from data of %s!", AD.argprint(player))
        p_data.show_on_map = nil
      end
    end

    if new_force_data.show_gui then
      AD.writeDebug("Must rebuild GUIs of %s!", {AD.argprint(player)})
      AD_gui.initialize_guis(player, {force_rebuild = true})
    else
      AD.writeDebug("Must remove GUIs of %s!", {AD.argprint(player)})
      AD_gui.remove_player_guis(player)
    end

    AD.writeDebugNewBlock("Does %s still have (suspended) players?", {AD.argprint(old_force)})
    AD.show("old_force.players", old_force.players)
    AD.show("old_force_data.suspended_players", old_force_data.suspended_players)
    do
      local p = next(old_force.players)
      local ps = old_force_data.suspended_players and next(old_force_data.suspended_players)
      AD.show("p", p)
      AD.show("ps", ps)
      if p or ps then
        AD.writeDebug("Yes: %s!")
      else
        AD.writeDebug("No: removing states of vehicles belonging to old force!")
        local passon_flags = {keep_custom_name = true}
        for v_id, v_data in pairs(mod.vehicles) do
          AD.writeDebugNewBlock("Removing %s from mod.vehicles!", {AD.argprint(v_data.entity)})
          AD_vehicle.remove_vehicle(v_data, passon_flags)
        end
      end
    end

    AD.writeDebugNewBlock("Check whether data of old force must be removed!")
    AD_force.init_force_data(old_force, {create_only = true})

    AD.writeDebugNewBlock("Updating optional events!")
    AD_events.helper.update_optional_events_list()

    AD.entered_event(event, "leave")
  end

  
  
  
  local function is_autodrive_tool(event)
    local item = event.item
    if not item and event.player_index then
      local player = game.get_player(event.player_index)
      if player and player.cursor_stack and player.cursor_stack.valid_for_read then
        item = player.cursor_stack.name
      end
    end
    if not item then return false end
    return item == AD.remote_control_name or (type(item) == "string" and string.find(item, "autodrive") ~= nil)
  end

  
  common_events.on_player_start_selected_area = function(event)
    AD.entered_event(event)
    if not is_autodrive_tool(event) then
      AD.entered_event(event, "leave", "wrong selection tool")
      return
    end
    local p = event.player_index
    mod.player_data = mod.player_data or {}
    mod.player_data[p] = mod.player_data[p] or {}
    mod.player_data[p].is_selecting_area = true
    if AD_player and AD_player.clear_cursor_icons then
      AD_player.clear_cursor_icons(p)
    end
    if AD_player and AD_player.sweep_orphan_cursor_renderings then
      AD_player.sweep_orphan_cursor_renderings(p)
    end
    AD.entered_event(event, "leave")
  end

  
  common_events.on_player_cancel_selected_area = function(event)
    AD.entered_event(event)
    if not is_autodrive_tool(event) then
      AD.entered_event(event, "leave", "wrong selection tool")
      return
    end
    local p = event.player_index
    if mod.player_data and mod.player_data[p] then
      mod.player_data[p].is_selecting_area = nil
    end
    if AD_player and AD_player.update_cursor_icons then
      AD_player.update_cursor_icons(p)
    end
    if AD_player and AD_player.update_selection_frames then
      AD_player.update_selection_frames(p)
    end
    AD.entered_event(event, "leave")
  end

  
  common_events.on_player_selected_area = function(event)
    AD.entered_event(event)
    if not is_autodrive_tool(event) then
      AD.entered_event(event, "leave", "wrong selection tool")
      return
    end
    local p = event.player_index
    if mod.player_data and mod.player_data[p] then
      mod.player_data[p].is_selecting_area = nil
    end
    AD_player.on_player_selected_area(event)
    AD.entered_event(event, "leave")
  end

  
  common_events.on_player_alt_selected_area = common_events.on_player_selected_area

  
  common_events.on_player_reverse_selected_area = function(event)
    AD.entered_event(event)
    if not is_autodrive_tool(event) then
      AD.entered_event(event, "leave", "wrong selection tool")
      return
    end

    local p = event.player_index
    if mod.player_data and mod.player_data[p] then
      mod.player_data[p].is_selecting_area = nil
    end

    if mod.last_loop_patrol_tick and mod.last_loop_patrol_tick[p] == (event.tick or game.tick) then
      AD.entered_event(event, "leave", "skipped duplicate reverse_selected_area on loop_patrol_order tick")
      return
    end

    event.is_shift = (event.name == defines.events.on_player_alt_reverse_selected_area) or (event.is_shift == true) or (event.shift == true)
    event.is_loop = (event.is_loop == true) or (event.is_ctrl == true) or (event.ctrl == true) or (event.control == true)
    AD_player.on_player_alt_selected_area(event)
    if AD_player and AD_player.update_cursor_icons then
      AD_player.update_cursor_icons(p)
    end
    if AD_player and AD_player.update_selection_frames then
      AD_player.update_selection_frames(p)
    end
    AD.entered_event(event, "leave")
  end

  
  common_events.on_player_alt_reverse_selected_area = common_events.on_player_reverse_selected_area

  
  
  
  common_events.on_lua_shortcut = function(event)
    AD.entered_event(event)

    local shortcut = event.prototype_name
    AD.show("shortcut", shortcut)

    if not AD.prefixed(shortcut, "AD_") then
      AD.entered_event(event, "leave", "Nothing to do for shortcut \""..shortcut.."\"!")
      return
    end

    if shortcut == AD.shortcut_name_remote_to_cursor then
      AD.writeDebugNewBlock("Trying to give player %s the remote control!", {event.player_index})
      local success = AD_player.player_control(event.player_index)
      AD.writeDebugNewBlock("%s!", success and "Succeeded" or "Failed")
    else
      AD.writeDebugNewBlock("Nothing to do for %s!", {AD.enquote(shortcut)})
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_player_cursor_stack_changed = function(event)
    AD.entered_event(event)
    if AD_player and AD_player.on_player_cursor_stack_changed then
      AD_player.on_player_cursor_stack_changed(event)
    end
    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_player_set_quick_bar_slot = function(event)
    AD.entered_event(event)
    if AD_player and AD_player.on_player_set_quick_bar_slot then
      AD_player.on_player_set_quick_bar_slot(event)
    end
    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_entity_settings_pasted = function(event)
    AD.entered_event(event)
    if AD_vehicle and AD_vehicle.on_entity_settings_pasted then
      AD_vehicle.on_entity_settings_pasted(event)
    end
    AD.entered_event(event, "leave")
  end
end
