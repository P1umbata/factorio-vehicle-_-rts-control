


AD.entered_file()

local pv_mapview = {}






local gui_names = AD_gui_names.vehicles_mapview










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
AD.show("dont_create", dont_create)

  local gui = player.gui.screen[gui_names.frames.main]
  if not (gui and gui.valid or dont_create) then
    AD.writeDebug("Must initialize GUI!")
    gui = create_gui(player)
  end

  AD.entered_function("leave")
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

  if inner_header and inner_header.valid or dont_create then
    AD.writeDebug()
  else
    AD.writeDebug("Must initialize GUI!")
    gui = create_gui(player)
  end
AD.show("gui", gui)

  AD.entered_function("leave")
  return gui and gui.valid and gui[gui_names.flows.vehicle_name]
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





local function create_map(player, element, flags)
  AD.entered_function({player, element, flags})

  player = AD.ascertain_player(player)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end

  AD.assert(element, {"LuaGuiElement", "table", "nil"}, "GUI element, flags, or nil")
  AD.assert(flags, {"table", "nil"}, "flags")
  element, flags = AD_gui.swap_args(element, flags)

  local dont_create = flags and flags.dont_create
AD.show("dont_create", dont_create)

  local container = element and element.valid and
                      element.name == gui_names.flows.map_container and element or
                      get_content_flow(player, flags)
  local map_name = gui_names.maps.minimap
AD.show("container", container)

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
      AD.created_msg(minimap)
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
    AD.modified_msg("style", minimap, "Adjusted")
  end

  AD.entered_function("leave")
  return minimap
end




local function get_map(player, element, flags)
  AD.entered_function({player, element, flags})

  player = AD.ascertain_player(player)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end
  AD.assert(element, {"LuaGuiElement", "table", "nil"}, "GUI element or nil")
  AD.assert(flags, {"table", "nil"}, "flags")

  element, flags = AD_gui.swap_args(element, flags)

  local dont_create = flags and flags.dont_create

  
  local gui, map_container, map

  
  
  if element and element.valid then
    AD.writeDebug("Getting map_container from GUI Element!")
    gui = (element.type == "frame") and element or nil
    map_container = (element.type == "flow" and element) or
                    get_content_flow(player, gui, flags)
  
  else
    AD.writeDebug("Getting map_container!")
    map_container = get_content_flow(player, flags)
  end
AD.show("gui", gui)
AD.show("map_container", map_container)

  map = map_container and map_container.valid and
                          map_container[gui_names.maps.minimap]
AD.show("map", map)

AD.show("map and map.valid", map and map.valid)
AD.show("dont_create", dont_create)
AD.show("(map and map.valid or dont_create)", (map and map.valid or dont_create))
  if (map and map.valid) then
    AD.writeDebug("Have map: %s", {AD.argprint(map) or "nil"})
  elseif dont_create then
    AD.writeDebug("May not create map!")
  else
    AD.writeDebug("Must create map!")
    map = create_map(player, map_container)
  end

  AD.entered_function("leave")
  return map
end














pv_mapview.init_gui = function(player, flags)
  AD.entered_function({player, flags})

  
  player = AD.ascertain_player(player)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end
  AD.show("player", player.name)

  AD.assert(flags, {"table", "nil"}, "flags or nil")

  local force_rebuild = flags and flags.force_rebuild
  AD.assert(force_rebuild, {"boolean", "nil"}, "boolean value or nil")

  local keep_show_on_map = flags and flags.keep_show_on_map
  AD.show("keep_show_on_map", keep_show_on_map)

  local p_data = mod.player_data[player.index]
  AD.show("p_data", p_data)

  

  if force_rebuild then
    AD.writeDebug("Force rebuild of map GUI!")
    local gui = get_gui(player, {dont_create = true})
    if gui and gui.valid then
      gui.destroy()
      AD.writeDebug("Destroyed old GUI.")
    end
  end

  
  AD.writeDebug("Updating GUI of %s!", {AD.argprint(player)})
  pv_mapview.update_gui(player, flags)

  AD.entered_function("leave")
end






