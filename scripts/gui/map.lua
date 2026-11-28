



local pv_mapview = {}






local gui_names = AD_gui_names.vehicles_mapview







local function create_gui(player)

  player = AD.ascertain_player(player)

  

  
  local gui = player.gui.screen
  
  if gui[gui_names.frames.main] and gui[gui_names.frames.main].valid then
    gui = gui[gui_names.frames.main]
  else
    gui = gui.add({
    
      type = "frame",
      name = gui_names.frames.main,
      direction = "vertical",
      
      visible = false,
    })
    

    
    
    
    gui.auto_center = true
    
  end
  

  
  local header = gui["header"]
  if not (header and header.valid) then
    header = AD_gui.make_flow({
      parent = gui,
      name = "header",
      caption = {"AD-GUI.gui-title", {"mod-name.autodrive"}, ""},
      direction = "horizontal",
      vertically_stretchable = true,
      dragspace = true,
      close_button_name = gui_names.buttons.main_frame_close,
    })
  end

  
  
  local content_header = gui[gui_names.flows.vehicle_name]
  if not (content_header and content_header.valid) then
    content_header = AD_gui.make_flow({
      parent = gui,
      name = gui_names.flows.vehicle_name,
      caption = "",
      direction = "horizontal",
    })
  end

  
  local inner_frame = gui["inner-frame"]
  if not (inner_frame and inner_frame.valid) then
    inner_frame = gui.add({
      type = "frame",
      name = "inner-frame",
      direction = "vertical",
      visible = true,
      style = "AD_inner_frame",
    })
  end

  return gui
end


local function get_gui(player, flags)

  player = AD.ascertain_player(player)

  local dont_create = flags and flags.dont_create

  local gui = player.gui.screen[gui_names.frames.main]
  if not (gui and gui.valid or dont_create) then
    gui = create_gui(player)
  end

  return gui
end


local function get_inner_header(player, element, flags)

  player = AD.ascertain_player(player)

  element, flags = AD_gui.swap_args(element, flags)

  local dont_create = flags and flags.dont_create

  local gui = (element and element.valid and element.type == "frame") and
              element or get_gui(player, flags)
  local inner_header = gui and gui.valid and gui[gui_names.flows.vehicle_name]

  if not (inner_header and inner_header.valid or dont_create) then
    gui = create_gui(player)
  end

  return gui and gui.valid and gui[gui_names.flows.vehicle_name]
end


local function get_content_flow(player, element, flags)

  player = AD.ascertain_player(player)

  element, flags = AD_gui.swap_args(element, flags)

  local dont_create = flags and flags.dont_create

  
  local gui = (element and element.valid and element.name == gui_names.frames.main) and
                element or get_gui(player, flags)
  local inner_frame = gui and gui.valid and gui["inner-frame"]

  if not (inner_frame and inner_frame.valid or dont_create) then
    gui = create_gui(player)
  end

  return gui and gui.valid and gui["inner-frame"] or nil
end




local function create_map(player, element, flags)

  player = AD.ascertain_player(player)

  element, flags = AD_gui.swap_args(element, flags)

  local dont_create = flags and flags.dont_create

  local container = element and element.valid and
                      element.name == gui_names.flows.map_container and element or
                      get_content_flow(player, flags)
  local map_name = gui_names.maps.minimap

  local minimap
  if container and container.valid then
    minimap = container[map_name]
    if not (minimap and minimap.valid or dont_create) then
      minimap = container.add({
        type = "minimap",
        name = map_name,
        visible = true,
        chart_player_index = player.index,
        position = player.position,
        surface_index = player.surface.index,
        zoom = AD.ZOOM_DEFAULT,
        tooltip = {"AD-GUI-tooltips.minimap-or-camera", AD.ZOOM_DEFAULT},
      })
    end
  end

  if minimap and minimap.valid then
    local style = minimap.style
    local scale = 1.5
    style.minimal_width = 256 * scale
    style.minimal_height = 256 * scale
    style.maximal_width = style.minimal_width * 2
    style.maximal_height = style.minimal_height * 2
    style.natural_width = style.minimal_width
    style.natural_height = style.minimal_height
  end

  return minimap
end


local function get_map(player, element, flags)

  player = AD.ascertain_player(player)

  element, flags = AD_gui.swap_args(element, flags)

  local dont_create = flags and flags.dont_create

  
  local gui, map_container, map

  
  
  if element and element.valid then
    gui = (element.type == "frame") and element or nil
    map_container = (element.type == "flow" and element) or
                    get_content_flow(player, gui, flags)
  
  else
    map_container = get_content_flow(player, flags)
  end

  map = map_container and map_container.valid and
                          map_container[gui_names.maps.minimap]

  if not (map and map.valid) and not dont_create then
    map = create_map(player, map_container)
  end

  return map
