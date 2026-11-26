


AD.entered_file()

local pv_camera = {}






local gui_names = AD_gui_names.vehicles_camera










local function create_gui(player)
  AD.entered_function({player})

  player = AD.ascertain_player(player)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end

  

  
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
    AD.created_msg(gui)
    

    
    
    
    gui.auto_center = true
    
  end
  
AD.show("gui", gui)

  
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
    AD.created_msg(header)
  end

  
  
  local content_header = gui[gui_names.flows.vehicle_name]
  if not (content_header and content_header.valid) then
    content_header = AD_gui.make_flow({
      parent = gui,
      name = gui_names.flows.vehicle_name,
      caption = "",
      direction = "horizontal",
    })
    AD.created_msg(content_header)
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
    AD.created_msg(inner_frame)
  end

  AD.entered_function("leave")
  return gui
end




local function get_gui(player, flags)
  AD.entered_function({player, flags})

  player = AD.ascertain_player(player)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end
  AD.assert(flags, {"table", "nil"}, "flags")

  local dont_create = flags and flags.dont_create

  local gui = player.gui.screen[gui_names.frames.main]
  if not (gui and gui.valid or dont_create) then
    AD.writeDebug("Must initialize GUI!")
    gui = create_gui(player)
  end

  return gui
end




local function get_inner_header(player, element, flags)
  AD.entered_function({player, element, flags})

  player = AD.ascertain_player(player)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end
  AD.assert(element, {"LuaGuiElement", "table", "nil"}, "GUI element or nil")
  AD.assert(flags, {"table", "nil"}, "flags")

  element, flags = AD_gui.swap_args(element, flags)

  local dont_create = flags and flags.dont_create
AD.show("dont_create", dont_create)

  local gui = (element and element.valid and element.type == "frame") and
              element or get_gui(player, flags)
  local inner_header = gui and gui.valid and gui[gui_names.flows.vehicle_name]

  if not (inner_header and inner_header.valid or dont_create) then
    AD.writeDebug("Must initialize GUI!")
    gui = create_gui(player)
    inner_header = gui[gui_names.flows.vehicle_name]
  end
AD.show("inner_header", inner_header)

  AD.entered_function("leave")
  return inner_header
end




local function get_content_flow(player, element, flags)
  AD.entered_function({player, element, flags})

  player = AD.ascertain_player(player)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end
  AD.assert(element, {"LuaGuiElement", "table", "nil"}, "GUI element or nil")
  AD.assert(flags, {"table", "nil"}, "flags")

  element, flags = AD_gui.swap_args(element, flags)

  
  local dont_create = flags and flags.dont_create
AD.show("dont_create", dont_create)

  
  local gui = (element and element.valid and element.name == gui_names.frames.main) and
                element or get_gui(player, flags)
  local inner_frame = gui and gui.valid and gui["inner-frame"]

  if not (inner_frame and inner_frame.valid or dont_create) then
    AD.writeDebug("Must initialize GUI!")
    gui = create_gui(player)
  end

  AD.entered_function("leave")
  return gui and gui.valid and gui["inner-frame"] or nil
end






local function get_camera(player, element, flags)
  AD.entered_function({player, element, flags})

  player = AD.ascertain_player(player)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end
  AD.assert(element, {"LuaGuiElement", "table", "nil"}, "GUI element or nil")
  AD.assert(flags, {"table", "nil"}, "flags")

  element, flags = AD_gui.swap_args(element, flags,
                    (not element or element.object_name ~= "LuaGuiElement") and
                      not flags)

  
  local gui, container
  if element and element.valid then
    AD.writeDebug("Getting container from GUI element!")
    gui = (element.type == "frame") and element
    container = (element.type == "flow") and element or
                                              get_content_flow(player, gui, flags)
  else
    AD.writeDebug("Getting container!")
    container = get_content_flow(player, flags)
  end
AD.show("gui", gui)
AD.show("container", container)

  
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
      AD.created_msg(camera)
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
    AD.modified_msg("style", camera, "Adjusted")
  end

  AD.entered_function("leave")
  return camera
