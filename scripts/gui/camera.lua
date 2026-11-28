



local pv_camera = {}






local gui_names = AD_gui_names.vehicles_camera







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
    inner_header = gui[gui_names.flows.vehicle_name]
  end

  return inner_header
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




local function get_camera(player, element, flags)

  player = AD.ascertain_player(player)

  element, flags = AD_gui.swap_args(element, flags,
                    (not element or element.object_name ~= "LuaGuiElement") and
                      not flags)

  
  local gui, container
  if element and element.valid then
    gui = (element.type == "frame") and element
    container = (element.type == "flow") and element or
                                              get_content_flow(player, gui, flags)
  else
    container = get_content_flow(player, flags)
  end

  
  local dont_create = flags and flags.dont_create

  local cam_name = gui_names.cameras.camera

  local camera
  if container and container.valid then
    camera = container[cam_name]
    if not (camera and camera.valid or dont_create) then
      camera = container.add({
        type = "camera",
        name = cam_name,
        visible = true,
        chart_player_index = player.index,
        position = player.position,
        surface_index = player.surface.index,
        zoom = AD.ZOOM_DEFAULT,
        tooltip = {"AD-GUI-tooltips.minimap-or-camera", AD.ZOOM_DEFAULT},
      })
    end
  end

  if camera and camera.valid then
    local style = camera.style
    local scale = 1.5
    style.minimal_width = 256 * scale
    style.minimal_height = 256 * scale
    style.maximal_width = style.minimal_width * 2
    style.maximal_height = style.minimal_height * 2
    style.natural_width = style.minimal_width
    style.natural_height = style.minimal_height
  end

  return camera
end











pv_camera.init_gui = function(player, flags)

  
  player = AD.ascertain_player(player)

  local force_rebuild = flags and flags.force_rebuild

  local keep_show_on_camera = flags and flags.keep_show_on_camera

  local p_data = mod.player_data[player.index]

  

  if force_rebuild then
    local gui = player.gui.screen[gui_names.frames.main]
    if gui and gui.valid then
      gui.destroy()
    end
  end

  
  pv_camera.update_gui(player, flags)

end





pv_camera.remove_gui = function(player, flags)

  
  player = AD.ascertain_player(player)

  local keep_show_on_camera = flags and flags.keep_show_on_camera

  local p_data = mod.player_data and mod.player_data[player.index] or {}
  if p_data.show_on_camera and not keep_show_on_camera then
    p_data.show_on_camera = nil
  end

  
  local gui = get_gui(player, {dont_create = true})
  if gui and gui.valid then
    gui.destroy()
  end

end





pv_camera.update_gui = function(player, flags)

  
  player = AD.ascertain_player(player)

  local keep_show_on_camera = flags and flags.keep_show_on_camera

  local p_data = mod.player_data[player.index]
  local v_data = p_data.show_on_camera

  
  if not v_data then
    pv_camera.close_gui(player)

  
  elseif v_data.entity and v_data.entity.valid then
    local vehicle = v_data.entity

    
    if vehicle.force ~= player.force then
      
      pv_camera.close_gui(player, {keep_show_on_camera = keep_show_on_camera})

    
    elseif v_data.id and not mod.vehicles[v_data.id] then
      pv_camera.close_gui(player)

    
    else
      pv_camera.update_camera({player_index = player.index, vehicle = vehicle})
    end
  end

end










pv_camera.update_camera = function(event_data, flags)

  
  local player = AD.ascertain_player(event_data.player_index)

  
  local sync_with_button = flags and flags.sync_with_button
  local dont_update_button = flags and flags.dont_update_button
  local dying = flags and flags.dying

  local gui = get_gui(player)
  local p_data = mod.player_data[player.index]
  local v_id

  
  local element = event_data.element
  
  
  
  if element and element.valid then
    local e_name
    e_name, v_id = element.name:match("^(.-)(%d+)$")
    v_id = tonumber(v_id)

    if e_name ~= AD_gui_names.vehicles.table_columns.camera then
      local tab = element.parent
      element = tab[AD_gui_names.vehicles.table_columns.camera..v_id]
    end
  end

  
  local vehicle = event_data.vehicle

  
  local show_camera, entity, position, surface, v_name

  
  if element then

    v_id        = v_id or
                  AD.number_from_string(element.name, AD_gui.vehicles_id_pattern)
    show_camera = AD_gui.get_element_value(element) == 'on'
    entity      = v_id and mod.vehicles[v_id] and mod.vehicles[v_id].entity
    position    = entity and entity.valid and entity.position
    surface     = entity and entity.valid and entity.surface
    v_name      = AD.loc_name(entity)

  
  elseif vehicle then
    entity      = vehicle
    show_camera = true
    position    = vehicle.valid and vehicle.position
    surface     = vehicle.valid and vehicle.surface
    v_name      = AD.loc_name(vehicle)

  
  
    
    
    
    
    
    





  
  
    

    
    
    
    
    





  
