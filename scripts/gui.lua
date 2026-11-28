














mod_gui = require("mod-gui")

local gui = {}
gui.vehicles_id_pattern = "^.+_(%d+)"

gui.highlighted_textfield_style = "AD_highlighted_value_textfield"
gui.default_textfield_style     = "AD_stretchable_textfield"

local tooltips = "AD-gui_vehicle-list-tooltips."










gui.get_element_value = function(element)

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

  
  if (type(element) ~= "userdata" or element.object_name ~= "LuaGuiElement") and
      flags == nil then
    flags, element = element, nil
  end

  return element, flags
end




gui.set_element_tags = function(element, tag_or_tags, value)

  local tags = element.tags or {}
  
  if type(tag_or_tags) == "string" then
    tags[tag_or_tags] = value
  
  else
    for k, v in pairs(tag_or_tags) do
      tags[k] = v
    end
  end

  element.tags = tags

end




gui.make_flow = function(flow_data)

  if type(flow_data) ~= "table" then
    return
  end

  
  local ret = flow_data.parent.add({
    type = "flow",
    name = flow_data.name,
    direction = flow_data.direction or "vertical",
    visible = true,
  })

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
  end

  
  
    
      
      
      
    
    
    
    
    
  
  if flow_data.dragspace then
    dragspace = ret.add({
      type = "empty-widget",
      name = "dragspace",
      
      style = "draggable_space",
    })
    dragspace.drag_target = flow_data.parent
    dragspace.style.horizontally_stretchable = true
    dragspace.style.vertically_stretchable = true

  elseif flow_data.filler then
    filler = ret.add({
      type = "empty-widget",
      name = "filler",
      
      style = "empty_widget",
    })
    filler.style.horizontally_stretchable = true
    filler.style.vertically_stretchable = true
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
      gui.set_element_tags(toggle_button, "state", flow_data.initial_state)
    end

  end

  return ret
end






  

  
  

  
    
    
  




  

  
  
  

  
    
    
    
  




  

  
  
  

  
    
    
    
  






gui.check_vehicle_name = function(event_data)

  local element = event_data.element
  
  local v_id = AD.number_from_string(element.name, gui.vehicles_id_pattern)

  
  
  local new_name = AD_string.trim_chars(element.text, "\'\"%s")

  local vehicle_names = mod.named_vehicles.by_name
  local old_id = vehicle_names[new_name]

  local vehicles = mod.named_vehicles.by_id
  local vehicle = vehicles and vehicles[v_id] and vehicles[v_id].entity

  
  if old_id and old_id ~= v_id then
    element.style = "invalid_value_textfield"

    element.tooltip = {
      tooltips.."id_error",
      vehicle and vehicle.localised_name,
      element.text
    }

  
  
    
  elseif element.style.name ~= gui.highlighted_textfield_style then
    element.style = gui.highlighted_textfield_style
    element.tooltip = (new_name == "") and
                      {tooltips.."id_removed"} or {tooltips.."id_apply"}

  
  else
    element.tooltip = (new_name == "") and
                        {tooltips.."id_removed"} or
                        {tooltips.."id_apply"}

  
  
    


    
    

  
  
    


    
  end

end




gui.edit_vehicle_name = function(event_data)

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

      
      AD_vehicle.remove_vehicle_name(v_id, script.mod_name)

    
    elseif vehicle_names[new_name] and vehicle_names[new_name] ~= v_id then
      local old_id = vehicle_names[new_name]

      element.text = vehicle_ids[v_id] and AD.enquote(vehicle_ids[v_id].name) or
                                            tostring(v_id)

    
    else
      update_minimap_and_camera = true

      local args = {player = player, vehicle = vehicle, new_name = new_name}
      AD_vehicle.edit_vehicle_name(args, script.mod_name)
    end

    if update_minimap_and_camera then
      local name = AD.loc_name(vehicle)
      
      if p_data.show_on_map and p_data.show_on_map.id == v_id then
        p_data.show_on_map.name = name

        AD_gui_vehicles_map.update_gui(player)
      end

      
      if p_data.show_on_camera and p_data.show_on_camera.id == v_id then
        p_data.show_on_camera.name = name

        AD_gui_vehicles_camera.update_gui(player)
      end
    end

    
    
    element.style = gui.default_textfield_style
    element.tooltip = {tooltips.."id", vehicle.localised_name, element.text}

    gui.update_guis(state)
  end

end