end












pv_camera.init_gui = function(player, flags)
  AD.entered_function({player, flags})

  
  player = AD.ascertain_player(player)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end
  AD.show("player", player.name)

  AD.assert(flags, {"table", "nil"}, "flags or nil")

  local force_rebuild = flags and flags.force_rebuild
  AD.assert(force_rebuild, {"boolean", "nil"}, "boolean value or nil")

  local keep_show_on_camera = flags and flags.keep_show_on_camera
  AD.show("keep_show_on_camera", keep_show_on_camera)

  local p_data = mod.player_data[player.index]
  AD.show("p_data", p_data)

  

  if force_rebuild then
    local gui = player.gui.screen[gui_names.frames.main]
    if gui and gui.valid then
      gui.destroy()
      AD.writeDebug("Destroyed old GUI.")
    end
  end


  
  AD.writeDebug("Updating GUI of %s!", {AD.argprint(player)})
  pv_camera.update_gui(player, flags)

  AD.entered_function("leave")
end






pv_camera.remove_gui = function(player, flags)
  AD.entered_function({player, flags})

  
  player = AD.ascertain_player(player)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end
  AD.show("player", player.name)

  AD.assert(flags, {"table", "nil"}, "array of flags or nil")
  local keep_show_on_camera = flags and flags.keep_show_on_camera

  local p_data = mod.player_data and mod.player_data[player.index] or {}
  if p_data.show_on_camera and not keep_show_on_camera then
    p_data.show_on_camera = nil
    AD.writeDebug("Removed mod.player_data[%s].show_on_camera", player.index)
  end
  AD.show("p_data", p_data)

  
  local gui = get_gui(player, {dont_create = true})
  if gui and gui.valid then
    gui.destroy()
    AD.writeDebug("Removed camera GUI of %s!", {AD.argprint(player)})
  end

  AD.entered_function("leave")
end






pv_camera.update_gui = function(player, flags)
  AD.entered_function({player})

  
  player = AD.ascertain_player(player)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end
  AD.show("player", player.name)

  AD.assert(flags, {"table", "nil"}, "array of flags or nil")
  local keep_show_on_camera = flags and flags.keep_show_on_camera


  local p_data = mod.player_data[player.index]
  local v_data = p_data.show_on_camera
AD.show("v_data", v_data)


  
  if not v_data then
    AD.writeDebug("Must close GUI because player doesn't have camera data!")
    pv_camera.close_gui(player)

  
  elseif v_data.entity and v_data.entity.valid then
    local vehicle = v_data.entity
    AD.show("vehicle", vehicle or "nil")


    
    if vehicle.force ~= player.force then
      AD.show("player.force", player.force)
      AD.show("vehicle.force", vehicle.force)
      AD.writeDebug("Must close GUI because player force and vehicle force are different!")
      
      pv_camera.close_gui(player, {keep_show_on_camera = keep_show_on_camera})

    
    elseif v_data.id and not mod.vehicles[v_data.id] then
      AD.writeDebug("Must close GUI because vehicle isn't controlled by Autodrive!")
      pv_camera.close_gui(player)

    
    else
      AD.writeDebug("Must update camera of player %s!", {AD.argprint(player)})
      pv_camera.update_camera({player_index = player.index, vehicle = vehicle})
    end
  end

  AD.entered_function("leave")
end











pv_camera.update_camera = function(event_data, flags)
  AD.entered_function({event_data, flags})

  AD.assert(event_data, "table", "event data")
  AD.assert(flags, {"table", "nil"}, "array of flags or nil")


  
  local player = AD.ascertain_player(event_data.player_index)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end
  AD.show("player", player.name)

  
  local sync_with_button = flags and flags.sync_with_button
  local dont_update_button = flags and flags.dont_update_button
  local dying = flags and flags.dying

  local gui = get_gui(player)
  local p_data = mod.player_data[player.index]
  local v_id

  
  local element = event_data.element
AD.show("element", element)
  
  
  
  if element and element.valid then
    local e_name
    e_name, v_id = element.name:match("^(.-)(%d+)$")
    v_id = tonumber(v_id)

