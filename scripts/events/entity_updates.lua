return function(common_events)
  local helper = common_events.helper

  
  
  
  common_events.on_entity_damaged = function(event)
    AD.entered_event(event)

    local damaged, cause
    if event.entity and event.entity.valid then
      damaged = event.entity
    end
    if event.cause and event.cause.valid then
      cause = event.cause
    end

    if not damaged then
      return
    end

    local d_type = damaged.type
    local is_vehicle_type = (d_type == "car" or d_type == "spider-vehicle")
    if not is_vehicle_type and d_type ~= "tree" and (not event.damage_type or event.damage_type.name ~= "impact") then
      return
    end

    local is_fatal = (event.final_health and event.final_health <= 0) or (damaged and damaged.health and damaged.health <= 0)

    if not is_fatal and damaged and damaged.valid and damaged.unit_number then
      if mod.vehicles and mod.vehicles[damaged.unit_number] then
        mod.vehicles[damaged.unit_number].last_damage_tick = event.tick
      end
    end



    local states = mod.vehicles or AD.EMPTY_TAB

    if event.damage_type.name == "impact" then
      AD.writeDebug("Impact damage!")
      if (states[damaged.unit_number] or (cause and states[cause.unit_number])) then
        AD.writeDebug("%s was damaged by %s!", {AD.argprint(damaged), AD.argprint(cause)})
        AD_vehicle.on_entity_damaged(event)
      elseif AD_vehicle.is_autodrive_vehicle(damaged) or AD_vehicle.is_autodrive_vehicle(cause) then
        AD.writeDebug("Not controlled by us: %s was damaged by %s!", {AD.argprint(damaged), AD.argprint(cause)})
        AD_vehicle.on_entity_damaged(event)
      else
        AD.writeDebug("Nothing to do for %s or %s!", {AD.argprint(damaged), AD.argprint(cause)})
      end

    elseif states[damaged.unit_number] then
      AD.writeDebug("Other damage type: %s", {AD.argprint(event.damage_type)})
      local state = states[damaged.unit_number]
      state.last_damage_tick = event.tick
    else
      AD.nothing_to_do()
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_entity_color_changed = function(event)
    AD.entered_event(event)

    local vehicle = event.entity
    local v_id = vehicle.unit_number

    AD.show("vehicle", vehicle)
    AD.show("vehicle.color", vehicle.color, "line")
    AD.show("mod.expect_color_change", mod.expect_color_change)

    if AD.is_vehicle_recolor_enabled and not AD.is_vehicle_recolor_enabled() then
      AD.entered_event(event, "leave", "vehicle recolor disabled in settings")
      return
    end

    if not AD_vehicle.is_autodrive_vehicle(vehicle) then
      AD.entered_event(event, "leave", "nothing to do for "..AD.argprint(vehicle))
      return
    elseif mod.expect_color_change then
      AD.writeDebugNewBlock("Looking for expected color changes!")
      local expected = mod.expect_color_change[v_id]
      AD.show("expected color", expected)

      if expected then
        AD.writeDebug("Removing mark for %s.", {AD.argprint(vehicle)})
        AD_vehicle.unmark_color_change(vehicle)
        AD.entered_event(event, "leave", "expected color change")
        return
      end
    end

    AD.writeDebug("Storing new orig_color of %s (%s)!", {AD.argprint(vehicle), vehicle.color})
    AD_vehicle.store_orig_color(vehicle)

    AD.writeDebugNewBlock("Resetting color of %s?", AD.argprint(vehicle))
    do
      local flags = { GCKI_skip_next_event = true, GCKI_store_original_color = true }
      AD_vehicle.reset_color(vehicle, flags)
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_entity_renamed = function(event)
    AD.entered_event(event)

    if GCKI then
      AD.entered_event(event, "leave", "GCKI will handle this")
      return
    end

    local vehicle
    if (AD_vehicle.is_autodrive_vehicle(event.entity) or AD_vehicle.is_GCKI_vehicle(event.entity)) then
      vehicle = event.entity
    end
    AD.show("vehicle", vehicle)

    if not vehicle or vehicle.type ~= "spider-vehicle" then
      AD.entered_event(event, "leave", "not a proper spider-vehicle type")
      return
    end

    local player = AD.ascertain_player(event.player_index) or vehicle.last_user
    AD.show("player", player)

    local old_name = event.old_name
    local new_name = vehicle.entity_label
    local named_id = mod.named_vehicles.by_name[old_name]
    local named_by = mod.named_vehicles.by_id[named_id] and mod.named_vehicles.by_id[named_id].named_by
    AD.show("old_name", old_name)
    AD.show("new_name", new_name)
    AD.show("named_id", named_id)
    AD.show("named_by", named_by)

    local update_guis

    if named_by then
      AD.writeDebug("Old name %s has been stored!", {AD.enquote(old_name)})
      if old_name == new_name then
        AD.writeDebug("Nothing to do -- old name and new name are the same!")
      else
        AD.writeDebug("%s and %s differ!", {AD.argprint(old_name), AD.argprint(new_name)})
        if player.index ~= named_by then
          AD.writeDebug("%s is not allowed to change custom name of %s. Reset!", {AD.argprint(player), AD.argprint(vehicle)})
          vehicle.entity_label = old_name
        else
          AD.writeDebug("%s may change custom name of %s.", {AD.argprint(player), AD.argprint(vehicle)})
          if new_name then
            local args = {player = player, vehicle = vehicle, new_name = new_name}
            AD_vehicle.edit_vehicle_name(args, script.mod_name)
          else
            update_guis = true
            AD.writeDebug("Removing custom name %s.", {AD.argprint(old_name)})
            AD_vehicle.remove_vehicle_name(vehicle.unit_number, script.mod_name)
          end
        end
      end
    elseif mod.vehicles[vehicle.unit_number] then
      if new_name then
        AD.writeDebug("Adding new custom name %s to %s!", {AD.argprint(new_name), AD.argprint(vehicle)})
        local args = {player = player, vehicle = vehicle, new_name = new_name}
        AD_vehicle.edit_vehicle_name(args, script.mod_name)
      else
        update_guis = true
        AD.writeDebug("Removing custom name %s from %s!", {AD.argprint(old_name), AD.argprint(vehicle)})
        AD_vehicle.remove_vehicle_name(vehicle.unit_number, script.mod_name)
      end
    elseif new_name then
      AD.writeDebug("Adding new custom name %s to %s (not controlled by us)!", {AD.enquote(new_name), AD.argprint(vehicle)})
      local args = {player = player, vehicle = vehicle, new_name = new_name}
      AD_vehicle.edit_vehicle_name(args, script.mod_name)
    end

    if update_guis then
      local v_state = mod.vehicles and vehicle and vehicle.valid and mod.vehicles[vehicle.unit_number]
      if v_state then
        AD.writeDebug("Must update name of %s in GUIs!", {AD.argprint(vehicle)})
        AD_gui.update_guis(v_state)
      end
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.script_raised_teleported = function(event)
    AD.entered_event(event)

    if event.mod_name == AUTODRIVE_NAME then
      AD.entered_event(event, "leave", "We raised this event ourselves!")
      return
    end

    local vehicle = event.entity
    if not (vehicle and vehicle.valid) then
      AD.entered_event(event, "leave", "No valid vehicle!")
      return
    end

    local old = game.get_surface(event.old_surface_index)
    local new = vehicle.surface
    AD.show("old", old)
    AD.show("new", new)
    AD.show("event.name_render_text_id", event.name_render_text_id)

    AD.writeDebugNewBlock("Has %s been teleported across surfaces?", {AD.argprint(vehicle)})
    if old ~= new then
      AD.writeDebug("Yes! Has vehicle been loaded/unloaded by Vehicle Wagon?")

      if new.name == AD.VW_hidden_surface_name then
        AD.writeDebug("Yes: loaded!")
        AD_vehicle.vehicle_wagons_load(vehicle, old)
      elseif old.name == AD.VW_hidden_surface_name then
        AD.writeDebug("Yes: unloaded!")
        AD_vehicle.vehicle_wagons_unload(vehicle)
      else
        AD.writeDebug("No!")
        local state = mod.vehicles[vehicle.unit_number]
        local g_id = state and ((state.circuit and state.circuit.channel) or state.group)
        AD.show("g_id", g_id)
        if g_id then
          AD.writeDebug("Yes: trying to remove it from group!")
          AD_vehiclegroup.remove_from_group(vehicle, g_id, old)
        else
          AD.writeDebug("No!")
        end

        AD.writeDebugNewBlock("Checking for missing renderings of %s!", AD.argprint(vehicle))
        AD_vehicle.restore_renderings(vehicle, event.name_render_text_id)

        if state then
          AD.writeDebug("Yes!")
          AD_gui.update_guis(state)
        end
      end
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_script_path_request_finished = function(event)
    AD.entered_event(event)

    if mod.convoy_trunk_requests and mod.convoy_trunk_requests[event.id] then
      local convoy_id = mod.convoy_trunk_requests[event.id]
      mod.convoy_trunk_requests[event.id] = nil
      if AD_driving and AD_driving.convoy and AD_driving.convoy.handle_trunk_path_finished then
        AD_driving.convoy.handle_trunk_path_finished(event, convoy_id)
      end
    elseif mod.convoy_entry_requests and mod.convoy_entry_requests[event.id] then
      local data = mod.convoy_entry_requests[event.id]
      mod.convoy_entry_requests[event.id] = nil
      if AD_driving and AD_driving.convoy and AD_driving.convoy.handle_entry_path_finished then
        AD_driving.convoy.handle_entry_path_finished(event, data)
      end
    elseif mod.convoy_exit_requests and mod.convoy_exit_requests[event.id] then
      local data = mod.convoy_exit_requests[event.id]
      mod.convoy_exit_requests[event.id] = nil
      if AD_driving and AD_driving.convoy and AD_driving.convoy.handle_exit_path_finished then
        AD_driving.convoy.handle_exit_path_finished(event, data)
      end
    elseif mod.convoy_extension_requests and mod.convoy_extension_requests[event.id] then
      local data = mod.convoy_extension_requests[event.id]
      mod.convoy_extension_requests[event.id] = nil
      if AD_driving and AD_driving.convoy and AD_driving.convoy.handle_extension_path_finished then
        AD_driving.convoy.handle_extension_path_finished(event, data)
      end
    elseif mod.path_extension_requests and mod.path_extension_requests[event.id] then
      local data = mod.path_extension_requests[event.id]
      mod.path_extension_requests[event.id] = nil
      if AD_path and AD_path.handle_extension_path_finished then
        AD_path.handle_extension_path_finished(event, data)
      end
    elseif mod.path_requests and mod.path_requests[event.id] then
      AD_path.request_path_finished(event)
    else
      AD.writeDebug("Ignoring path request #%s!", {event.id})
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_chunk_generated = function(event)
    AD.entered_event(event)

    local s = event.surface.index
    local x, y = event.position.x, event.position.y

    local chunks = mod.generate_chunks
    local c_data = chunks and chunks[s] and chunks[s][x] and chunks[s][x][y]
    if not c_data then
      AD.entered_event(event, "leave", "not our chunk")
      return
    end

    local state, vehicle

    for v, v_id in pairs(c_data) do
      state = mod.vehicles and mod.vehicles[v_id]
      if state then
        vehicle = state.entity
        if vehicle and vehicle.valid then
          AD.writeDebug("Adding goal to state of %s!", {AD.argprint(vehicle)})
          if state.path_when_chunk then
            state.goal = state.path_when_chunk.goal
          end
          state.repath_after_tick = game.tick + (state.tick_distributor or 1)
        end
        state.path_when_chunk = nil
      end
    end

    AD_path.remove_chunk_request(s, x, y)

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_spider_command_completed = function(event)
    AD.entered_event(event)

    local vehicle = event.vehicle
    local state = mod.vehicles[vehicle.unit_number]
    AD.show("state", state)

    if state then
      AD.show("vehicle.autopilot_destination", vehicle.autopilot_destination)
      AD.show("state.path", state.path)

      if vehicle.autopilot_destination then
        AD.writeDebug("%s has reached a waypoint!", {AD.argprint(vehicle)})
        AD_path.remove_path_segment(state)
        if AD_vehicle and AD_vehicle.sync_spider_autopilot then
          AD_vehicle.sync_spider_autopilot(state, vehicle)
        end
      elseif state.path and #state.path > 1 then
        AD.writeDebug("%s completed micro-waypoint, advancing to next segment!", {AD.argprint(vehicle)})
        AD_path.remove_path_segment(state)
        if AD_vehicle and AD_vehicle.sync_spider_autopilot then
          AD_vehicle.sync_spider_autopilot(state, vehicle)
        end
      elseif state.path and #state.path == 1 then
        AD.writeDebug("Spidertron %s reached final destination!", {AD.argprint(vehicle)})
        AD_path.remove_path_segment(state)
        AD_path.remove_path_rendering(state)
        AD_vehicle.notify(state, {"AUTODRIVE-messages.arrived"})
        state.arrived = game.tick
        AD_vehicle.reset_vehicle(state)
        AD.show("state after reset_vehicle", state)
      end
    else
      AD.writeDebug("%s isn't an Autodrive vehicle", AD.argprint(vehicle))
    end

    AD.entered_event(event, "leave")
  end
end