gui.check_vehicle_names_confirmed = function(event_data)

  local element = event_data.element
  local v_id = AD.number_from_string(element.name, gui.vehicles_id_pattern)

  
  
  local new_name = AD_string.trim_chars(element.text, "\'\"%s")

  local vehicle_ids = mod.named_vehicles.by_id
  local vehicle_names = mod.named_vehicles.by_name
  local old_id = vehicle_names[new_name]

  local vehicle

  
  if old_id and old_id ~= v_id then
    vehicle = vehicle_ids[old_id] and vehicle_ids[old_id].entity
    element.style = "invalid_value_textfield"

    element.tooltip = {tooltips.."id_error", vehicle.localised_name, element.text}

  
  
  elseif element.style.name ~= gui.default_textfield_style then
    
    vehicle = vehicle_ids[v_id] and vehicle_ids[v_id].entity
    
    element.style = gui.default_textfield_style

    element.tooltip = {tooltips.."id", vehicle.localised_name, element.text}
  end

end



  
gui.gui_vehicle_publish = function(state, flags)

  if not state then
    return
  end

  local force = (state.force and state.force.valid and state.force) or (state.entity and state.entity.valid and state.entity.force)
  if not (force and force.valid) then
    return
  end
  state.force = force

  
  AD_gui_vehicles.publish_vehicle(state, flags)

end

gui.gui_vehicle_unpublish = function(state, flags)

  

  local removing_all_vehicles = flags and flags.removing_all_vehicles
  local keep_camera = flags and flags.keep_camera
  local keep_map = flags and flags.keep_map
  local keep_color = flags and flags.keep_color
  local ignore_GCKI = flags and flags.ignore_GCKI
  local dying = flags and flags.dying

  local pass_on_flags

  
  
  
  if not (removing_all_vehicles) then

    
    AD_gui_vehicles.unpublish_vehicle(state, flags)

    
    if not (keep_map) then
      AD_gui_vehicles_map.unpublish_vehicle(state)
    end

    
    if keep_camera then
      local data
      pass_on_flags = {dont_update_button = true, dying = dying}
      for p, p_data in pairs (mod.player_data) do
        if p_data.show_on_camera and p_data.show_on_camera.id == state.id then
          data = { player_index = p, vehicle = state.entity}
          
          AD_gui_vehicles_camera.update_camera(data, pass_on_flags)
end
      end

    else
      AD_gui_vehicles_camera.unpublish_vehicle(state)
    end
  end

end






gui.swap_vehicle_in_table = function(gui_data)

  local gui_table = gui_data.gui_table

  local column_names = gui_data.column_names

  local old_id = gui_data.old_id

  local new_id = gui_data.new_id

  
  local old_name, new_name

for k, v in pairs(gui_table.children) do
end
  for c, column in pairs(column_names) do
    old_name = column..old_id
    new_name = column..new_id

    if gui_table[old_name] and gui_table[old_name].valid then
            gui_table[old_name].name = new_name
end
  end

end





gui.swap_vehicle_on_guis = function(old_vehicle_id, new_vehicle)

  
  local force, p_data

  
  for f_name, f_data in pairs(mod.force_data) do
    force = AD.ascertain_force(f_name)

    
    if f_data.vehicles and f_data.vehicles[old_vehicle_id] then
      AD_gui_vehicles.swap_vehicle_on_gui(f_name, old_vehicle_id, new_vehicle)
    end

    for p, player in pairs(force and force.valid and force.players or AD.EMPTY_TAB) do
      p_data = mod.player_data[player.index]

      
      if p_data.show_on_camera and p_data.show_on_camera.id == old_vehicle_id then
        AD_gui_vehicles_camera.swap_vehicle_on_gui(p, old_vehicle_id, new_vehicle)
end

      
      if p_data.show_on_map and p_data.show_on_map.id == old_vehicle_id then
        AD_gui_vehicles_map.swap_vehicle_on_gui(p, old_vehicle_id, new_vehicle)
end

    end
  end

end





gui.initialize_guis = function(force_or_player, flags)

  
  
    
    

    
      
      
    
  






  
                  
                  
                  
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

    players = (player and player.valid and {player}) or
              (force and force.valid and force.players) or
              (not force_or_player and game.players)
  end

  local force_data, p_data

  for p, player in pairs(players) do
    if player and player.valid then
      p_data = mod.player_data and mod.player_data[player.index]
      force_data = mod.force_data and mod.force_data[player.force.name]
      
      if player.connected and force_data and force_data.show_gui then

        
        AD_gui_vehicles.init_gui(player, flags)
        if force_data.vehicles and next(force_data.vehicles) then
          
          AD_gui_vehicles_camera.init_gui(player, flags)
          
          AD_gui_vehicles_map.init_gui(player, flags)
        end

      
      
      else
        gui.remove_player_guis(player, flags)
      end
    end
  end