AD.show("e_name", e_name)
AD.show("v_id", v_id)

    if e_name ~= AD_gui_names.vehicles.table_columns.camera then
      AD.writeDebug("%s is not the camera button!", {AD.argprint(element) or "nil"})
      local tab = element.parent
      element = tab[AD_gui_names.vehicles.table_columns.camera..v_id]
      AD.writeDebug("Using %s instead.", {AD.argprint(element) or "nil"})
    end
  end

  
  local vehicle = event_data.vehicle

AD.show("gui", gui)
AD.show("element", element)
AD.show("vehicle", vehicle)

  
  local show_camera, entity, position, surface, v_name

  
  if element then
    AD.writeDebug("Deriving data from GUI element.")

    v_id        = v_id or
                  AD.number_from_string(element.name, AD_gui.vehicles_id_pattern)
AD.show("v_id", v_id)
AD.show("type("..v_id..")", type(v_id))
    show_camera = AD_gui.get_element_value(element) == 'on'
AD.show("show_camera", show_camera)
    entity      = v_id and mod.vehicles[v_id] and mod.vehicles[v_id].entity
AD.show("entity", entity)
AD.show("mod.vehicles["..v_id.."]", mod.vehicles[v_id])
AD.show("mod.vehicles", mod.vehicles)
    position    = entity and entity.valid and entity.position
    surface     = entity and entity.valid and entity.surface
    v_name      = AD.loc_name(entity)

  
  elseif vehicle then
    AD.writeDebug("Deriving data from %s.", {AD.argprint(vehicle)})
    entity      = vehicle
    show_camera = true
    position    = vehicle.valid and vehicle.position
    surface     = vehicle.valid and vehicle.surface
    v_name      = AD.loc_name(vehicle)
AD.show("show_camera", show_camera)
AD.show("position", position, "line")
AD.show("surface", surface)
AD.show("v_name", serpent.line(v_name))

  
  
    
    
    
    
    
    





  
  
    

    
    
    
    
    





  
  else
    AD.arg_err(event_data, "GUI element or vehicle specification")
  end

  
  if dying and v_name then
    table.insert(v_name, {"AD-GUI.gui-title-vehicle-destroyed"})
AD.show("Changed v_name", serpent.line(v_name))
  end


  
  
  if sync_with_button then
    v_id = v_id or
            (vehicle and vehicle.valid and vehicle.unit_number) or
            (entity and entity.valid and entity.unit_number)
AD.show("v_id", v_id)

    local button = element
    if not (button and button.valid) then
      local tab = AD_gui_vehicles.get_gui_table(player)
      button = tab[AD_gui_names.vehicles.table_columns.camera..v_id]
    end
AD.show("button", button)

    if button and button.valid then
      local tags = button.tags or {}
AD.show("tags", tags)
      tags.state = p_data.show_on_camera and p_data.show_on_camera.id == v_id and
                    'on' or 'off'
AD.show("tags after change", tags)
      button.tags = tags
      AD.writeDebug("Updated tags of %s!", {AD.argprint(button)})

      if not dont_update_button then
        AD.writeDebug("Updating %s on main GUI!",
                      {AD.argprint(mod.vehicles[v_id].entity)})
        AD_gui_vehicles.update_vehicle_entry(player, mod.vehicles[v_id])
      end
    end
  end



  surface = AD.ascertain_surface(surface) or
            AD.ascertain_surface(p_data.show_on_camera and
                                  p_data.show_on_camera.surface_index) or
            AD.arg_err(surface, "surface specification")
AD.show("surface", surface)
  position = position or
              (p_data and p_data.show_on_camera and
                          p_data.show_on_camera.position) or
              AD.arg_err(position, "position")
AD.show("position", position)

  
  if show_camera then
    AD.writeDebug("Must show camera!")

    local camera = get_camera(player, gui)
