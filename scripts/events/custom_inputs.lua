AD.entered_file()











local custom_inputs = {}
custom_inputs.helper = {}

local helper = custom_inputs.helper









helper.register_optional_custom_input_events = function()
  AD.entered_function()

  local event_list = mod.enable_optional_custom_inputs or AD.EMPTY_TAB
AD.show("event_list", event_list)
  for event_name, event_handler_name in pairs(event_list) do
    AD.writeDebug("Registering handler for custom-input event %s!",
                  {AD.enquote(event_name)})


    script.on_event(event_name, custom_inputs[event_handler_name])
  end

  AD.entered_function("leave")
end



helper.enable_optional_custom_inputs = function(event_or_list)
  AD.entered_function({event_or_list})

  
    
    
  local event_list

  
  if type(event_or_list) == "table" then
    event_list = event_or_list
  
  
  else
    for list_name, list in pairs(AD_custom_input_lists.optional or AD.EMPTY_TAB) do
AD.show(list_name, list)
      for e_name, e_handler_name in pairs(list) do
AD.show(e_name, e_handler_name)
        if e_name == event_or_list then
          AD.writeDebug("Found handler for event of custom input %s!",
                        {AD.enquote(e_name)})
          event_list = { [e_name] = e_handler_name }
          break
        end
      end
    end
  end
AD.show("event_list", event_list)

  for e_name, e_handler_name in pairs(event_list or AD.EMPTY_TAB) do
    script.on_event(e_name, custom_inputs[e_handler_name])

    mod.enable_optional_custom_inputs = mod.enable_optional_custom_inputs or {}
    mod.enable_optional_custom_inputs[e_name] = e_handler_name
    AD.writeDebug("Enabled event %s.", {e_name})
  end

  AD.entered_function("leave")
end




helper.disable_optional_custom_inputs = function(event_or_list)
  AD.entered_function({event_or_list})

  AD.assert(event_or_list, {"table", "string"}, "custom input or list of custom inputs")

  local event_list

  
  if type(event_or_list) == "table" then
    event_list = event_or_list
  
  
  else
    event_list = { [event_or_list] = true }
  end

  for e_name, e in pairs(event_list) do
    script.on_event(e_name, nil)
    if mod.enable_optional_custom_inputs then
      mod.enable_optional_custom_inputs[e_name] = nil
    end
    AD.writeDebug("Disabled handler for event \"%s\"", {e_name})
  end

  AD.entered_function("leave")
end



helper.check_optional_events = function()
  AD.entered_function()

AD.show("mod.enable_optional_custom_inputs", mod.enable_optional_custom_inputs)

  local states = mod.vehicles and next(mod.vehicles)
  local others = mod.vehicles_orig_color and next(mod.vehicles_orig_color)
AD.show("states", states)
AD.show("others", others)

  local optional_inputs = AD_custom_input_lists.optional

  AD.writeDebugNewBlock("Enable handlers for custom inputs that need a state?")
  if states then
    AD.writeDebug("Yes!")
    helper.enable_optional_custom_inputs(optional_inputs.need_state)
  else
    AD.writeDebug("No: trying to disable events!")
    helper.disable_optional_custom_inputs(optional_inputs.need_state)
  end

  AD.writeDebugNewBlock("Enable handlers for custom inputs that need any vehicle?")
  if states or others then
    AD.writeDebug("Yes!")
    helper.enable_optional_custom_inputs(optional_inputs.need_vehicle)
  else
    AD.writeDebug("No: trying to disable events!")
    helper.disable_optional_custom_inputs(optional_inputs.need_vehicle)
  end

  AD.writeDebugNewBlock("Enable handlers for custom inputs that need our unlock?")
  do
    local unlocked
    for f_name, f_data in pairs(mod.force_data or AD.EMPTY_TAB) do
  AD.show("f_data.researched", f_data.researched)
      if f_data.researched and next(f_data.researched) then
        unlocked = true
        break
      end
    end
    if unlocked then
      AD.writeDebug("Yes!")
      helper.enable_optional_custom_inputs(optional_inputs.need_unlocktech)
    else
      AD.writeDebug("No: trying to disable events!")
      helper.disable_optional_custom_inputs(optional_inputs.need_unlocktech)
    end
  end

  AD.entered_function("leave")
end








custom_inputs.player_cancelled_path = function(event)
  AD.entered_event(event)

  local p = event.player_index
  local player = AD.ascertain_player(p)
  local v = player.vehicle
AD.show("p", p)
AD.show("player", player)
AD.show("v", v)
  local state = v and v.valid and mod.vehicles[v.unit_number]
