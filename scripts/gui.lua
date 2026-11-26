AD.entered_file()

















mod_gui = require("mod-gui")

local gui = {}
gui.vehicles_id_pattern = "^.+_(%d+)"

gui.highlighted_textfield_style = "AD_highlighted_value_textfield"
gui.default_textfield_style     = "AD_stretchable_textfield"

local tooltips = "AD-gui_vehicle-list-tooltips."











gui.get_element_value = function(element)
  AD.entered_function({element})

  AD.assert(element, "LuaGuiElement")

  return  (element.type == 'choose-elem-button' and element.elem_value) or
          (element.type == 'checkbox' and element.state) or
          (element.type == 'radiobutton' and element.state) or
          (element.type == 'slider' and element.slider_value) or
          (element.type == 'switch' and element.switch_state) or
          (element.type == 'textbox' and element.text) or
          (element.type == 'textfield' and element.text) or
          (element.type:match('^.-%-button') and
            (element.tags and element.tags.state or 'off'))
          
            

end





gui.swap_args = function(element, flags)
  AD.entered_function({element, flags})

  
  if (type(element) ~= "userdata" or element.object_name ~= "LuaGuiElement") and
      flags == nil then
    flags, element = element, nil
AD.show("Changed flags", flags)
AD.show("Changed element", element)
  end

  AD.entered_function("leave")
  return element, flags
end





gui.set_element_tags = function(element, tag_or_tags, value)
  AD.entered_function({element, tag_or_tags, value})

  AD.assert(element, "LuaGuiElement")
  AD.assert(tag_or_tags, {"string", "table"}, "tag name or array of name=value")

  local tags = element.tags or {}
AD.show("tags", tags)
  
  if type(tag_or_tags) == "string" then
    AD.writeDebug("Got single tag!")
    tags[tag_or_tags] = value
  
  else
    AD.writeDebug("Got array of tags!")
    for k, v in pairs(tag_or_tags) do
AD.show("k", k)
AD.show("v", v)
      tags[k] = v
    end
  end
AD.show("tags", tags)

  element.tags = tags

  AD.entered_function("leave")
end





gui.make_flow = function(flow_data)
  AD.entered_function({flow_data})

  if type(flow_data) ~= "table" then
    AD.entered_function("leave", "Missing argument!")
    return
  end
AD.show("flow_data.parent", flow_data.parent)

  
  local ret = flow_data.parent.add({
    type = "flow",
    name = flow_data.name,
    direction = flow_data.direction or "vertical",
    visible = true,
  })
  AD.created_msg(ret)

  local title, dragspace, filler, close_button, toggle_button

  
  if flow_data.caption then
    title = ret.add({
      type = "label",
      name = "title",
      caption = flow_data.caption,
      style = "frame_title",
      
      ignored_by_interaction = false,
    })
    title.style.vertically_stretchable = flow_data.vertically_stretchable or false
    
    if flow_data.dragspace then
      title.drag_target = flow_data.parent
    end
    AD.created_msg(title)
  end

AD.show("flow_data.parent", flow_data.parent)
  
  
    
      
      
      
    
    
    
    
    
  
  if flow_data.dragspace then
    dragspace = ret.add({
      type = "empty-widget",
      name = "dragspace",
      
      style = "draggable_space",
    })
    dragspace.drag_target = flow_data.parent
    dragspace.style.horizontally_stretchable = true
    dragspace.style.vertically_stretchable = true
    AD.created_msg(dragspace)

  elseif flow_data.filler then
    filler = ret.add({
      type = "empty-widget",
      name = "filler",
      
      style = "empty_widget",
    })
    filler.style.horizontally_stretchable = true
    filler.style.vertically_stretchable = true
    AD.created_msg(filler)
  end

  
  
    
      
      
      
      
      
      
    
    
  
  
  if flow_data.close_button_name then
    close_button = ret.add({
      type = "sprite-button",
      name = flow_data.close_button_name,
      visible = true,
      style = "frame_action_button",
      
      
      sprite = flow_data.sprite or "utility/close",
      mouse_button_filter = {"left"},
    })
    AD.created_msg(close_button)

  
  elseif flow_data.toggle_button_name then
    toggle_button = ret.add({
      type = "sprite-button",
      name = flow_data.toggle_button_name,
      visible = true,
      style = "frame_action_button",
      
      
      sprite = flow_data.sprite or "utility/close",
      mouse_button_filter = {"left"},
    })
    if flow_data.initial_state then
      AD.writeDebug("Setting initial state tag to %s!", {flow_data.initial_state})
      gui.set_element_tags(toggle_button, "state", flow_data.initial_state)
    end

    AD.created_msg(toggle_button)
  end

  AD.entered_function("leave")
  return ret
