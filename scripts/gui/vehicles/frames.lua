return function(M)
  local player_vehicles = M.player_vehicles
  local gui_names = M.gui_names
  local col_names = M.col_names

  
  
  
  local function create_gui(player)

    player = AD.ascertain_player(player)

    
    local buttons = mod_gui.get_button_flow(player)
    local button_name = gui_names.buttons.toggle_gui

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

    return gui
  end
  M.create_gui = create_gui

  
  
  
  local function create_table(tab_container, tab_name)

    tab_name = tab_name or gui_names.tables.vehicle_list

    local tab = tab_container[tab_name]

    if not (tab and tab.valid) then
      tab = tab_container.add({
        type = "table",
        name = tab_name,
        column_count = table_size(col_names),
        direction = "horizontal",
      })
      tab.style.horizontally_stretchable = true
      tab.style.horizontal_spacing = 6
      tab.style.vertical_spacing = 4
    end

    return tab
  end
  M.create_table = create_table

  
  
  
  local function get_gui(player, flags)

    player = AD.ascertain_player(player)

    local dont_create = flags and flags.dont_create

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
      gui = create_gui(player, flags)
    end

    return player.gui.screen[gui_names.frames.main]
  end
  M.get_gui = get_gui

  
  
  
  local function get_gui_tabcontainer(player, gui, flags)

    player = AD.ascertain_player(player)

    gui, flags = AD_gui.swap_args(gui, flags)

    local dont_create = flags and flags.dont_create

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

    if not (container and container.valid) and not dont_create then
      gui = create_gui(player)
      container = get_container()
    end

    return container
  end
  M.get_gui_tabcontainer = get_gui_tabcontainer
end