end





  
gui.update_guis = function(state, flags)

  if not state then
    return
  end

  if type(state) == "userdata" then
    if state.valid and state.unit_number then
      state = mod.vehicles and mod.vehicles[state.unit_number]
    else
      state = nil
    end
    if not state then
      return
    end
  end

  
  
  
  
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
      
      pass_on_flags = {keep_gui_visible = keep_gui_visible}
      AD_gui_vehicles.update_gui(p, state.entity, pass_on_flags)

      
      if not (skip_camera) then
        if state.id and p_data.show_on_camera and
            p_data.show_on_camera.id == state.id then

          p_data.show_on_camera.name = v_name
        end
        AD_gui_vehicles_camera.update_gui(p)
      end

      
      if not (skip_minimap) then
        if state.id and p_data.show_on_map and p_data.show_on_map.id == state.id then
          p_data.show_on_map.name = v_name
        end
        AD_gui_vehicles_map.update_gui(p)
      end

end
  end

end




gui.remove_player_guis = function(player, flags)

  player = AD.ascertain_player(player)
  local p_data = mod.player_data and mod.player_data[player.index] or {}

  local keep_show_on_camera = flags and flags.keep_show_on_camera
  local keep_show_on_map = flags and flags.keep_show_on_map

  
  if p_data.show_on_camera and not keep_show_on_camera then
    p_data.show_on_camera = nil
  end

  
  if p_data.show_on_map and not keep_show_on_map then
    p_data.show_on_map = nil
  end

  
  AD_gui_vehicles.remove_gui(player)

  AD_gui_vehicles_map.remove_gui(player, flags)

  AD_gui_vehicles_camera.remove_gui(player, flags)

end




gui.remove_guis = function(force)

  force = AD.ascertain_force(force)
  local f_data = mod.force_data[force.name] or {}

  
  
  local passon_flags = {removing_all_vehicles = true}
  for v, vehicle in pairs(f_data.vehicles or AD.EMPTY_TAB) do
    gui.gui_vehicle_unpublish(mod.vehicles[v], passon_flags)
  end

  
  if f_data.vehicles then
    f_data.vehicles = nil
  end

  
  for p, player in pairs(force.players) do
    gui.remove_player_guis(player)
  end

end




gui.hide_guis = function(force_or_player)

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
      
      AD_gui_vehicles.hide_guis(player)

      
      if p_data.show_on_camera then
        AD_gui_vehicles_camera.hide_guis(player)
      end

      
      if p_data.show_on_map then
        AD_gui_vehicles_map.hide_guis(player)
      end
    end
  end

end




gui.unhide_guis = function(force_or_player)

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
      
      AD_gui_vehicles.unhide_guis(player)

      
      if p_data.show_on_camera then
        AD_gui_vehicles_camera.unhide_guis(player)
      end

      
      if p_data.show_on_map then
        AD_gui_vehicles_map.unhide_guis(player)
      end
    end
  end

end




gui.on_gui_click = function(event)

  local element = event.element.name
  
  if (event.element.tags and event.element.tags.is_global_tab) or AD.prefixed(element, AD.gui_vehicles_prefix) or AD.prefixed(element, "AD_tab_") then
    AD_gui_vehicles.on_gui_click(event)

  
  elseif AD.prefixed(element, AD.gui_vehicles_camera_prefix) then
    AD_gui_vehicles_camera.on_gui_click(event)

  
  elseif AD.prefixed(element, AD.gui_vehicles_map_prefix) then
    AD_gui_vehicles_map.on_gui_click(event)

  
end

end




gui.on_gui_switch_state_changed = function(event)

  if AD.prefixed(event.element.name, AD.gui_vehicles_prefix) then
    AD_gui_vehicles.on_gui_switch_state_changed(event)
  end

end





gui.on_gui_opened = function(event)

  local element = event.element

  if not AD.prefixed(element.name, AD.gui_prefix) then
    return
  end

end




gui.on_gui_closed = function(event)

  local element = event.element
  if not (element and element.valid and
                      AD.prefixed(element.name, AD.gui_prefix)) then
    return
  end

  
  if element.name == AD_gui_names.vehicles.frames.main then
    AD_gui_vehicles.close_gui(event.player_index, element)
  end

end



return gui