pv_mapview.remove_gui = function(player, flags)
  AD.entered_function({player, flags})

  
  player = AD.ascertain_player(player)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end
  AD.show("player", player.name)

  AD.assert(flags, {"table", "nil"}, "array of flags or nil")
  local keep_show_on_map = flags and flags.keep_show_on_map

  local p_data = mod.player_data and mod.player_data[player.index] or {}
  if p_data.show_on_map and not keep_show_on_map then
    p_data.show_on_map = nil
    AD.writeDebug("Removed mod.player_data[%s].show_on_map", player.index)
  end
  AD.show("p_data", p_data)

  
  local gui = get_gui(player, {dont_create = true})
  if gui and gui.valid then
    gui.destroy()
    AD.writeDebug("Removed map GUI of %s!", {AD.argprint(player)})
  end

  AD.entered_function("leave")
end






pv_mapview.update_gui = function(player, flags)
  AD.entered_function({player, flags})

  
  player = AD.ascertain_player(player)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end
  AD.show("player", player.name)

  AD.assert(flags, {"table", "nil"}, "array of flags or nil")
  local keep_show_on_map = flags and flags.keep_show_on_map

  

  local p_data = mod.player_data[player.index]
  local v_data = p_data.show_on_map


  
  if not v_data then
    AD.writeDebug("Must close GUI because player doesn't have minimap data!")
    pv_mapview.close_gui(player)

  
  elseif v_data.entity and v_data.entity.valid then
    local vehicle = v_data.entity
    AD.show("vehicle", vehicle)

    
    if not mod.vehicles[vehicle.unit_number] then
      AD.writeDebug("Must close GUI because vehicle does not belong to player!")
      pv_mapview.close_gui(player)

    
    elseif vehicle.force ~= player.force then
      AD.show("player.force", player.force)
      AD.show("vehicle.force", vehicle.force)
      AD.writeDebug("Must close GUI because player force and vehicle force are different!")
      pv_mapview.close_gui(player, {keep_show_on_map = keep_show_on_map})
    
    else
      AD.writeDebug("Updating minimap!")
      pv_mapview.update_map({player_index = player.index, vehicle = vehicle})

    end

  
  elseif v_data.id and not mod.vehicles[v_data.id] then
    AD.writeDebug("Must close GUI because vehicle does not belong to player!")
    pv_mapview.close_gui(player)
  end

  AD.entered_function("leave")
end





pv_mapview.update_map = function(event_data, flags)
  AD.entered_function({event_data, flags})

  AD.assert(event_data, "table")
  AD.assert(flags, {"table", "nil"}, "array of flags or nil")

  
  local player = AD.ascertain_player(event_data.player_index)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end
  local p_data = mod.player_data[player.index]
  AD.show("player", player.name)

  local sync_with_button = flags and flags.sync_with_button
  local dont_update_button = flags and flags.dont_update_button

  
  local element = event_data.element
  AD.assert(element, {"LuaGuiElement", "nil"}, "GUI element")
AD.show("element", element)

  local vehicle = event_data.vehicle
  AD.assert(vehicle, {"LuaEntity", "nil"}, "vehicle")
AD.show("vehicle", vehicle)

  if not (element or vehicle) then
    AD.arg_err(event_data, "GUI element or vehicle")
  end

  local v_id
  
  
  if vehicle and vehicle.valid then
AD.show("Got vehicle", vehicle)
    if not element then
      AD.writeDebug("Trying to get mapview button!")
      local vehicle_list = AD_gui_vehicles.get_gui_table(player)
      v_id = vehicle.unit_number
      element = vehicle_list[AD_gui_names.vehicles.table_columns.mapview..v_id]
    end


  
  
  
  elseif element and element.valid then
AD.show("Got element", element)
    local e_name
    e_name, v_id = element.name:match("^(.+_)(%d+)$")
AD.show("e_name", e_name)
    v_id = tonumber(v_id)
AD.show("v_id", v_id)

    vehicle = v_id and mod.vehicles[v_id] and mod.vehicles[v_id].entity
AD.show("vehicle", vehicle)

    if e_name ~= AD_gui_names.vehicles.table_columns.mapview then
      AD.writeDebug("%s is not the mapview button!", {AD.argprint(element)})
      local tab = element.parent
      element = tab[AD_gui_names.vehicles.table_columns.mapview..v_id]
      AD.writeDebug("Using %s instead.", {AD.argprint(element)})
    end
  end
AD.show("vehicle", vehicle)
AD.show("element", element)

  local gui = get_gui(player)
AD.show("gui", gui)

  
  
  if sync_with_button then
    v_id = v_id or (vehicle and vehicle.valid and vehicle.unit_number)
AD.show("v_id", v_id)

    local button = element
    
    if v_id and not (button and button.valid) then
      local tab = AD_gui_vehicles.get_gui_table(player)
