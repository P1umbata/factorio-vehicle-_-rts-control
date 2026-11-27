return function(M)
  local player_vehicles = M.player_vehicles
  local gui_names = M.gui_names
  local col_names = M.col_names

  
  
  
  local function create_gui(player)
    AD.entered_function({player})

    player = AD.ascertain_player(player)
    if not (player and player.valid) then
      AD.arg_err(player, "player specification")
    end

    
    local buttons = mod_gui.get_button_flow(player)
    AD.show("buttons", buttons)
    local button_name = gui_names.buttons.toggle_gui
    AD.show("button_name", button_name)

    if not (buttons[button_name] and buttons[button_name].valid) then
      local force = player.force
      buttons.add({
        type = "sprite-button",
        name = button_name,
        sprite = 'autodrive-control',
        style = mod_gui.button_style,
        enabled = true,
        visible = true,
        ignored_by_interaction = false,
      })
      AD.created_msg(buttons[button_name])
    else
      buttons[button_name].visible = true
      buttons[button_name].enabled = true
    end

    
    local header, inner_frame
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
    end
    gui.style.minimal_width = 800
    gui.style.horizontally_stretchable = true

    
    header = gui["header"]
    if not (header and header.valid) then
      header = AD_gui.make_flow({
        parent = gui,
        name = "header",
        caption = {"AD-GUI.gui-title", {"mod-name.autodrive"}, {"AD-GUI.gui-title-vehicles"}},
        direction = "horizontal",
        dragspace = true,
        close_button_name = gui_names.buttons.main_frame_close,
      })
      AD.created_msg(header)
    end

    
    inner_frame = gui["inner-frame"]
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
    inner_frame.style.horizontally_stretchable = true
    inner_frame.style.vertically_stretchable = false

    
    local tabbed_pane = inner_frame["AD_vehicles_tabbed_pane"]
    if not (tabbed_pane and tabbed_pane.valid) then
      tabbed_pane = inner_frame.add({
        type = "tabbed-pane",
        name = "AD_vehicles_tabbed_pane",
      })
      tabbed_pane.style.horizontally_stretchable = true
      tabbed_pane.style.vertically_stretchable = false
      tabbed_pane.style.minimal_width = 780

      
      local tab_v = tabbed_pane.add({
        type = "tab",
        name = "AD_tab_vehicles",
        caption = {"AD-GUI.tab_vehicles"},
      })
      local tab_pane_v = tabbed_pane.add({
        type = "flow",
        name = "AD_tab_pane_vehicles",
        direction = "vertical",
      })
      tab_pane_v.style.horizontally_stretchable = true

      
      local filter_frame = tab_pane_v.add({
        type = "frame",
        name = "AD_fleet_filters_frame",
        direction = "vertical",
        style = "shallow_frame",
      })
      filter_frame.style.horizontally_stretchable = true
      filter_frame.style.vertically_stretchable = false
      filter_frame.style.bottom_margin = 4

      
      local pane_v = tab_pane_v.add({
        type = "scroll-pane",
        name = gui_names.scroll_panes.list_container,
        direction = "vertical",
        horizontal_scroll_policy = "never",
      })
      pane_v.style.horizontally_stretchable = true
      pane_v.style.minimal_width = 760
      pane_v.style.maximal_height = 550
      tabbed_pane.add_tab(tab_v, tab_pane_v)

      
      local tab_follow = tabbed_pane.add({
        type = "tab",
        name = "AD_tab_follow",
        caption = {"AD-GUI.tab_follow"},
      })
      local pane_follow = tabbed_pane.add({
        type = "scroll-pane",
        name = "AD_follow_tab_pane",
        direction = "vertical",
        horizontal_scroll_policy = "never",
      })
      pane_follow.style.horizontally_stretchable = true
      pane_follow.style.minimal_width = 760
      pane_follow.style.maximal_height = 600
      tabbed_pane.add_tab(tab_follow, pane_follow)

      
      local tab_formation = tabbed_pane.add({
        type = "tab",
        name = "AD_tab_formation",
        caption = {"AD-GUI.tab_formation"},
      })
      local pane_formation = tabbed_pane.add({
        type = "scroll-pane",
        name = "AD_formation_tab_pane",
        direction = "vertical",
        horizontal_scroll_policy = "never",
      })
      pane_formation.style.horizontally_stretchable = true
      pane_formation.style.minimal_width = 760
      pane_formation.style.maximal_height = 820
      tabbed_pane.add_tab(tab_formation, pane_formation)

      tabbed_pane.selected_tab_index = 1
    end

    if player_vehicles.update_fleet_filters then
      player_vehicles.update_fleet_filters(player, gui)
    end

    if M.settings_tabs and M.settings_tabs.update_all_settings_tabs then
      M.settings_tabs.update_all_settings_tabs(player, gui)
    end

    local inner = gui["inner-frame"]
    local tabbed_pane = inner and inner.valid and inner["AD_vehicles_tabbed_pane"]

    if M.formation_tab and M.formation_tab.populate_formation_tab then
      local pane_formation = tabbed_pane and tabbed_pane.valid and tabbed_pane["AD_formation_tab_pane"]
      if pane_formation and pane_formation.valid then
        M.formation_tab.populate_formation_tab(player, pane_formation)
      end
    end

    AD.entered_function("leave")
    return gui
  end
  M.create_gui = create_gui

  
  
  
  local function create_table(tab_container, tab_name)
    AD.entered_function({tab_container, tab_name})

    AD.assert(tab_container, "LuaGuiElement", "GUI element")
    if not tab_container.valid then
      AD.arg_err(tab_container, "valid GUI element")
    end
    AD.show("tab_container", tab_container)

    tab_name = tab_name or gui_names.tables.vehicle_list
    AD.show("tab_name", tab_name)

    local tab = tab_container[tab_name]
    AD.show("tab", tab)

    if not (tab and tab.valid) then
      AD.writeDebug("Must create %s!", {tab_name})
      tab = tab_container.add({
        type = "table",
        name = tab_name,
        column_count = table_size(col_names),
        direction = "horizontal",
      })
      tab.style.horizontally_stretchable = true
      tab.style.horizontal_spacing = 6
      tab.style.vertical_spacing = 4
      AD.created_msg(tab)
    end

    AD.entered_function("leave")
    return tab
  end
  M.create_table = create_table

  
  
  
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
    if gui and gui.valid then
      local inner_frame = gui["inner-frame"]
      local tabbed_pane = inner_frame and inner_frame.valid and inner_frame["AD_vehicles_tabbed_pane"]
      local pane_follow = tabbed_pane and tabbed_pane.valid and tabbed_pane["AD_follow_tab_pane"]
      local tab_pane_v = tabbed_pane and tabbed_pane.valid and tabbed_pane["AD_tab_pane_vehicles"]
      if not (tabbed_pane and tabbed_pane.valid and pane_follow and pane_follow.valid and tab_pane_v and tab_pane_v.valid) then
        gui.destroy()
        gui = nil
      end
    end

    if not (gui and gui.valid or dont_create) then
      AD.writeDebug("Must initialize GUI!")
      gui = create_gui(player, flags)
    end

    AD.entered_function("leave")
    return player.gui.screen[gui_names.frames.main]
  end
  M.get_gui = get_gui

  
  
  
  local function get_gui_tabcontainer(player, gui, flags)
    AD.entered_function({player, gui, flags})

    player = AD.ascertain_player(player)
    if not (player and player.valid) then
      AD.arg_err(player, "player specification")
    end

    AD.assert(gui, {"LuaGuiElement", "table", "nil"}, "GUI, flags,  or nil")
    AD.assert(flags, {"table", "nil"}, "flags")

    gui, flags = AD_gui.swap_args(gui, flags)

    local dont_create = flags and flags.dont_create
    AD.show("dont_create", dont_create)

    if not (gui and gui.valid and gui.name == gui_names.frames.main) then
      gui = get_gui(player, flags)
    end

    local function get_container()
      if not (gui and gui.valid and gui["inner-frame"] and gui["inner-frame"].valid) then
        return nil
      end
      local inner = gui["inner-frame"]
      local tabbed_pane = inner["AD_vehicles_tabbed_pane"]
      if tabbed_pane and tabbed_pane.valid then
        local tab_pane_v = tabbed_pane["AD_tab_pane_vehicles"]
        if tab_pane_v and tab_pane_v.valid and tab_pane_v[gui_names.scroll_panes.list_container] then
          return tab_pane_v[gui_names.scroll_panes.list_container]
        end
        return tabbed_pane[gui_names.scroll_panes.list_container]
      end
      return inner[gui_names.scroll_panes.list_container]
    end

    local container = get_container()
    AD.show("container", container)
    AD.show("gui", gui)

    AD.writeDebugNewBlock("Create GUI to get container?")
    if container and container.valid then
      AD.writeDebug("No: already have container!")
    elseif dont_create then
      AD.writeDebug("No: forbidden by flag!")
    else
      AD.writeDebug("Yes!")
      gui = create_gui(player)
      container = get_container()
    end
    AD.show("container", container)
    AD.show("gui", gui)

    AD.entered_function("leave")
    return container
  end
  M.get_gui_tabcontainer = get_gui_tabcontainer
end