end








  

  
  

  
    
    
  




  

  
  
  

  
    
    
    
  




  

  
  
  

  
    
    
    
  








gui.check_vehicle_name = function(event_data)
  AD.entered_function({event_data})

  local element = event_data.element
  
  local v_id = AD.number_from_string(element.name, gui.vehicles_id_pattern)
AD.show("v_id", v_id)

  
  
  local new_name = AD_string.trim_chars(element.text, "\'\"%s")
AD.show("new_name", new_name)

  local vehicle_names = mod.named_vehicles.by_name
  local old_id = vehicle_names[new_name]
AD.show("old_id", old_id)

  local vehicles = mod.named_vehicles.by_id
  local vehicle = vehicles and vehicles[v_id] and vehicles[v_id].entity

  
  if old_id and old_id ~= v_id then
    element.style = "invalid_value_textfield"
    AD.writeDebug("Name %s is already used for %s!",
                    {AD.enquote(new_name), AD.argprint(vehicles[old_id].entity)})

    element.tooltip = {
      tooltips.."id_error",
      vehicle and vehicle.localised_name,
      element.text
    }

  
  
    
  elseif element.style.name ~= gui.highlighted_textfield_style then
    element.style = gui.highlighted_textfield_style
    AD.writeDebug("Reset style of textfield!")
    element.tooltip = (new_name == "") and
                      {tooltips.."id_removed"} or {tooltips.."id_apply"}

  
  else
    AD.writeDebug("Normal input!")
AD.show("element.text", element.text)
AD.show("new_name", new_name)
    element.tooltip = (new_name == "") and
                        {tooltips.."id_removed"} or
                        {tooltips.."id_apply"}

  
  
    


    
    

  
  
    


    
  end

  AD.entered_function("leave")
end





gui.edit_vehicle_name = function(event_data)
  AD.entered_function({event_data})

  local player = AD.ascertain_player(event_data.player_index)
  local p_data = mod.player_data[player.index]

  local element = event_data.element

  local v_id = AD.number_from_string(element.name, gui.vehicles_id_pattern)
  local state = v_id and mod.vehicles[v_id]
  local vehicle = state and state.entity


  
  
  local new_name = AD_string.trim_chars(element.text, "\'\"%s")
  local update_minimap_and_camera

  
  if vehicle and vehicle.valid and new_name then
    local vehicle_ids = mod.named_vehicles.by_id
    local vehicle_names = mod.named_vehicles.by_name

    
    
    element.text = AD.enquote(new_name)

    
    if new_name == "" then
      element.text = tostring(v_id)
      update_minimap_and_camera = true

      AD.writeDebug("Must remove custom name!")
      
      AD_vehicle.remove_vehicle_name(v_id, script.mod_name)

    
    elseif vehicle_names[new_name] and vehicle_names[new_name] ~= v_id then
      AD.writeDebug("Name is already in use")
      local old_id = vehicle_names[new_name]

      element.text = vehicle_ids[v_id] and AD.enquote(vehicle_ids[v_id].name) or
                                            tostring(v_id)
      AD.writeDebug("Custom name \"%s\" is already used for %s!",
                    {new_name, vehicle_ids[old_id] and
                                AD.argprint(vehicle_ids[old_id].entity)})

    
    else
      AD.writeDebug("Using %s as new vehicle name!", {new_name})
      update_minimap_and_camera = true

      local args = {player = player, vehicle = vehicle, new_name = new_name}
      AD_vehicle.edit_vehicle_name(args, script.mod_name)
    end

    if update_minimap_and_camera then
      local name = AD.loc_name(vehicle)
      
      if p_data.show_on_map and p_data.show_on_map.id == v_id then
        p_data.show_on_map.name = name