AD.show("tab", tab)
      button = tab[AD_gui_names.vehicles.table_columns.mapview..v_id]
    end
AD.show("button", button)

    if button and button.valid then
      local tags = button.tags or {}
  AD.show("tags", tags)
      tags.state = p_data.show_on_map and p_data.show_on_map.id == v_id and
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


  local button_is_on = element and element.valid and
                        (AD_gui.get_element_value(element) == "on")
AD.show("button_is_on", button_is_on)
  local success

  
  if button_is_on then
    AD.writeDebug("Must show minimap!")
    local map = get_map(player, gui)

AD.show("vehicle", vehicle)
    if vehicle and vehicle.valid then
      success = true
      
      p_data.show_on_map = {
        entity          = vehicle,
        id              = vehicle.unit_number,
        name            = AD.loc_name(vehicle),
        position        = vehicle.position,
        surface_index   = vehicle.surface.index,
      }
AD.show("p_data.show_on_map", p_data.show_on_map)

      
      map.surface_index = vehicle.surface.index
      map.entity = vehicle
      map.position = vehicle.position
      AD.writeDebug("Updated map")

      local header = gui.header
AD.show("header", header)
      header.title.caption = {
        "AD-GUI.gui-title",
        {"mod-name.autodrive"},
        {"AD-GUI.gui-title-vehicles-map", vehicle.surface.name},
      }
      AD.writeDebug("Updated header")

      local inner_header = get_inner_header(player)
AD.show("inner_header", inner_header)
      inner_header.title.caption = AD.loc_name(vehicle)
      AD.writeDebug("Updated inner header")

      gui.visible = true
      gui.bring_to_front()
    end
  end

  if not success then
    AD.writeDebug("Must hide minimap!")
    pv_mapview.close_gui(player)
    p_data.show_on_map = nil
  end


  
AD.show("gui.visible", gui.visible)
  if gui and gui.valid and gui.visible ~= button_is_on then
    gui.visible = button_is_on
    AD.writeDebug("Turned minimap %s!", {button_is_on and "on" or "off"})
  end

  AD.entered_function("leave")
end






pv_mapview.close_gui = function(player, flags)
  AD.entered_function({player, flags})

  
  player = AD.ascertain_player(player)
  if not (player and player.valid) then
    AD.arg_err(player, "player specification")
  end
  AD.show("player", player.name)

  AD.assert(flags, {"table", "nil"}, "array of flags or nil")
  local keep_show_on_map = flags and flags.keep_show_on_map
AD.show("keep_show_on_map", keep_show_on_map)
  local p_data = mod.player_data[player.index]
AD.show("p_data", p_data)
  local gui = get_gui(player, {dont_create = true})
AD.show("Player's minimap GUI", gui)

  if not (gui and gui.valid) then
    AD.entered_function(AD.EMPTY_TAB, "leave", "no GUI")
    return
  end

  
  local map = get_map(player, gui, {dont_create = true})
AD.show("map", map)
  if map and map.valid then
    map.destroy()
    AD.writeDebug("Destroyed map!")
  end

  
  gui.visible = false
  AD.writeDebug("Closed minimap of %s.", {AD.argprint(player)})

  
AD.show("p_data.show_on_map", p_data.show_on_map)
AD.show("keep_show_on_map", keep_show_on_map)
  if p_data.show_on_map and not keep_show_on_map then
    
    local v_id = p_data.show_on_map.id
    p_data.show_on_map = nil
    AD.writeDebug("Removed mod.player_data[%s].show_on_map!", {player.index})

    
    local state = mod.vehicles[v_id]
    if state then
      AD.writeDebug("Trying to turn off minimap button!")
      local pass_on_flags = {dont_create = true}
      local vehicle_list = AD_gui_vehicles.get_gui_table(player, pass_on_flags)
AD.show("vehicle_list", vehicle_list)
      local button = vehicle_list and vehicle_list.valid and
                      vehicle_list[AD_gui_names.vehicles.table_columns.mapview..v_id]
AD.show("button", button)
      if button and button.valid then
        AD.writeDebug("Must update tags of %s!", {AD.argprint(button)})
        AD_gui.set_element_tags(button, "state", 'off')

        AD.writeDebug("Updating GUI for vehicle list!")
        AD_gui_vehicles.update_vehicle_entry(player, state)
      end
    end
  end

  AD.entered_function("leave")
end





