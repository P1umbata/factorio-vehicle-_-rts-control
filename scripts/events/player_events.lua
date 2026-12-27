local Renderer = require("scripts.vehicle_groups.renderer")
local Layout = require("scripts.vehicle_groups.layout")

return function(common_events)
  local helper = common_events.helper

  
  
  
  common_events.on_player_joined_game = function(event)

    local p = event.player_index
    local p_data = mod.player_data[p]

    if p_data and p_data.initialized then
      p_data.initialized = nil
      AD_force.set_shortcut_available(p)
      if AD_custom_input and AD_custom_input.helper and AD_custom_input.helper.check_optional_events then
        AD_custom_input.helper.check_optional_events()
      end
    else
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

  end

  
  
  
  common_events.on_pre_player_left_game = function(event)
    local player = AD.ascertain_player(event.player_index)
    if AD_gui_vehicles and AD_gui_vehicles.formation_preview and AD_gui_vehicles.formation_preview.hide_preview_frame then
      AD_gui_vehicles.formation_preview.hide_preview_frame(player)
    end
  end

  
  
  
  common_events.on_pre_player_removed = function(event)
    local player = AD.ascertain_player(event.player_index)
    if AD_gui_vehicles and AD_gui_vehicles.formation_preview and AD_gui_vehicles.formation_preview.hide_preview_frame then
      AD_gui_vehicles.formation_preview.hide_preview_frame(player)
    end
    AD_player.remove_player(event.player_index)
  end

  
  
  
  common_events.on_player_driving_changed_state = function(event)

    local player = AD.ascertain_player(event.player_index)
    local vehicle = event.entity
    local is_supported_vehicle = vehicle and vehicle.valid and (vehicle.type == "car" or vehicle.type == "spider-vehicle")
    local state = is_supported_vehicle and mod.vehicles and mod.vehicles[vehicle.unit_number]

    if is_supported_vehicle then
      local occupants = AD_vehicle.get_occupants(vehicle) or AD.EMPTY_TAB
      for role, object in pairs(state and state.occupants or AD.EMPTY_TAB) do
      end
      for role, object in pairs(occupants or AD.EMPTY_TAB) do
      end

      if state then
        state.occupants = next(occupants) and occupants
end

      local is_boarding = player and player.valid and (player.vehicle == vehicle or player.physical_vehicle == vehicle or (vehicle.get_driver() and (vehicle.get_driver() == player or vehicle.get_driver().player == player)) or (vehicle.get_passenger() and (vehicle.get_passenger() == player or vehicle.get_passenger().player == player)))
      if is_boarding then
        if vehicle and vehicle.valid and vehicle.type == "car" and AD_vehicle and AD_vehicle.restore_base_friction then
          AD_vehicle.restore_base_friction(vehicle, state)
        end
        if AD_vehicle and AD_vehicle.release_transport_dummy then
          AD_vehicle.release_transport_dummy(vehicle, state)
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

      AD_vehicle.reset_color(vehicle, occupants)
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
      
      if math.abs(ent.speed or 0) <= 0.001 and not (AD_vehicle and AD_vehicle.is_combat_dummy_needed_remotely and AD_vehicle.is_combat_dummy_needed_remotely(ent)) then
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

    if mod.expect_playerforce_change then
      local p = event.player_index
      if mod.expect_playerforce_change[p] then
        mod.expect_playerforce_change[p] = nil
        if not next(mod.expect_playerforce_change) then
          mod.expect_playerforce_change = nil
        end
        return