AD.show("Updated mod.player_data["..player.index.."].name", name)

        AD.writeDebug("Must update minimap GUI!")
        AD_gui_vehicles_map.update_gui(player)
      end

      
      if p_data.show_on_camera and p_data.show_on_camera.id == v_id then
        p_data.show_on_camera.name = name
AD.show("Updated mod.player_data["..player.index.."].name", name)

        AD.writeDebug("Must update camera GUI!")
        AD_gui_vehicles_camera.update_gui(player)
      end
    end

    
    
    element.style = gui.default_textfield_style
    element.tooltip = {tooltips.."id", vehicle.localised_name, element.text}

    gui.update_guis(state)
  end

  AD.entered_function("leave")
end






gui.check_vehicle_names_confirmed = function(event_data)
  AD.entered_function({event_data})

  local element = event_data.element
  local v_id = AD.number_from_string(element.name, gui.vehicles_id_pattern)
AD.show("v_id", v_id)

  
  
  local new_name = AD_string.trim_chars(element.text, "\'\"%s")
AD.show("new_name", AD.enquote(new_name) or "nil")

  local vehicle_ids = mod.named_vehicles.by_id
  local vehicle_names = mod.named_vehicles.by_name
  local old_id = vehicle_names[new_name]
AD.show("old_id", old_id)

  local vehicle

  
  if old_id and old_id ~= v_id then
    vehicle = vehicle_ids[old_id] and vehicle_ids[old_id].entity
    element.style = "invalid_value_textfield"
    AD.writeDebug("Name \"%s\" is already used for %s!",
                    {new_name, AD.argprint(vehicle_ids[old_id].entity) or "nil"})

    element.tooltip = {tooltips.."id_error", vehicle.localised_name, element.text}

  
  
  elseif element.style.name ~= gui.default_textfield_style then
    
    vehicle = vehicle_ids[v_id] and vehicle_ids[v_id].entity
    
    element.style = gui.default_textfield_style
    AD.writeDebug("Reset style of textfield!")

    element.tooltip = {tooltips.."id", vehicle.localised_name, element.text}
  end

  AD.entered_function("leave")
end




  
gui.gui_vehicle_publish = function(state, flags)
  AD.entered_function({state, flags})

  if not state then
    AD.entered_function("leave", "no state")
    return
  end

  local force = (state.force and state.force.valid and state.force) or (state.entity and state.entity.valid and state.entity.force)
  if not (force and force.valid) then
    AD.entered_function("leave", "no valid force")
    return
  end
  state.force = force

  AD.show("force_data", mod.force_data[force.name])

  
  AD.writeDebugNewBlock("Updating vehicle list GUI of players belonging to %s!",
                        {AD.argprint(force)})
  AD_gui_vehicles.publish_vehicle(state, flags)

  AD.entered_function("leave")
end