end

  
  if dying and v_name then
    table.insert(v_name, {"AD-GUI.gui-title-vehicle-destroyed"})
  end

  
  
  if sync_with_button then
    v_id = v_id or
            (vehicle and vehicle.valid and vehicle.unit_number) or
            (entity and entity.valid and entity.unit_number)

    local button = element
    if not (button and button.valid) then
      local tab = AD_gui_vehicles.get_gui_table(player)
      button = tab[AD_gui_names.vehicles.table_columns.camera..v_id]
    end

    if button and button.valid then
      local tags = button.tags or {}
      tags.state = p_data.show_on_camera and p_data.show_on_camera.id == v_id and
                    'on' or 'off'
      button.tags = tags

      if not dont_update_button then
        AD_gui_vehicles.update_vehicle_entry(player, mod.vehicles[v_id])
      end
    end
  end

  surface = AD.ascertain_surface(surface) or
            AD.ascertain_surface(p_data.show_on_camera and
                                  p_data.show_on_camera.surface_index)
  position = position or
              (p_data and p_data.show_on_camera and
                          p_data.show_on_camera.position)

  
  if show_camera then

    local camera = get_camera(player, gui)

    p_data.show_on_camera = p_data.show_on_camera or {}

    
    camera.surface_index = surface.index
    
    if entity and entity.valid then
      camera.entity = entity
      camera.position = entity.position
    else
      camera.position = position
    end

    
    local header = gui.header
    if not (header and header.valid) then
      gui = create_gui(player)
      header = gui.header
    end

    local inner_header = get_inner_header(player, gui)

    header.title.caption = {
      "AD-GUI.gui-title",
      {"mod-name.autodrive"},
      {"AD-GUI.gui-title-vehicles-camera", surface.name},
    }
    inner_header.title.caption = v_name

    gui.visible = true
    gui.bring_to_front()

    
    p_data.show_on_camera = {
      entity          = entity or vehicle,
      id              = (entity and entity.valid and entity.unit_number) or
                        (vehicle and vehicle.valid and vehicle.unit_number) or
                        p_data.show_on_camera and p_data.show_on_camera.id,
      name            = v_name,
      position        = position or entity.position,
      surface_index   = surface.index,
    }

  
  else
    pv_camera.close_gui(player)
  end

  
  if gui and gui.valid and gui.visible ~= show_camera then
    gui.visible = show_camera
  end

end




pv_camera.close_gui = function(player, flags)

  
  player = AD.ascertain_player(player)

  local keep_show_on_camera = flags and flags.keep_show_on_camera

  local p_data = mod.player_data[player.index]
  local gui = get_gui(player, {dont_create = true})

  if not (gui and gui.valid) then
    return
  end

  
  local camera_container = get_content_flow(player, gui, {dont_create = true})
  local camera = camera_container and camera_container.valid and
                 camera_container[gui_names.cameras.camera]
  if camera and camera.valid then
    camera.destroy()
  end

  
  gui.visible = false

  
  if p_data.show_on_camera and not keep_show_on_camera then

    local pass_on_flags = { dont_create = true }

    
    local v_id = p_data.show_on_camera.id
    p_data.show_on_camera = nil

    
    local state = mod.vehicles[v_id]
    
    local vehicle_list = AD_gui_vehicles.get_gui_table(player, pass_on_flags)
    local button = vehicle_list and vehicle_list.valid and
                    vehicle_list[AD_gui_names.vehicles.table_columns.camera..v_id]

    if button and button.valid then
      AD_gui.set_element_tags(button, "state", 'off')

      AD_gui_vehicles.update_vehicle_entry(player, state)
    end
  end

end




pv_camera.hide_guis = function(force_or_player)

  
                  
                  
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
      if p_data and p_data.show_on_camera then
        gui = get_gui(player, {dont_create = true})
        if gui and gui.valid and gui.visible then
          gui.visible = false
        end
      end
    end
  end

end




pv_camera.unhide_guis = function(force_or_player)

  
                  
                  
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
      if p_data and p_data.show_on_camera then
        gui = get_gui(player, {dont_create = true})
        if gui and gui.valid and not gui.visible then
          gui.visible = true
        end
      end
    end
  end

end




pv_camera.unpublish_vehicle = function(state)

  if state.force and state.force.valid then
    
    local camera, p_data

    for p, player in pairs(state.force.players) do
      if player and player.valid and player.connected then
        p_data = mod.player_data[player.index]
        if p_data.show_on_camera and p_data.show_on_camera.id == state.id then
          camera = get_camera(player, {dont_create = true})

          if camera and camera.valid then
            pv_camera.close_gui(player)
          end
        end
      end
    end
  end

end






pv_camera.swap_vehicle_on_gui = function(force, old_id, new_vehicle)

  force = AD.ascertain_force(force)

  local new_id = new_vehicle.unit_number
  local p_data, camera, inner_header

  for p, player in pairs(force.players) do

    p_data = mod.player_data[player.index]
    if p_data and p_data.show_on_camera then

      
      
      
      camera = get_camera(player)

      if camera and camera.valid then
        camera.entity = new_vehicle
        camera.position = new_vehicle.position
end

      inner_header = get_inner_header(player)

      if inner_header and inner_header.valid then
        inner_header.title.caption = AD.loc_name(new_vehicle)
end

      
      
      
      p_data.show_on_camera.entity = new_vehicle
      
      p_data.show_on_camera.id = new_id
      p_data.show_on_camera.name = AD.loc_name(new_vehicle)
      p_data.show_on_camera.position = new_vehicle.position
      p_data.show_on_camera.surface_index = new_vehicle.surface.index

end
  end

end






pv_camera.on_gui_click = function(event)

  local element = event.element

  if not AD.prefixed(element.name, AD.gui_vehicles_camera_prefix) then
    return
  end

  
  local player = AD.ascertain_player(event.player_index)

  
  
  if element.name == gui_names.buttons.main_frame_close then
    pv_camera.close_gui(player)

    
    AD_events.helper.need_gui_events()

  
  elseif element.name == gui_names.cameras.camera then
    AD_gui_vehicles.zoom_minimap_camera(event)

  
end

end


return pv_camera