AD.show("camera", camera)

    p_data.show_on_camera = p_data.show_on_camera or {}

    
    camera.surface_index = surface.index
    
    if entity and entity.valid then
      camera.entity = entity
      camera.position = entity.position
      AD.writeDebug("Camera follows %s!", {AD.argprint(entity)})
    else
      camera.position = position
      AD.writeDebug("Camera is focussed on position %s!", {position})
    end
    AD.writeDebug("Updated camera")

    
    local header = gui.header
    if not (header and header.valid) then
      AD.writeDebug("Missing header or inner header -- must rebuild GUI!")
      gui = create_gui(player)
      header = gui.header
    end

    local inner_header = get_inner_header(player, gui)

AD.show("header", header)
AD.show("inner_header", inner_header)
    header.title.caption = {
      "AD-GUI.gui-title",
      {"mod-name.autodrive"},
      {"AD-GUI.gui-title-vehicles-camera", surface.name},
    }
    inner_header.title.caption = v_name
    AD.writeDebug("Updated GUI header")

    gui.visible = true
    gui.bring_to_front()
    AD.writeDebug("Made GUI visible")


    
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
    AD.writeDebug("Must hide camera!")
    pv_camera.close_gui(player)
  end

AD.show("gui.visible", gui and gui.valid and gui.visible)
AD.show("show_camera", show_camera)

  
  if gui and gui.valid and gui.visible ~= show_camera then
    gui.visible = show_camera
    AD.writeDebug("Turned camera %s!", {show_camera and "on" or "off"})
  end

  AD.entered_function("leave")
end





pv_camera.close_gui = function(player, flags)
  AD.entered_function({player, flags})

  
  player = AD.ascertain_player(player)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end
  AD.show("player", player.name)

  AD.assert(flags, {"table", "nil"}, "array of flags or nil")
  local keep_show_on_camera = flags and flags.keep_show_on_camera

  local p_data = mod.player_data[player.index]
AD.show("p_data", p_data)
  local gui = get_gui(player, {dont_create = true})
  AD.show("Player's camera", gui)

  if not (gui and gui.valid) then
    AD.entered_function(AD.EMPTY_TAB, "leave", "no GUI")
    return
  end

  
  local camera_container = get_content_flow(player, gui, {dont_create = true})
  local camera = camera_container and camera_container.valid and
                 camera_container[gui_names.cameras.camera]
AD.show("camera", camera)
  if camera and camera.valid then
    camera.destroy()
    AD.writeDebug("Destroyed camera!")
  end

  
  gui.visible = false
  AD.writeDebug("Closed camera of %s.", {AD.argprint(player)})

  
  if p_data.show_on_camera and not keep_show_on_camera then

    local pass_on_flags = { dont_create = true }
    AD.show("flags", flags)


    
    local v_id = p_data.show_on_camera.id
    p_data.show_on_camera = nil
    AD.writeDebug("Removed mod.player_data[%s].show_on_camera!", {player.index})

    
    local state = mod.vehicles[v_id]
    
    local vehicle_list = AD_gui_vehicles.get_gui_table(player, pass_on_flags)
AD.show("vehicle_list", vehicle_list)
    local button = vehicle_list and vehicle_list.valid and
                    vehicle_list[AD_gui_names.vehicles.table_columns.camera..v_id]
AD.show("button", button)

    if button and button.valid then
      AD.writeDebug("Must update tags of %s!", {AD.argprint(button)})
      AD_gui.set_element_tags(button, "state", 'off')

      AD.writeDebug("Updating GUI for vehicle list!")
      AD_gui_vehicles.update_vehicle_entry(player, state)
    end
  end

  AD.entered_function("leave")
end





pv_camera.hide_guis = function(force_or_player)
  AD.entered_function({force_or_player})

  
                  
                  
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
          AD.writeDebug("Hiding camera GUI of %s!", {AD.argprint(player)})
          gui.visible = false
        end
      end
    end
  end

  AD.entered_function("leave")
end





pv_camera.unhide_guis = function(force_or_player)
  AD.entered_function({force_or_player})

  
                  
                  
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
          AD.writeDebug("Unhiding camera GUI of %s!", {AD.argprint(player)})
          gui.visible = true
        end
      end
    end
  end

  AD.entered_function("leave")