gui.gui_vehicle_unpublish = function(state, flags)
  AD.entered_function({state, flags})

  AD.assert(state, "table", "vehicle state")
  AD.assert(flags, {"table", "nil"}, "array of flags or nil")

  

  local removing_all_vehicles = flags and flags.removing_all_vehicles
  local keep_camera = flags and flags.keep_camera
  local keep_map = flags and flags.keep_map
  local keep_color = flags and flags.keep_color
  local ignore_GCKI = flags and flags.ignore_GCKI
  local dying = flags and flags.dying

  local pass_on_flags

  
  
  
  AD.writeDebugNewBlock("Ignore GUIs?")
  if removing_all_vehicles then
    AD.writeDebug("Yes: ordered by flag!")
  else
    AD.writeDebug("No!")

    
    AD.writeDebugNewBlock("Removing vehicle from main GUI!")
    AD_gui_vehicles.unpublish_vehicle(state, flags)

    
    AD.writeDebugNewBlock("Remove map view?")
    if keep_map then
      AD.writeDebug("No!")
    else
      AD.writeDebug("Yes!")
      AD_gui_vehicles_map.unpublish_vehicle(state)
    end

    
    AD.writeDebugNewBlock("Remove from camera?")
    if keep_camera then
      AD.writeDebug("No!")
      local data
      pass_on_flags = {dont_update_button = true, dying = dying}
      for p, p_data in pairs (mod.player_data) do
        AD.writeDebugNewBlock("Update %s from camera of player %s?",
                              {AD.argprint(state.entity), p})
        if p_data.show_on_camera and p_data.show_on_camera.id == state.id then
          AD.writeDebug("Yes!")
          data = { player_index = p, vehicle = state.entity}
          
          AD_gui_vehicles_camera.update_camera(data, pass_on_flags)
        else
          AD.writeDebug("No!")
        end
      end

    else
      AD.writeDebug("Yes!")
      AD_gui_vehicles_camera.unpublish_vehicle(state)
    end
  end

  AD.entered_function("leave")
end








gui.swap_vehicle_in_table = function(gui_data)
  AD.entered_function({gui_data})

  AD.assert(gui_data, "table")

  local gui_table = gui_data.gui_table
  AD.assert(gui_table, "LuaGuiElement")
  if (not gui_table.valid) or (gui_table.type ~= "table") then
    AD.arg_err(gui_table, "Gui table")
  end
AD.show("gui_table", gui_table)

  local column_names = gui_data.column_names
  AD.assert(column_names, "table")

  local old_id = gui_data.old_id
  AD.assert(old_id, "number")

  local new_id = gui_data.new_id
  AD.assert(new_id, "number")

  
  local old_name, new_name

for k, v in pairs(gui_table.children) do
AD.show(k, v)
end
  for c, column in pairs(column_names) do
AD.show(c, column)
    old_name = column..old_id
    new_name = column..new_id

AD.show("gui_table["..old_name.."]", gui_table[old_name])
    if gui_table[old_name] and gui_table[old_name].valid then
      AD.writeDebug("Renaming element: \"%s\" --> \"%s\"", {old_name, new_name})
            gui_table[old_name].name = new_name
      else
      AD.writeDebug("Not a valid element!")
    end
  end

  AD.entered_function("leave")
end






gui.swap_vehicle_on_guis = function(old_vehicle_id, new_vehicle)
  AD.entered_function({old_vehicle_id, new_vehicle})

  
  local force, p_data

  
  AD.writeDebug("Updating open GUIs for vehicles belonging to vehicle force.")
  for f_name, f_data in pairs(mod.force_data) do
AD.show(f_name, f_data)
    force = AD.ascertain_force(f_name)

    
    if f_data.vehicles and f_data.vehicles[old_vehicle_id] then
AD.show("f_data.vehicles", f_data.vehicles)
      AD_gui_vehicles.swap_vehicle_on_gui(f_name, old_vehicle_id, new_vehicle)
    end

    AD.writeDebugNewBlock("Updating open GUIs for vehicles on map or camera!")
    for p, player in pairs(force and force.valid and force.players or AD.EMPTY_TAB) do
      AD.writeDebugNewBlock("Checking data of %s!", {AD.argprint(player)})
      p_data = mod.player_data[player.index]

      
      AD.writeDebugNewBlock("Swap vehicles on camera?")
      if p_data.show_on_camera and p_data.show_on_camera.id == old_vehicle_id then
        AD.writeDebug("Yes!")
AD.show("p_data.show_on_camera", p_data.show_on_camera)
        AD_gui_vehicles_camera.swap_vehicle_on_gui(p, old_vehicle_id, new_vehicle)
      else
        AD.writeDebug("No!")
      end

      
      AD.writeDebugNewBlock("Swap vehicles on minimap?")
      if p_data.show_on_map and p_data.show_on_map.id == old_vehicle_id then
        AD.writeDebug("Yes!")
AD.show("p_data.show_on_map", p_data.show_on_map)
        AD_gui_vehicles_map.swap_vehicle_on_gui(p, old_vehicle_id, new_vehicle)
      else
        AD.writeDebug("No!")
      end


    end
  end

  AD.entered_function("leave")