pv_mapview.hide_guis = function(force_or_player)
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
      if p_data and p_data.show_on_map then
        gui = get_gui(player, {dont_create = true})
        if gui and gui.valid and gui.visible then
          AD.writeDebug("Hiding minimap GUI of %s!", {AD.argprint(player)})
          gui.visible = false
        end
      end
    end
  end

  AD.entered_function("leave")
end





pv_mapview.unhide_guis = function(force_or_player)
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
      if p_data and p_data.show_on_map then
        gui = get_gui(player, {dont_create = true})
        if gui and gui.valid and not gui.visible then
          AD.writeDebug("Unhiding minimap GUI of %s!", {AD.argprint(player)})
          gui.visible = true
        end
      end
    end
  end

  AD.entered_function("leave")
end





pv_mapview.unpublish_vehicle = function(state)
  AD.entered_function({state})

  if state.force and state.force.valid then
    
    
    local map, p_data

    for p, player in pairs(state.force.players) do
      if player.valid and player.connected then
        p_data = mod.player_data[player.index]
        if p_data.show_on_map and p_data.show_on_map.id == state.id then
          AD.writeDebugNewBlock("Does %s have a minimap?", {AD.argprint(player)})
          map = get_map(player, {dont_create = true})
          if map and map.valid then
            AD.writeDebug("Yes. Closing minimap of %s!", {AD.argprint(player)})
            pv_mapview.close_gui(player)
          else
            AD.writeDebug("No!")
          end
        else
          AD.writeDebug("%s doesn't have map view open!", {AD.argprint(player)})
        end
      else
        AD.writeDebug("%s is not %s!",
          {AD.argprint(player), player.valid and "connected" or  "a valid player"})
      end
    end
  end

  AD.entered_function("leave")
end







pv_mapview.swap_vehicle_on_gui = function(force, old_id, new_vehicle)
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
  local p_data, map, inner_header

  for p, player in pairs(force.players) do
    AD.writeDebugNewBlock("Checking data of %s!", {AD.argprint(player)})

    p_data = mod.player_data[player.index]
    if p_data and p_data.show_on_map then

      
      
      
      AD.writeDebugNewBlock("Looking for map!")
      map = get_map(player)
    AD.show("map", map)

      AD.writeDebugNewBlock("Set map position?")
      if map and map.valid then
        AD.writeDebug("Yes!")
        map.entity = new_vehicle
        map.position = new_vehicle.position
      else
        AD.writeDebug("No: not a %s!", {map and "valid map" or "map"})
      end

      AD.writeDebugNewBlock("Looking for inner header!")
      inner_header = get_inner_header(player)

      AD.writeDebugNewBlock("Set inner header?")
      if inner_header and inner_header.valid then
        inner_header.title.caption = AD.loc_name(new_vehicle)
        AD.writeDebug("Yes: %s!", {AD.enquote(inner_header.title.caption)})
      else
        AD.writeDebug("No!")
      end

      
      
      
      AD.writeDebugNewBlock("Swapping vehicles in map data of %s!",
                            {AD.argprint(player)})
      p_data.show_on_map.entity = new_vehicle
      
      p_data.show_on_map.id = new_id
      p_data.show_on_map.name = AD.loc_name(new_vehicle)
      p_data.show_on_map.position = new_vehicle.position
      p_data.show_on_map.surface_index = new_vehicle.surface.index
      AD.show("p_data.show_on_map", p_data.show_on_map)

    else
      AD.writeDebug("No: player has no map data!")
    end
  end

  AD.entered_function("leave")
end







pv_mapview.on_gui_click = function(event)
  AD.entered_function({event})

  local element = event.element

  if not AD.prefixed(element.name, AD.gui_vehicles_map_prefix) then
    AD.entered_function(AD.EMPTY_TAB, "leave", "Nothing to do for \""..AD.argprint(element).."\"!")
    return
  end

  
  local player = AD.ascertain_player(event.player_index)

  
  
  if element.name == gui_names.buttons.main_frame_close then
    AD.writeDebug("Must close the minimap of %s.", {AD.argprint(player)})
    pv_mapview.close_gui(player)
    AD_events.helper.need_gui_events()

  
  elseif element.name == gui_names.maps.minimap then
    AD.writeDebug("Must change minimap zoom.")
    AD_gui_vehicles.zoom_minimap_camera(event)

  
  else
    AD.writeDebug("Nothing to do for %s!", {AD.argprint(element)})
  end

  AD.entered_function("leave")
end




AD.entered_file("leave")
return pv_mapview