end
    end

    local player = game.get_player(event.player_index)
    local p_data = mod.player_data[event.player_index]

    local old_force = event.force
    local old_force_data = mod.force_data[old_force.name]

    local new_force = player.force

    if not mod.force_data[new_force.name] then
      AD_force.init_force_data(new_force, {ignore_events = true})
    end
    local new_force_data = mod.force_data[new_force.name]

    AD_force.set_shortcut_available(player)

    if BP_SANDBOXES then
      local prefix = "bpsb-sb-f-"
      local reason

      if AD.prefixed(new_force.name, prefix) then
        reason = "changed to"
        AD_gui.hide_guis(player)

        if p_data then
          p_data.suspended = true
        end

        if old_force_data then
          old_force_data.suspended_players = old_force_data.suspended_players or {}
          old_force_data.suspended_players[player.index] = true
        end

      elseif AD.prefixed(old_force.name, prefix) then
        reason = "returned from"
        AD_gui.unhide_guis(player)

        if p_data and p_data.suspended then
          p_data.suspended = nil
        end

        if new_force_data and new_force_data.suspended_players then
          new_force_data.suspended_players[player.index] = nil

          if not next(new_force_data.suspended_players) then
            new_force_data.suspended_players = nil
          end
        end
      end

      if reason then
        return
      end
    end

    local state, publish

    local function remove_player_from_state()
      local vehicle = state.entity
      if state.owner == player.index then
        AD_vehicle.set_owner(vehicle, nil)

        if not (state.circuit and state.circuit.channel) then
          AD_vehicle.remove_vehicle_selected_rendering(vehicle)
        end
        publish = true
      end

      if state.follow == player.index then
        state.follow = nil
        publish = true
      end

      if publish then
        AD_gui.gui_vehicle_publish(state)
      end
    end

    do
      local old_vehicles = old_force_data and old_force_data.vehicles
      for v, vehicle in pairs(old_vehicles or AD.EMPTY_TAB) do
        state = mod.vehicles[v]
        publish = nil

        if state then
          remove_player_from_state()
        end
      end
    end

    if p_data then
      if p_data.show_on_camera then
        p_data.show_on_camera = nil
      end
      if p_data.show_on_map then
        p_data.show_on_map = nil
      end
    end

    if new_force_data.show_gui then
      AD_gui.initialize_guis(player, {force_rebuild = true})
    else
      AD_gui.remove_player_guis(player)
    end

    do
      local p = next(old_force.players)
      local ps = old_force_data.suspended_players and next(old_force_data.suspended_players)
      if not (p or ps) then
        local passon_flags = {keep_custom_name = true}
        for v_id, v_data in pairs(mod.vehicles) do
          AD_vehicle.remove_vehicle(v_data, passon_flags)
        end
      end
    end

    AD_force.init_force_data(old_force, {create_only = true})

    AD_events.helper.update_optional_events_list()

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

  local function is_reverse_selection_mode(selection_mode)
    return selection_mode == defines.selection_mode.reverse_select
        or selection_mode == defines.selection_mode.alt_reverse_select
  end

  local function clear_order_drag(p)
    if AD_player and AD_player.clear_order_drag then
      AD_player.clear_order_drag(p)
    elseif Renderer and Renderer.clear_order_drag_arrow then
      Renderer.clear_order_drag_arrow(p)
    end
  end

  
  common_events.on_player_start_selected_area = function(event)
    if not is_autodrive_tool(event) then
      return
    end
    local p = event.player_index
    mod.player_data = mod.player_data or {}
    mod.player_data[p] = mod.player_data[p] or {}
    mod.player_data[p].is_selecting_area = true
    if is_reverse_selection_mode(event.selection_mode) then
      local cur_tick = event.tick or game.tick
      local start_pos = event.position or event.cursor_position
      if mod.last_loop_patrol_tick and mod.last_loop_patrol_tick[p] == cur_tick then
        clear_order_drag(p)
      elseif start_pos and event.surface and event.surface.valid then
        local player = AD.ascertain_player(p)
        local preview_vehicles = (player and player.valid and AD_player and AD_player.get_drag_preview_vehicles)
                               and AD_player.get_drag_preview_vehicles(player, event.surface) or nil
        if event.selection_mode == defines.selection_mode.alt_reverse_select
           and AD_player and AD_player.is_active_loop_placement
           and AD_player.is_active_loop_placement(preview_vehicles, p, cur_tick) then
          clear_order_drag(p)
        else
          local drag_data = {
            start_pos = { x = start_pos.x, y = start_pos.y },
            start_tick = cur_tick,
            surface_index = event.surface.index,
          }
          if preview_vehicles and #preview_vehicles > 0 then
            local metrics = Layout.calculate_group_metrics(preview_vehicles, drag_data.start_pos, { player = player, p = p })
            if metrics then
              local radii = {}
              for _, sv in ipairs(metrics.sorted_vehicles) do
                table.insert(radii, Renderer.get_vehicle_reticle_radius(sv.vehicle))
              end
              drag_data.n_vehicles = #metrics.sorted_vehicles
              drag_data.spacing = metrics.spacing
              drag_data.shape = metrics.shape
              drag_data.radii = radii
            end
          end
          mod.player_data[p].order_drag = drag_data
        end
      end
    else
      clear_order_drag(p)
    end
    if AD_player and AD_player.clear_cursor_icons then
      AD_player.clear_cursor_icons(p)
    end
    if AD_player and AD_player.sweep_orphan_cursor_renderings then
      AD_player.sweep_orphan_cursor_renderings(p)
    end
  end

  
  common_events.on_player_change_selected_area = function(event)
    if not is_autodrive_tool(event) then
      return
    end
    local p = event.player_index
    if not is_reverse_selection_mode(event.selection_mode) then
      if Renderer and Renderer.clear_order_drag_arrow then
        Renderer.clear_order_drag_arrow(p)
      end
      return
    end

    local p_data = mod.player_data and mod.player_data[p]
    local player = game.get_player(p)
    if player and player.valid and AD_player and AD_player.update_order_drag_preview then
      AD_player.update_order_drag_preview(player, p_data, event.cursor_position, event.surface, event.tick or game.tick)
    end
  end

  
  common_events.on_player_cancel_selected_area = function(event)
    if not is_autodrive_tool(event) then
      return
    end
    local p = event.player_index
    if mod.player_data and mod.player_data[p] then
      mod.player_data[p].is_selecting_area = nil
    end
    clear_order_drag(p)
    if AD_player and AD_player.update_cursor_icons then
      AD_player.update_cursor_icons(p)
    end
    if AD_player and AD_player.update_selection_frames then
      AD_player.update_selection_frames(p)
    end
  end

  
  common_events.on_player_selected_area = function(event)
    if not is_autodrive_tool(event) then
      return
    end
    local p = event.player_index
    if mod.player_data and mod.player_data[p] then
      mod.player_data[p].is_selecting_area = nil
    end
    clear_order_drag(p)
    AD_player.on_player_selected_area(event)
  end

  
  common_events.on_player_alt_selected_area = common_events.on_player_selected_area

  
  common_events.on_player_reverse_selected_area = function(event)
    if not is_autodrive_tool(event) then
      return
    end

    local p = event.player_index
    local p_data = mod.player_data and mod.player_data[p]
    local cur_tick = event.tick or game.tick

    if mod.last_loop_patrol_tick and mod.last_loop_patrol_tick[p] == cur_tick then
      if p_data then
        p_data.is_selecting_area = nil
      end
      clear_order_drag(p)
      return
    end

    local is_shift = (event.name == defines.events.on_player_alt_reverse_selected_area) or (event.is_shift == true) or (event.shift == true)
    local is_loop = (event.is_loop == true) or (event.is_ctrl == true) or (event.ctrl == true) or (event.control == true)
    local drag = p_data and p_data.order_drag
    if (not is_loop) and drag and drag.start_pos and event.area and event.surface and event.surface.valid and drag.surface_index == event.surface.index then
      local area = event.area
      local end_x = (math.abs(area.right_bottom.x - drag.start_pos.x) >= math.abs(area.left_top.x - drag.start_pos.x))
                    and area.right_bottom.x or area.left_top.x
      local end_y = (math.abs(area.right_bottom.y - drag.start_pos.y) >= math.abs(area.left_top.y - drag.start_pos.y))
                    and area.right_bottom.y or area.left_top.y
      local dx = end_x - drag.start_pos.x
      local dy = end_y - drag.start_pos.y
      local min_dist_sq = (AD_player and AD_player.ORDER_DRAG_MIN_DIST_SQ) or 4.0
      local min_ticks = (AD_player and AD_player.ORDER_DRAG_MIN_TICKS) or 18
      local elapsed = cur_tick - (drag.start_tick or cur_tick)
      local dist_sq = dx * dx + dy * dy
      if elapsed >= min_ticks and dist_sq > min_dist_sq then
        local dist = math.sqrt(dist_sq)
        event.target_override = { x = drag.start_pos.x, y = drag.start_pos.y }
        event.formation_dir = { x = dx / dist, y = dy / dist }
        if Layout and Layout.resolve_drag_layers then
          event.formation_layers = Layout.resolve_drag_layers(dist, math.sqrt(min_dist_sq), drag.spacing, drag.n_vehicles, drag.shape)
        end
      end
    end

    if p_data then
      p_data.is_selecting_area = nil
    end
    clear_order_drag(p)

    event.is_shift = is_shift
    event.is_loop = is_loop
    AD_player.on_player_alt_selected_area(event)
    if AD_player and AD_player.update_cursor_icons then
      AD_player.update_cursor_icons(p)
    end
    if AD_player and AD_player.update_selection_frames then
      AD_player.update_selection_frames(p)
    end
  end

  
  common_events.on_player_alt_reverse_selected_area = common_events.on_player_reverse_selected_area

  
  
  
  common_events.on_lua_shortcut = function(event)

    local shortcut = event.prototype_name

    if not AD.prefixed(shortcut, "AD_") then
      return
    end

    if shortcut == AD.shortcut_name_remote_to_cursor then
      local success = AD_player.player_control(event.player_index)
end

  end

  
  
  
  common_events.on_player_cursor_stack_changed = function(event)
    if AD_player and AD_player.on_player_cursor_stack_changed then
      AD_player.on_player_cursor_stack_changed(event)
    end
  end

  
  
  
  common_events.on_player_set_quick_bar_slot = function(event)
    if AD_player and AD_player.on_player_set_quick_bar_slot then
      AD_player.on_player_set_quick_bar_slot(event)
    end
  end

  
  
  
  common_events.on_entity_settings_pasted = function(event)
    if AD_vehicle and AD_vehicle.on_entity_settings_pasted then
      AD_vehicle.on_entity_settings_pasted(event)
    end
  end
end