end





gui.initialize_guis = function(force_or_player, flags)
  AD.entered_function({force_or_player, flags})

  AD.assert(flags, {"table", "nil"}, "array of flags or nil")

  
  
    
    

    
      
      
    
  






  
                  
                  
                  
  local players
  do
    local player, force
    if force_or_player then
      player = AD.ascertain_player(force_or_player)
      force = not player and AD.ascertain_force(force_or_player)

      if not (player or force) and type(force_or_player) == "table" and not flags then
        flags = force_or_player
        force_or_player = nil
      end
    end
AD.show("force_or_player", force_or_player)
AD.show("flags", flags)

AD.show("player and player.valid", player and player.valid)
AD.show("force and force.valid and force.players", force and force.valid and force.players)
AD.show("not force_or_player and game.players", not force_or_player and game.players)
    players = (player and player.valid and {player}) or
              (force and force.valid and force.players) or
              (not force_or_player and game.players) or
              AD.arg_err(force_or_player, "player/force specification or nil")
  end

for k, v in pairs(players or AD.EMPTY_TAB) do
AD.show(k, v)
end

  local force_data, p_data

  for p, player in pairs(players) do
    if player and player.valid then
      p_data = mod.player_data and mod.player_data[player.index]
AD.show("p_data", p_data)
      force_data = mod.force_data and mod.force_data[player.force.name]
AD.show("force_data", force_data)
      
      if player.connected and force_data and force_data.show_gui then

        AD.writeDebug("Initializing GUIs of %s!", {AD.argprint(player)})
        
        AD_gui_vehicles.init_gui(player, flags)
        if force_data.vehicles and next(force_data.vehicles) then
          
          AD_gui_vehicles_camera.init_gui(player, flags)
          
          AD_gui_vehicles_map.init_gui(player, flags)
        end

      
      
      else
        AD.writeDebug("Must remove GUIs of %s!", {AD.argprint(player)})
        gui.remove_player_guis(player, flags)
      end
    end
  end

  AD.entered_function({force_or_player}, "leave")
end







  
gui.update_guis = function(state, flags)
  AD.entered_function({state, flags})

  if not state then
    AD.entered_function("leave", "no state")
    return
  end

  if type(state) == "userdata" then
    if state.valid and state.unit_number then
      state = mod.vehicles and mod.vehicles[state.unit_number]
    else
      state = nil
    end
    if not state then
      AD.entered_function("leave", "no vehicle state found")
      return
    end
  end

  AD.assert(state, "table")
  AD.assert(flags, {"table", "nil"})
AD.show("flags", flags)

  
  
  
  
  local keep_gui_visible = flags and flags.keep_gui_visible
  local skip_camera      = flags and flags.skip_camera
  local skip_minimap     = flags and flags.minimap

  local pass_on_flags
  local p_data, v_name

  local force = (state and state.force) or (state and state.entity and state.entity.valid and state.entity.force)
  if not (state and force and force.valid and force.players) then return end

  for p, player in pairs(force.players) do
    
    
    
    
    
    
    if player.valid and player.connected and state then
      p_data = mod.player_data[player.index]
      v_name = state.entity and state.entity.valid and AD.loc_name(state.entity)
AD.show("v_name", v_name)
AD.show("p_data", p_data)
      
      AD.writeDebugNewBlock("Updating GUI for vehicles owned/locked by %s!",
                            {AD.argprint(player)})
      pass_on_flags = {keep_gui_visible = keep_gui_visible}
      AD_gui_vehicles.update_gui(p, state.entity, pass_on_flags)

      
      AD.writeDebugNewBlock("Update camera view?")
      if skip_camera then
        AD.writeDebug("No: forbidden by flag!")
      else
        AD.writeDebug("Yes!")
        if state.id and p_data.show_on_camera and
            p_data.show_on_camera.id == state.id then

          p_data.show_on_camera.name = v_name
        end
        AD.writeDebug("Updating GUI for camera of %s!", {AD.argprint(player)})
        AD_gui_vehicles_camera.update_gui(p)
      end

      
      AD.writeDebugNewBlock("Update minimap?")