AD.show("state", state)

  AD.writeDebugNewBlock("Do we have a state with active orders?")
  local has_order = state and (state.path or state.goal or state.is_patrol or state.loop_waypoints or state.order_queue or (v and v.valid and v.type == "spider-vehicle" and (v.autopilot_destination ~= nil or (v.autopilot_destinations and #v.autopilot_destinations > 0))))
  if has_order then
    AD.writeDebug("Yes!")
    local char
    if player.character and player.character.valid then
      char = player.character
    end

    local driver = state.occupants and state.occupants.driver
AD.show("driver", driver)
AD.show("driver == p", driver == p)

    AD.writeDebugNewBlock("Is player %s driver of %s?", {p, AD.argprint(v)})
    
    if driver == player or driver == char then
      AD.writeDebug("Yes (%s): cancelling path!", AD.argprint(player or char))
      AD_path.remove_path(state, {"AUTODRIVE-messages.cancelled-path"})

    else
      AD.writeDebug("No!")
    end
  else
    AD.writeDebug("No: no %s!", {state and "path" or "state"})
  end

  AD.entered_event(event, "leave")
end


custom_inputs.emergency_brake = function(event)
  AD.entered_event(event)

  local p = event.player_index
  local player = AD.ascertain_player(p)
AD.show("p", p)
AD.show("player", player)

  local v = player.vehicle
AD.show("v", v)

  
  
  if not AD_vehicle.is_autodrive_vehicle(v) then
    AD.entered_event(event, "leave", AD.argprint(v).." is not a valid vehicle!")
    return
  end

  
  
  local pass_on_flags

  local state = mod.vehicles[v.unit_number]
AD.show("state", state)

  
  AD.writeDebugNewBlock("Do we have a state with active orders?")
  local has_order = state and (state.path or state.goal or state.is_patrol or state.loop_waypoints or state.order_queue or (v and v.valid and v.type == "spider-vehicle" and (v.autopilot_destination ~= nil or (v.autopilot_destinations and #v.autopilot_destinations > 0))))
  if has_order then
    AD.writeDebug("Yes: cancelling path!")
    AD_path.remove_path(state, {"AUTODRIVE-messages.emergency-brake"})
  else
    AD.writeDebug("No: no %s!", {state and "path" or "state"})
  end

  
  
  
  local other = mod.bouncing_other and mod.bouncing_other[v.unit_number]
  if state and state.bounce then
    AD.writeDebug("Mark state to stop bouncing!")
    state.bounce.bounce_until_tick = game.tick
  elseif other then
    AD.writeDebug("Mark other vehicle to stop bouncing!")
    other.bounce_until_tick = game.tick
  end

  
  AD.writeDebugNewBlock("Is %s steamrolling something?", {AD.argprint(v)})
  if state and state.steamroll_until_tick then
    AD.writeDebug("Yes: removing state.steamroll_until_tick!")
    state.steamroll_until_tick = nil
  else
    AD.writeDebug("No!")
  end

  
  AD.writeDebugNewBlock("Stop %s?", AD.argprint(v))
  if v.speed ~= 0 then
    AD.writeDebug("Yes: braking hard!")
    
    
    pass_on_flags = {ignore_path = true}
    AD_vehicle.brake_hard(v, pass_on_flags)
  else
    AD.writeDebug("No: already stopped!")
  end

  AD.entered_event(event, "leave")
end


custom_inputs.give_remote_control = function(event)
  AD.entered_event(event)

  local player = game.get_player(event.player_index)
  if player and player.opened then
    AD.writeDebugNewBlock("Player has a GUI opened, ignoring give_remote_control!")
    AD.entered_event(event, "leave")
    return
  end

  if player and player.selected then
    AD.writeDebugNewBlock("Player is hovering an entity, ignoring give_remote_control!")
    AD.entered_event(event, "leave")
    return
  end

  local p = event.player_index
  mod.player_data[p] = mod.player_data[p] or {}
  local p_data = mod.player_data[p]
  
  p_data.q_clicks = p_data.q_clicks or {count = 0, tick = 0}
  
  
  if event.tick - p_data.q_clicks.tick < 30 then
    p_data.q_clicks.count = p_data.q_clicks.count + 1
  else
    p_data.q_clicks.count = 1
  end
  
  p_data.q_clicks.tick = event.tick
  
  if p_data.q_clicks.count >= 3 then
    p_data.q_clicks.count = 0
    AD.writeDebugNewBlock("Trying to give player %s the remote control!", {p})
    local success = AD_player.player_control(p)
    AD.writeDebugNewBlock("%s!", success and "Succeeded" or "Failed")
  end

  AD.entered_event(event, "leave")
end





custom_inputs.loop_patrol_order = function(event)
  AD.entered_event(event)

  local p = event.player_index
  local player = AD.ascertain_player(p)
  if not (player and player.valid) then
    AD.entered_event(event, "leave", "invalid player")
    return
  end

  local cursor_pos = event.cursor_position
  if not cursor_pos then
    AD.entered_event(event, "leave", "no cursor position")
    return
  end

  local item = player.cursor_stack and player.cursor_stack.valid_for_read and player.cursor_stack.name
  if not item and player.cursor_ghost then
    item = player.cursor_ghost.name.name or player.cursor_ghost.name
  end

  if not item or (item ~= AD.remote_control_name and not string.find(item, "autodrive")) then
    AD.entered_event(event, "leave", "no remote in cursor")
    return
  end

  local area_event = {
    player_index = p,
    surface = player.surface,
    item = item,
    name = defines.events.on_player_alt_reverse_selected_area,
    area = {
      left_top = { x = cursor_pos.x - 0.5, y = cursor_pos.y - 0.5 },
      right_bottom = { x = cursor_pos.x + 0.5, y = cursor_pos.y + 0.5 }
    },
    is_shift = true,
    is_loop = true,
    is_ctrl = true,
    tick = event.tick
  }

  mod.last_loop_patrol_tick = mod.last_loop_patrol_tick or {}
  mod.last_loop_patrol_tick[p] = event.tick or game.tick

  AD_player.on_player_alt_selected_area(area_event)
  AD.entered_event(event, "leave")
end





local function get_vehicle_under_cursor(player, event)
  if not (player and player.valid) then return nil end

  local function is_valid_vehicle(ent)
    if not (ent and ent.valid) then return false end
    if AD_vehicle and AD_vehicle.is_excluded_vehicle and AD_vehicle.is_excluded_vehicle(ent) then return false end
    local is_v = (AD_vehicle and AD_vehicle.is_autodrive_vehicle and AD_vehicle.is_autodrive_vehicle(ent)) or
                 (ent.type == "car" or ent.type == "spider-vehicle" or ent.type == "locomotive" or
                  ent.type == "cargo-wagon" or ent.type == "fluid-wagon" or ent.type == "artillery-wagon")
    return is_v and true or false
  end

  local target = player.selected
  if target and is_valid_vehicle(target) then
    return target
  end

  if event and event.cursor_position and player.surface and player.surface.valid then
    local pos = event.cursor_position
    local list = player.surface.find_entities_filtered{
      position = pos,
      type = {"car", "spider-vehicle", "locomotive", "cargo-wagon", "fluid-wagon", "artillery-wagon"}
    }
    if list then
      for _, ent in ipairs(list) do
        if is_valid_vehicle(ent) then return ent end
      end
    end

    local area_list = player.surface.find_entities_filtered{
      area = {{pos.x - 0.8, pos.y - 0.8}, {pos.x + 0.8, pos.y + 0.8}},
      type = {"car", "spider-vehicle", "locomotive", "cargo-wagon", "fluid-wagon", "artillery-wagon"}
    }
    if area_list then
      for _, ent in ipairs(area_list) do
        if is_valid_vehicle(ent) then return ent end
      end
    end
  end

  return nil
end



custom_inputs.copy_vehicle_settings = function(event)
  AD.entered_event(event)

  local player = game.get_player(event.player_index)
  if not (player and player.valid) then
    AD.entered_event(event, "leave")
    return
  end

  local target = get_vehicle_under_cursor(player, event)
  if not (target and target.valid) then
    if player.selected and player.selected.valid then
      if mod.player_copied_vehicle then
        mod.player_copied_vehicle[player.index] = nil
      end
    end
    AD.entered_event(event, "leave")
    return
  end

  if target.force ~= player.force then
    AD.entered_event(event, "leave")
    return
  end

  mod.player_copied_vehicle = mod.player_copied_vehicle or {}
  mod.player_copied_vehicle[player.index] = target

  AD.writeDebug("Player %s copied vehicle %s (%s)", {player.name, target.unit_number or target.name, target.type})
  AD.entered_event(event, "leave")
end



custom_inputs.paste_vehicle_settings = function(event)
  AD.entered_event(event)

  local player = game.get_player(event.player_index)
  if not (player and player.valid) then
    AD.entered_event(event, "leave")
    return
  end

  local destination = get_vehicle_under_cursor(player, event)
  if not (destination and destination.valid) then
    AD.entered_event(event, "leave")
    return
  end

  local source = mod.player_copied_vehicle and mod.player_copied_vehicle[player.index]
  if not (source and source.valid) then
    AD.entered_event(event, "leave")
    return
  end

  if AD_vehicle and AD_vehicle.execute_settings_transfer then
    AD_vehicle.execute_settings_transfer(player, source, destination)
  end

  AD.entered_event(event, "leave")
end




custom_inputs.waypoint_decrement = function(event)
  AD.entered_event(event)
  local player = AD.ascertain_player(event.player_index)
  if not (player and player.valid) then
    AD.entered_event(event, "leave")
    return
  end

  local selected = player.selected
  if selected and selected.valid and selected.name == AD.waypoint_marker_name then
    if AD_path and AD_path.decrement_marker_wait then
      AD_path.decrement_marker_wait(selected, player)
    end
  end

  AD.entered_event(event, "leave")
end


AD.entered_file("leave")
return custom_inputs