end











pv_mapview.init_gui = function(player, flags)

  
  player = AD.ascertain_player(player)

  local force_rebuild = flags and flags.force_rebuild

  local keep_show_on_map = flags and flags.keep_show_on_map

  local p_data = mod.player_data[player.index]

  

  if force_rebuild then
    local gui = get_gui(player, {dont_create = true})
    if gui and gui.valid then
      gui.destroy()
    end
  end

  
  pv_mapview.update_gui(player, flags)

end





pv_mapview.remove_gui = function(player, flags)

  
  player = AD.ascertain_player(player)

  local keep_show_on_map = flags and flags.keep_show_on_map

  local p_data = mod.player_data and mod.player_data[player.index] or {}
  if p_data.show_on_map and not keep_show_on_map then
    p_data.show_on_map = nil
  end

  
  local gui = get_gui(player, {dont_create = true})
  if gui and gui.valid then
    gui.destroy()
  end

end





pv_mapview.update_gui = function(player, flags)

  
  player = AD.ascertain_player(player)

  local keep_show_on_map = flags and flags.keep_show_on_map

  

  local p_data = mod.player_data[player.index]
  local v_data = p_data.show_on_map

  
  if not v_data then
    pv_mapview.close_gui(player)

  
  elseif v_data.entity and v_data.entity.valid then
    local vehicle = v_data.entity

    
    if not mod.vehicles[vehicle.unit_number] then
      pv_mapview.close_gui(player)

    
    elseif vehicle.force ~= player.force then
      pv_mapview.close_gui(player, {keep_show_on_map = keep_show_on_map})
    
    else
      pv_mapview.update_map({player_index = player.index, vehicle = vehicle})

    end

  
  elseif v_data.id and not mod.vehicles[v_data.id] then
    pv_mapview.close_gui(player)
  end

end




pv_mapview.update_map = function(event_data, flags)

  
  local player = AD.ascertain_player(event_data.player_index)
  local p_data = mod.player_data[player.index]

  local sync_with_button = flags and flags.sync_with_button
  local dont_update_button = flags and flags.dont_update_button

  
  local element = event_data.element

  local vehicle = event_data.vehicle

  local v_id
  
  
  if vehicle and vehicle.valid then
    if not element then
      local vehicle_list = AD_gui_vehicles.get_gui_table(player)
      v_id = vehicle.unit_number
      element = vehicle_list[AD_gui_names.vehicles.table_columns.mapview..v_id]
    end

  
  
  
  elseif element and element.valid then
    local e_name
    e_name, v_id = element.name:match("^(.+_)(%d+)$")
    v_id = tonumber(v_id)

    vehicle = v_id and mod.vehicles[v_id] and mod.vehicles[v_id].entity

    if e_name ~= AD_gui_names.vehicles.table_columns.mapview then
      local tab = element.parent
      element = tab[AD_gui_names.vehicles.table_columns.mapview..v_id]
    end
  end

  local gui = get_gui(player)

  
  
  if sync_with_button then
    v_id = v_id or (vehicle and vehicle.valid and vehicle.unit_number)

    local button = element
    
    if v_id and not (button and button.valid) then
      local tab = AD_gui_vehicles.get_gui_table(player)
      button = tab[AD_gui_names.vehicles.table_columns.mapview..v_id]
    end

    if button and button.valid then
      local tags = button.tags or {}
      tags.state = p_data.show_on_map and p_data.show_on_map.id == v_id and
                    'on' or 'off'
      button.tags = tags

      if not dont_update_button then
        AD_gui_vehicles.update_vehicle_entry(player, mod.vehicles[v_id])
      end
    end
  end

  local button_is_on = element and element.valid and
                        (AD_gui.get_element_value(element) == "on")
  local success

  
  if button_is_on then
    local map = get_map(player, gui)

    if vehicle and vehicle.valid then
      success = true
      
      p_data.show_on_map = {
        entity          = vehicle,
        id              = vehicle.unit_number,
        name            = AD.loc_name(vehicle),
        position        = vehicle.position,
        surface_index   = vehicle.surface.index,
      }

      
      map.surface_index = vehicle.surface.index
      map.entity = vehicle
      map.position = vehicle.position

      local header = gui.header
      header.title.caption = {
        "AD-GUI.gui-title",
        {"mod-name.autodrive"},
        {"AD-GUI.gui-title-vehicles-map", vehicle.surface.name},
      }

      local inner_header = get_inner_header(player)
      inner_header.title.caption = AD.loc_name(vehicle)

      gui.visible = true
      gui.bring_to_front()
    end
  end

  if not success then
    pv_mapview.close_gui(player)
    p_data.show_on_map = nil
  end

  
  if gui and gui.valid and gui.visible ~= button_is_on then
    gui.visible = button_is_on
  end