AD.show("state.id", state.id)
      if skip_minimap then
        AD.writeDebug("No: forbidden by flag!")
      else
        AD.writeDebug("Yes!")
AD.show("p_data.show_on_map.id", p_data.show_on_map and p_data.show_on_map.id)
        if state.id and p_data.show_on_map and p_data.show_on_map.id == state.id then
          p_data.show_on_map.name = v_name
        end
        AD.writeDebug("Updating GUI for minimap of %s!", {AD.argprint(player)})
        AD_gui_vehicles_map.update_gui(p)
      end

    else
      AD.writeDebug("Nothing to do for %s: %s.", {
        AD.argprint(player),
        (not state and "no vehicle") or
        (player.valid and "player not connected" or "no valid player")})
    end
  end

  AD.entered_function("leave")
end





gui.remove_player_guis = function(player, flags)
  AD.entered_function({player, flags})

  player = AD.ascertain_player(player)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end
  local p_data = mod.player_data and mod.player_data[player.index] or {}
AD.show("p_data", p_data)

  AD.assert(flags, {"table", "nil"}, "array of flags or nil")
  local keep_show_on_camera = flags and flags.keep_show_on_camera
  local keep_show_on_map = flags and flags.keep_show_on_map

  
  if p_data.show_on_camera and not keep_show_on_camera then
    p_data.show_on_camera = nil
    AD.writeDebug("Removed show_on_camera for %s!", {AD.argprint(player)})
  end

  
  if p_data.show_on_map and not keep_show_on_map then
    p_data.show_on_map = nil
    AD.writeDebug("Removed show_on_map for %s!", {AD.argprint(player)})
  end

  
  AD.writeDebug("Trying to remove main GUI of %s!", {AD.argprint(player)})
  AD_gui_vehicles.remove_gui(player)

  AD.writeDebug("Trying to remove minimap of %s!", {AD.argprint(player)})
  AD_gui_vehicles_map.remove_gui(player, flags)

  AD.writeDebug("Trying to remove camera of %s!", {AD.argprint(player)})
  AD_gui_vehicles_camera.remove_gui(player, flags)

  AD.entered_function("leave")
end





gui.remove_guis = function(force)
  AD.entered_function({force})

  force = AD.ascertain_force(force)
  if not (force and force.valid) then
    AD.arg_err(force, "force specification")
  end
  local f_data = mod.force_data[force.name] or {}
AD.show("f_data", f_data)

  
  
  local passon_flags = {removing_all_vehicles = true}
  for v, vehicle in pairs(f_data.vehicles or AD.EMPTY_TAB) do
    AD.writeDebug("Must remove %s from GUIs!", {AD.argprint(vehicle)})
    gui.gui_vehicle_unpublish(mod.vehicles[v], passon_flags)
  end

  
  if f_data.vehicles then
    f_data.vehicles = nil
    AD.writeDebug("Removed vehicle list of %s!", {AD.argprint(force)})
  end

  
  for p, player in pairs(force.players) do
    AD.writeDebug("Trying to remove GUIs of %s!", {AD.argprint(player)})
    gui.remove_player_guis(player)
  end

  AD.entered_function("leave")
end





gui.hide_guis = function(force_or_player)
  AD.entered_function({force_or_player})

  local players
  do
    local player = AD.ascertain_player(force_or_player)
    local force = AD.ascertain_force(force_or_player)
    players = (player and {[player.index] = player}) or
              (force and force.players) or
              game.players
  end
  local p_data

  for p, player in pairs(players) do
    p_data = player.valid and mod.player_data[p]

    if p_data then
      
      AD.writeDebug("Hiding toggle button and main GUI of %s!",
                    {AD.argprint(player)})
      AD_gui_vehicles.hide_guis(player)

      
AD.show("p_data.show_on_camera", p_data.show_on_camera)
      if p_data.show_on_camera then
        AD.writeDebug("Hiding GUI for camera of %s!", {AD.argprint(player)})
        AD_gui_vehicles_camera.hide_guis(player)
      end

      
