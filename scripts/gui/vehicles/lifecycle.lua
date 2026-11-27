return function(M)
  local player_vehicles = M.player_vehicles
  local gui_names = M.gui_names
  local col_names = M.col_names
  local create_gui = M.create_gui
  local create_table = M.create_table
  local get_gui = M.get_gui
  local get_gui_tabcontainer = M.get_gui_tabcontainer

  
  
  
  player_vehicles.init_gui = function(player, flags)
    AD.entered_function({player, flags})

    player = AD.ascertain_player(player)
    if not (player and player.valid) then
      AD.arg_err(player, "player specification")
    end
    AD.show("player", player.name)

    AD.assert(flags, {"table", "nil"}, "flags or nil")

    local force_rebuild = flags and flags.force_rebuild and true
    AD.show("force_rebuild", force_rebuild)

    local p_data = mod.player_data[player.index]
    AD.show("p_data", p_data)

    local force = player.force
    AD.show("force", force)

    
    local vehicles = (M.get_force_placed_vehicles and M.get_force_placed_vehicles(force)) or {}

    local gui = get_gui(player, {dont_create = true})

    AD.writeDebugNewBlock("Try to destroy GUI?")
    if force_rebuild and gui and gui.valid then
      AD.writeDebug("Yes: ordered by flag!")
      gui.destroy()
      AD.writeDebug("Removed old GUI!")
    else
      local reason = (force_rebuild and gui and "no valid GUI") or
                      (force_rebuild and "no GUI") or
                      ("flag force_rebuild not set")
      AD.writeDebug("No: %s!", {reason})
    end

    AD.writeDebugNewBlock("Does %s have vehicles?", {AD.argprint(force)})
    if vehicles and next(vehicles) then
      AD.writeDebug("Yes!")
    else
      AD.writeDebug("No vehicles in force list.")
    end

    AD.writeDebugNewBlock("Do we still have a valid GUI?")
    if gui and gui.valid then
      AD.writeDebug("Yes!")
    else
      AD.writeDebug("No: initializing new GUI!")
      gui = get_gui(player)
    end

    gui.auto_center = false
    AD.show("Set gui.auto_center", gui.auto_center)

    local tab_container = get_gui_tabcontainer(player, gui)
    do
      local vehicle_list =  tab_container and
                            tab_container[gui_names.tables.vehicle_list]
      AD.show("vehicle_list", vehicle_list)
      AD.show("vehicle_list.parent", vehicle_list and vehicle_list.parent)
      AD.show("tab_container", tab_container)

      AD.writeDebugNewBlock("Do we have a valid table for the vehicle on the GUI?")
      local reason
      if not (vehicle_list and vehicle_list.valid) then
        reason = "no table"
      elseif vehicle_list.column_count ~= table_size(col_names) then
        reason = "column count has changed"
      end

      if reason then
        AD.writeDebug("No: %s! Creating vehicle list!", {reason})
        if vehicle_list and vehicle_list.valid then vehicle_list.destroy() end
        vehicle_list = create_table(tab_container, gui_names.tables.vehicle_list)
        AD.created_msg(vehicle_list)
      else
        AD.writeDebug("Yes: clearing table!")
        vehicle_list.clear()
      end
    end

    AD.writeDebugNewBlock("Add vehicles to GUI?")
    if vehicles and next(vehicles) then
      AD.writeDebug("Yes!")
      player_vehicles.add_to_gui(player, vehicles)
      AD.writeDebug("Updating GUI!")
      player_vehicles.update_gui(player, vehicles)
    else
      AD.writeDebug("No: no vehicles in force list.")
      local vehicle_list = tab_container and tab_container[gui_names.tables.vehicle_list]
      if vehicle_list and vehicle_list.valid and M.create_table_header then
        M.create_table_header(vehicle_list, player)
      end
    end

    if player_vehicles.update_fleet_filters then
      player_vehicles.update_fleet_filters(player, gui, vehicles)
    end

    if M.settings_tabs and M.settings_tabs.update_all_settings_tabs then
      M.settings_tabs.update_all_settings_tabs(player, gui)
    end

    AD.entered_function("leave")
  end

  
  
  
  player_vehicles.remove_gui = function(player)
    AD.entered_function({player})

    player = AD.ascertain_player(player)
    if not (player and player.valid) then
      AD.arg_err(player, "player specification")
    end
    AD.show("player", player.name)

    local gui = get_gui(player, {dont_create = true})
    if gui and gui.valid then
      gui.destroy()
      AD.writeDebug("Removed vehicle list GUI of %s!", {AD.argprint(player)})
    end
    if M.formation_preview and M.formation_preview.hide_preview_frame then
      M.formation_preview.hide_preview_frame(player)
    end

    local buttons = mod_gui.get_button_flow(player)
    local button = buttons[gui_names.buttons.toggle_gui]
    if button and button.valid then
      button.destroy()
      AD.writeDebug("Removed toggle button of %s!", {AD.argprint(player)})
    end

    AD.entered_function("leave")
  end

  
  
  
  player_vehicles.get_gui_table = function(player, element, flags)
    AD.entered_function({player, flags})

    player = AD.ascertain_player(player)
    if not (player and player.valid) then
      AD.arg_err(player, "player specification")
    end

    AD.assert(element, {"LuaGuiElement", "table", "nil"}, "GUI element, flags or nil")
    AD.assert(flags, {"table", "nil"}, "flags")

    element, flags = AD_gui.swap_args(element, flags)

    local gui, container
    AD.writeDebugNewBlock("Did we get a valid GUI element?")
    if element and element.valid then
      AD.writeDebug("Yes: deriving container from %s!", {AD.argprint(element)})
      gui = (element.type == "frame") and element or nil
      container = (element.type == "flow" and element) or
                  (gui and get_gui_tabcontainer(player, gui, flags))
    else
      AD.writeDebug("No: getting container!")
      container = get_gui_tabcontainer(player, flags)
    end

    local dont_create = flags and flags.dont_create
    AD.show("dont_create", dont_create)

    AD.writeDebugNewBlock("Create table for vehicle list?")
    local tab_name = gui_names.tables.vehicle_list
    local tab = container and container.valid and container[tab_name]
    if (tab and tab.valid) or dont_create then
      AD.writeDebug("No: %s!",
                    {dont_create and "forbidden by flag" or "already have table"})
    else
      AD.writeDebug("Yes!")
      tab = create_table(container, tab_name)
    end
    AD.show("tab", tab)

    AD.entered_function("leave")
    return tab
  end

  
  
  
  player_vehicles.toggle_gui = function(player)
    AD.entered_function({player})

    player = AD.ascertain_player(player)
    if not (player and player.valid) then
      AD.arg_err(player, "player specification")
    end
    AD.show("player", player.name)

    local gui = player.gui.screen[gui_names.frames.main]

    if gui and gui.valid and gui.visible then
      gui.visible = false
      if M.follow_tab and M.follow_tab.exit_config_mode then
        M.follow_tab.exit_config_mode(player)
      elseif M.follow_tab and M.follow_tab.clear_preview then
        M.follow_tab.clear_preview(player)
      end
      if M.formation_preview and M.formation_preview.hide_preview_frame then
        M.formation_preview.hide_preview_frame(player)
      end
      if player.opened == gui then
        player.opened = nil
      end
      local tab_container = get_gui_tabcontainer(player, gui)
      local vehicle_list = tab_container and tab_container[gui_names.tables.vehicle_list]
      if vehicle_list and vehicle_list.valid then
        vehicle_list.clear()
      end
    else
      if gui and gui.valid then
        gui.destroy()
      end
      gui = create_gui(player)
      gui.visible = true
      player_vehicles.init_gui(player)
      gui.auto_center = true
      if gui.force_auto_center then
        gui.force_auto_center()
      end
      gui.bring_to_front()
      player.opened = gui
    end

    AD.entered_function("leave")
  end

  
  
  
  player_vehicles.toggle_button_is_visible = function(player, button_state)
    AD.entered_function({player, button_state})

    player = AD.ascertain_player(player)
    if not (player and player.valid) then
      AD.arg_err(player, "player specification")
    end
    AD.show("player", player.name)

    AD.assert(button_state, "boolean")

    local buttons = mod_gui.get_button_flow(player)
    local button_name = gui_names.buttons.toggle_gui
    local toggle_button = buttons and buttons[button_name]

    if not (toggle_button and toggle_button.valid and button_state) then
      AD.writeDebug("No toggle button! Must rebuild GUI.")
      create_gui(player)
      toggle_button = buttons and buttons[button_name]
    end
    AD.show("Current state of toggle button",
              toggle_button.visible and "visible" or "hidden")

    if toggle_button and toggle_button.valid and
        toggle_button.visible ~= button_state then
      AD.show("toggle_button.visible", toggle_button.visible)
      toggle_button.visible = button_state
      toggle_button.enabled = button_state
      AD.writeDebug("Toggle button is now %s!",
                    {toggle_button.visible and "visible" or "hidden"})
    end

    AD.entered_function("leave")
  end

  
  
  
  player_vehicles.close_gui = function(player, gui)
    AD.entered_function({player, gui})

    player = AD.ascertain_player(player)
    if not (player and player.valid) then
      AD.arg_err(player, "player specification")
    end
    AD.show("player", player.name)

    gui = gui or get_gui(player, {dont_create = true})
    AD.show("player.opened", player.opened)
    AD.show("Player's vehicles GUI", gui)
    AD.show("gui.visible", gui and gui.valid and gui.visible)

    if gui and gui.valid and gui.visible then
      player_vehicles.toggle_gui(player)
      AD.writeDebug("Closed the list of vehicles selected by %s.", {AD.argprint(player)})
    end
    if M.follow_tab and M.follow_tab.exit_config_mode then
      M.follow_tab.exit_config_mode(player)
    elseif M.follow_tab and M.follow_tab.clear_preview then
      M.follow_tab.clear_preview(player)
    end
    if M.formation_preview and M.formation_preview.hide_preview_frame then
      M.formation_preview.hide_preview_frame(player)
    end

    AD.entered_function("leave")
  end

  
  
  
  player_vehicles.hide_guis = function(force_or_player)
    AD.entered_function({force_or_player})

    local players
    do
      local player = AD.ascertain_player(force_or_player)
      local force = AD.ascertain_force(force_or_player)
      players = (player and {[player.index] = player}) or
                (force and force.players) or
                game.players
    end

    local gui, gui_toggle, p_data

    for p, player in pairs(players) do
      if player.valid then
        p_data = mod.player_data[p]

        gui_toggle = mod_gui.get_button_flow(player)[gui_names.buttons.toggle_gui]
        if gui_toggle and gui_toggle.valid and gui_toggle.visible then
          AD.writeDebug("Hiding toggle button of %s!", {AD.argprint(player)})
          gui_toggle.visible = false
        end

        gui = get_gui(player, {dont_create = true})
        if gui and gui.valid and gui.visible then
          AD.writeDebug("Hiding main GUI of %s!", {AD.argprint(player)})
          gui.visible = false

          if M.formation_preview and M.formation_preview.hide_preview_frame then
            M.formation_preview.hide_preview_frame(player)
          end
          if p_data then
            p_data.show_main_gui = true
          end
        end
      end
    end

    AD.entered_function("leave")
  end

  
  
  
  player_vehicles.unhide_guis = function(force_or_player)
    AD.entered_function({force_or_player})

    local players
    do
      local player = AD.ascertain_player(force_or_player)
      local force = AD.ascertain_force(force_or_player)
      players = (player and {[player.index] = player}) or
                (force and force.players) or
                game.players
    end

    local gui, gui_toggle, p_data

    for p, player in pairs(players) do
      if player.valid then
        p_data = mod.player_data[p]

        gui_toggle = mod_gui.get_button_flow(player)[gui_names.buttons.toggle_gui]
        if gui_toggle and gui_toggle.valid and not gui_toggle.visible then
          AD.writeDebug("Unhiding toggle button of %s!", {AD.argprint(player)})
          gui_toggle.visible = true
        end

        gui = get_gui(player, {dont_create = true})
        AD.show("gui", gui)
        AD.show("p_data", p_data)
        if p_data and p_data.show_main_gui and
            gui and gui.valid and not gui.visible then
          AD.writeDebug("Unhiding main GUI of %s!", {AD.argprint(player)})

          gui.visible = true
          p_data.show_main_gui = nil
          if M.formation_preview and M.formation_preview.show_preview_frame then
            M.formation_preview.show_preview_frame(player)
          end
        end
      end
    end

    AD.entered_function("leave")
  end

  
  
  
  player_vehicles.add_to_force_guis = function(state, flags)
    AD.entered_function({state, flags})

    AD.assert(state, "table", "vehicle state")
    AD.assert(flags, {"table", "nil"}, "nil or table of flags")

    local ignore_player = AD.ascertain_player(flags and flags.ignore_player)

    local force = state.force
    if not (force and force.valid) then
      AD.arg_err(force, "force specification")
    end
    AD.show("force", force)

    local vehicle = state.entity
    if not (vehicle and vehicle.valid) then
      AD.arg_err(vehicle, "vehicle")
    end

    local f_data = mod.force_data[force.name]
    f_data.vehicles = f_data.vehicles or {}
    f_data.vehicles[vehicle.unit_number] = vehicle

    for p, player in pairs(force.players) do
      if player.valid and player.connected then
        AD.writeDebugNewBlock("Update GUI of %s?", {AD.argprint(player)})
        if player ~= ignore_player then
          local main_frame = player.gui.screen[gui_names.frames.main]
          if main_frame and main_frame.valid and main_frame.visible then
            AD.writeDebug("Yes!")
            player_vehicles.add_to_gui(player, state)
            player_vehicles.update_gui(player, state)
          end
        else
          AD.writeDebug("No: ordered by flag to ignore player!")
        end
      end
    end

    AD.entered_function("leave")
  end

  
  
  
  player_vehicles.update_gui = function(player, vehicles_or_state)
    AD.entered_function({player, vehicles_or_state})

    player = AD.ascertain_player(player)
    if not (player and player.valid) then
      AD.arg_err(player, "player specification")
    end
    AD.show("player", player.name)

    if not player.connected then
      AD.entered_function(AD.EMPTY_TAB, "leave", "player is not connected")
      return
    end

    local main_frame = player.gui.screen[gui_names.frames.main]
    if not (main_frame and main_frame.valid and main_frame.visible) then
      AD.entered_function(AD.EMPTY_TAB, "leave", "GUI not visible")
      return
    end

    local state, have_state, vehicles, v_id

    AD.assert(vehicles_or_state, {"table", "LuaEntity"})
    if vehicles_or_state.object_name == "LuaEntity" then
      AD.writeDebug("%s is a single vehicle!", {AD.argprint(vehicles_or_state)})
      vehicles = {vehicles_or_state}
    elseif vehicles_or_state.entity then
      AD.writeDebug("Single vehicle state!")
      vehicles = {vehicles_or_state.entity}
      state = vehicles_or_state
      have_state = true
    else
      local cnt = table_size(vehicles_or_state)
      AD.writeDebug("%s vehicle%s!", {cnt, cnt ~= 1 and "s" or ""})
      vehicles = vehicles_or_state
    end

    AD.writeDebugNewBlock("Trying to update entries for %s vehicle(s)!", {#vehicles})
    for v, vehicle in pairs(vehicles) do
      AD.show(v, vehicle)
      if not have_state then
        v_id = vehicle and vehicle.valid and vehicle.unit_number
        state = v_id and mod.vehicles[v_id]
      end
      AD.show("vehicle", vehicle)
      AD.show("v_id", v_id)
      AD.show("state", state)

      AD.writeDebugNewBlock("Update entry for %s on GUI of %s?",
                            {AD.argprint(vehicle), AD.argprint(player)})
      local target = state or (vehicle and vehicle.valid and vehicle)
      if target then
        AD.writeDebug("Yes!")
        player_vehicles.update_vehicle_entry(player, target)
      else
        AD.writeDebug("No: no vehicle target!")
      end
    end

    if player_vehicles.update_master_header_controls then
      player_vehicles.update_master_header_controls(player)
    end

    AD.entered_function("leave")
  end

  
  
  
  player_vehicles.swap_vehicle_on_gui = function(force, old_id, new_vehicle)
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
    local tab

    for p, player in pairs(force.players) do
      tab = player_vehicles.get_gui_table(player)
      AD.writeDebugNewBlock("Swap vehicles in GUI of %s?", AD.argprint(player))
      if tab and tab.valid then
        AD.writeDebug("Yes!")
        AD_gui.swap_vehicle_in_table({
          gui_table = tab,
          column_names = col_names,
          old_id = old_id,
          new_id = new_id
        })
      else
        AD.writeDebug("No: %s has no GUI!", {AD.argprint(player)})
      end
    end
    AD.entered_function("leave")
  end

  
  
  
  player_vehicles.publish_vehicle = function(state, flags)
    AD.entered_function({state, flags})

    AD.assert(state, "table", "vehicle state")
    AD.assert(flags, {"table", "nil"}, "nil or table of flags")

    local force = state.force
    local f_data = mod.force_data[force.name]

    AD.writeDebug("Players on %s: ", {AD.argprint(force)})
    for p, player in pairs(force.players) do
      AD.show(p, player)
    end

    if force and force.valid and f_data and f_data.show_gui then
      AD.writeDebug("Adding %s to GUIs of players on %s!",
                    {AD.argprint(state.entity), AD.argprint(force)})
      player_vehicles.add_to_force_guis(state, flags)
    end

    AD.entered_function("leave")
  end

  
  
  
  player_vehicles.unpublish_vehicle = function(state, flags)
    AD.entered_function({state, flags})
    AD.show("state.force", state.force)

    local dying = flags and flags.dying
    local is_alive = state.entity and state.entity.valid and not dying

    if state.force and state.force.valid then
      local vehicles, element, e_name

      AD.show("Number of players on force", table_size(state.force.players))
      for p, player in pairs(state.force.players) do
        AD.show(p, player)

        vehicles = player and player.valid and player.connected and
                    player_vehicles.get_gui_table(player, {dont_create = true})

        if vehicles and vehicles.children and next(vehicles.children) then
          if is_alive then
            
            player_vehicles.update_vehicle_entry(player, state.entity)
          else
            for col_name_k, elem_name in pairs(col_names) do
              e_name = elem_name..state.id
              element = vehicles[e_name]
              if element and element.valid then
                AD.writeDebug("Removing %s!", {AD.argprint(element)})
                element.destroy()
              end
            end
          end

          if vehicles.children and next(vehicles.children) then
            AD.writeDebug("Keeping GUI of %s!", {AD.argprint(player)})
          else
            AD.writeDebug("Removed last vehicle from list of %s", {AD.argprint(player)})
          end
        else
          AD.writeDebug("%s has no GUI!", {AD.argprint(player)})
        end
      end
    end

    AD.entered_function("leave")
  end
end