end




pv_mapview.close_gui = function(player, flags)

  
  player = AD.ascertain_player(player)

  local keep_show_on_map = flags and flags.keep_show_on_map
  local p_data = mod.player_data[player.index]
  local gui = get_gui(player, {dont_create = true})

  if not (gui and gui.valid) then
    return
  end

  
  local map = get_map(player, gui, {dont_create = true})
  if map and map.valid then
    map.destroy()
  end

  
  gui.visible = false

  
  if p_data.show_on_map and not keep_show_on_map then
    
    local v_id = p_data.show_on_map.id
    p_data.show_on_map = nil

    
    local state = mod.vehicles[v_id]
    if state then
      local pass_on_flags = {dont_create = true}
      local vehicle_list = AD_gui_vehicles.get_gui_table(player, pass_on_flags)
      local button = vehicle_list and vehicle_list.valid and
                      vehicle_list[AD_gui_names.vehicles.table_columns.mapview..v_id]
      if button and button.valid then
        AD_gui.set_element_tags(button, "state", 'off')

        AD_gui_vehicles.update_vehicle_entry(player, state)
      end
    end
  end

end




pv_mapview.hide_guis = function(force_or_player)

  
                  
                  
  local players
  do
    local player = AD.ascertain_player(force_or_player)
    local force = AD.ascertain_force(force_or_player)
    players = (player and {[player.index] = player}) or
              (force and force.players) or
              game.players
  end

  local gui, p_data

  for p, player in pairs(players) do
    if player.valid then
      p_data = mod.player_data[p]
      if p_data and p_data.show_on_map then
        gui = get_gui(player, {dont_create = true})
        if gui and gui.valid and gui.visible then
          gui.visible = false
        end
      end
    end
  end

end




pv_mapview.unhide_guis = function(force_or_player)

  
                  
                  
  local players
  do
    local player = AD.ascertain_player(force_or_player)
    local force = AD.ascertain_force(force_or_player)
    players = (player and {[player.index] = player}) or
              (force and force.players) or
              game.players
  end

  local gui, p_data

  for p, player in pairs(players) do
    if player.valid then
      p_data = mod.player_data[p]
      if p_data and p_data.show_on_map then
        gui = get_gui(player, {dont_create = true})
        if gui and gui.valid and not gui.visible then
          gui.visible = true
        end
      end
    end
  end

end




pv_mapview.unpublish_vehicle = function(state)

  if state.force and state.force.valid then
    
    
    local map, p_data

    for p, player in pairs(state.force.players) do
      if player.valid and player.connected then
        p_data = mod.player_data[player.index]
        if p_data.show_on_map and p_data.show_on_map.id == state.id then
          map = get_map(player, {dont_create = true})
          if map and map.valid then
            pv_mapview.close_gui(player)
end
end
end
    end
  end

end






pv_mapview.swap_vehicle_on_gui = function(force, old_id, new_vehicle)

  force = AD.ascertain_force(force)

  local new_id = new_vehicle.unit_number
  local p_data, map, inner_header

  for p, player in pairs(force.players) do

    p_data = mod.player_data[player.index]
    if p_data and p_data.show_on_map then

      
      
      
      map = get_map(player)

      if map and map.valid then
        map.entity = new_vehicle
        map.position = new_vehicle.position
end

      inner_header = get_inner_header(player)

      if inner_header and inner_header.valid then
        inner_header.title.caption = AD.loc_name(new_vehicle)
end

      
      
      
      p_data.show_on_map.entity = new_vehicle
      
      p_data.show_on_map.id = new_id
      p_data.show_on_map.name = AD.loc_name(new_vehicle)
      p_data.show_on_map.position = new_vehicle.position
      p_data.show_on_map.surface_index = new_vehicle.surface.index

end
  end

end






pv_mapview.on_gui_click = function(event)

  local element = event.element

  if not AD.prefixed(element.name, AD.gui_vehicles_map_prefix) then
    return
  end

  
  local player = AD.ascertain_player(event.player_index)

  
  
  if element.name == gui_names.buttons.main_frame_close then
    pv_mapview.close_gui(player)
    AD_events.helper.need_gui_events()

  
  elseif element.name == gui_names.maps.minimap then
    AD_gui_vehicles.zoom_minimap_camera(event)

  
end

end


return pv_mapview