AD.show("p_data.show_on_map", p_data.show_on_map)
      if p_data.show_on_map then
        AD.writeDebug("Hiding GUI for minimap of %s!", {AD.argprint(player)})
        AD_gui_vehicles_map.hide_guis(player)
      end
    end
  end

  AD.entered_function("leave")
end





gui.unhide_guis = function(force_or_player)
  AD.entered_function({force_or_player})

  local players
  do
    local player = AD.ascertain_player(force_or_player)
    local force = AD.ascertain_force(force_or_player)
    players = (player and {[player.index] = player}) or
              (force and force.players) or
              game.players
  end
  local p_data

  for p, player in pairs(players) do
    p_data = player.valid and mod.player_data[p]

    if p_data then
      
      AD.writeDebug("Unhiding toggle button and main GUI of %s!",
                    {AD.argprint(player)})
      AD_gui_vehicles.unhide_guis(player)

      
AD.show("p_data.show_on_camera", p_data.show_on_camera)
      if p_data.show_on_camera then
        AD.writeDebug("Unhiding GUI for camera of %s!", {AD.argprint(player)})
        AD_gui_vehicles_camera.unhide_guis(player)
      end

      
AD.show("p_data.show_on_map", p_data.show_on_map)
      if p_data.show_on_map then
        AD.writeDebug("Unhiding GUI for minimap of %s!", {AD.argprint(player)})
        AD_gui_vehicles_map.unhide_guis(player)
      end
    end
  end

  AD.entered_function("leave")
end




gui.on_gui_click = function(event)
  AD.entered_function({event})

  local element = event.element.name
  
  if (event.element.tags and event.element.tags.is_global_tab) or AD.prefixed(element, AD.gui_vehicles_prefix) or AD.prefixed(element, "AD_tab_") then
    AD.writeDebug("Vehicle list / settings tab!")
    AD_gui_vehicles.on_gui_click(event)

  
  elseif AD.prefixed(element, AD.gui_vehicles_camera_prefix) then
    AD.writeDebug("Camera GUI!")
    AD_gui_vehicles_camera.on_gui_click(event)

  
  elseif AD.prefixed(element, AD.gui_vehicles_map_prefix) then
    AD.writeDebug("Map GUI!")
    AD_gui_vehicles_map.on_gui_click(event)

  
  else
    AD.writeDebug("Nothing to do for %s!", AD.argprint(element))

  end

  AD.entered_function("leave")
end





gui.on_gui_switch_state_changed = function(event)
  AD.entered_function({event})

  if AD.prefixed(event.element.name, AD.gui_vehicles_prefix) then
    AD_gui_vehicles.on_gui_switch_state_changed(event)
  end

  AD.entered_function("leave")
end







gui.on_gui_opened = function(event)
  AD.entered_function({event})

  local element = event.element
AD.show("element", element)

  if not AD.prefixed(element.name, AD.gui_prefix) then
    
    local reason = string.format("Nothing to do for %s!",
                                  AD.argprint(element) or "nil")
    AD.entered_event(event, "leave", reason)
    return
  end




  AD.entered_function(event, "leave")
end






gui.on_gui_closed = function(event)
  AD.entered_function({event})

  local element = event.element
AD.show("element", element)
  if not (element and element.valid and
                      AD.prefixed(element.name, AD.gui_prefix)) then
    
    local reason = string.format("Nothing to do for %s!", AD.argprint(gui or "nil"))
    AD.entered_event(event, "leave", reason)
    return
  end

AD.show("AD_gui_names.vehicles.frames.main", AD_gui_names.vehicles.frames.main)
AD.show("gui.name == AD_gui_names.vehicles.frames.main", element.name == AD_gui_names.vehicles.frames.main)
  
  if element.name == AD_gui_names.vehicles.frames.main then
    AD.writeDebug("Our GUI has been closed!")
    AD_gui_vehicles.close_gui(event.player_index, element)
  end

  AD.entered_function(event, "leave")
end




AD.entered_file("leave")

return gui