end





pv_camera.unpublish_vehicle = function(state)
  AD.entered_function({state})

  if state.force and state.force.valid then
    
    local camera, p_data

    for p, player in pairs(state.force.players) do
      if player and player.valid and player.connected then
        p_data = mod.player_data[player.index]
        if p_data.show_on_camera and p_data.show_on_camera.id == state.id then
          AD.writeDebug("Must close camera of %s!", {AD.argprint(player)})
          camera = get_camera(player, {dont_create = true})

          if camera and camera.valid then
            pv_camera.close_gui(player)
          end
        end
      end
    end
  end

  AD.entered_function("leave")
end







pv_camera.swap_vehicle_on_gui = function(force, old_id, new_vehicle)
  AD.entered_function({force, old_id, new_vehicle})

  force = AD.ascertain_force(force)
  if not (force and force.valid) then
    AD.arg_err(force, "force specification")
  end
  AD.show("force", force)

  AD.assert(old_id, "number", "unit_number of old vehicle")

  if not AD_vehicle.is_autodrive_vehicle(new_vehicle) then
    
    
    
                            
    
    
    AD.arg_err(new_vehicle, "vehicle")
  end

  local new_id = new_vehicle.unit_number
  local p_data, camera, inner_header

  for p, player in pairs(force.players) do
    AD.writeDebugNewBlock("Checking data of %s!", {AD.argprint(player)})

    p_data = mod.player_data[player.index]
    if p_data and p_data.show_on_camera then

      
      
      
      AD.writeDebugNewBlock("Looking for camera!")
      camera = get_camera(player)

      AD.writeDebugNewBlock("Set camera focus?")
      if camera and camera.valid then
        AD.writeDebug("Yes!")
        camera.entity = new_vehicle
        camera.position = new_vehicle.position
      else
        AD.writeDebug("No: not a %s!", {camera and "valid camera" or "camera"})
      end

      AD.writeDebugNewBlock("Looking for inner header!")
      inner_header = get_inner_header(player)

      AD.writeDebugNewBlock("Set inner header?")
      if inner_header and inner_header.valid then
        inner_header.title.caption = AD.loc_name(new_vehicle)
        AD.writeDebug("Yes: \"%s\"!", {inner_header.title.caption})
      else
        AD.writeDebug("No!")
      end

      
      
      
      AD.writeDebugNewBlock("Swapping vehicles in camera data of %s!",
                            {AD.argprint(player)})
      p_data.show_on_camera.entity = new_vehicle
      
      p_data.show_on_camera.id = new_id
      p_data.show_on_camera.name = AD.loc_name(new_vehicle)
      p_data.show_on_camera.position = new_vehicle.position
      p_data.show_on_camera.surface_index = new_vehicle.surface.index
      AD.show("p_data.show_on_camera", p_data.show_on_camera)

    else
      AD.writeDebug("No: player has no camera data!")
    end
  end

  AD.entered_function("leave")
end








pv_camera.on_gui_click = function(event)
  AD.entered_function({event})

  local element = event.element

  if not AD.prefixed(element.name, AD.gui_vehicles_camera_prefix) then
    AD.entered_function(AD.EMPTY_TAB, "leave", "Nothing to do for \""..AD.argprint(element).."\"!")
    return
  end

  
  local player = AD.ascertain_player(event.player_index)


  
  
  if element.name == gui_names.buttons.main_frame_close then
    AD.writeDebug("Must close the camera of %s.", {AD.argprint(player)})
    pv_camera.close_gui(player)
AD.show("p_data[player.index]", mod.player_data[player.index])

    
    AD_events.helper.need_gui_events()

  
  elseif element.name == gui_names.cameras.camera then
    AD.writeDebug("Must change camera zoom.")
    AD_gui_vehicles.zoom_minimap_camera(event)

  
  else
    AD.writeDebug("Nothing to do for %s!", {AD.argprint(element)})
  end

  AD.entered_function("leave")
end


AD.entered_file("leave")
return pv_camera
