return function(M)
  local player_vehicles = M.player_vehicles
  local gui_names = M.gui_names
  local col_names = M.col_names
  local create_gui = M.create_gui
  local create_table = M.create_table
  local get_gui = M.get_gui
  local get_gui_tabcontainer = M.get_gui_tabcontainer

  
  
  
  player_vehicles.init_gui = function(player, flags)

    player = AD.ascertain_player(player)

    local force_rebuild = flags and flags.force_rebuild and true

    local p_data = mod.player_data[player.index]

    local force = player.force

    
    local vehicles = (M.get_force_placed_vehicles and M.get_force_placed_vehicles(force)) or {}

    local gui = get_gui(player, {dont_create = true})

    if force_rebuild and gui and gui.valid then
      gui.destroy()
    end

    if not (gui and gui.valid) then
      gui = get_gui(player)
    end

    gui.auto_center = false

    local tab_container = get_gui_tabcontainer(player, gui)
    do
      local vehicle_list =  tab_container and
                            tab_container[gui_names.tables.vehicle_list]

      local reason
      if not (vehicle_list and vehicle_list.valid) then
        reason = "no table"
      elseif vehicle_list.column_count ~= table_size(col_names) then
        reason = "column count has changed"
      end

      if reason then
        if vehicle_list and vehicle_list.valid then vehicle_list.destroy() end
        vehicle_list = create_table(tab_container, gui_names.tables.vehicle_list)
      else
        vehicle_list.clear()
      end
    end

    if vehicles and next(vehicles) then
      player_vehicles.add_to_gui(player, vehicles)
      player_vehicles.update_gui(player, vehicles)
    else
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

  end

  
  
  
  player_vehicles.remove_gui = function(player)

    player = AD.ascertain_player(player)

    local gui = get_gui(player, {dont_create = true})
    if gui and gui.valid then
      gui.destroy()
    end
    if M.formation_preview and M.formation_preview.hide_preview_frame then
      M.formation_preview.hide_preview_frame(player)
    end

    local buttons = mod_gui.get_button_flow(player)
    local button = buttons[gui_names.buttons.toggle_gui]
    if button and button.valid then
      button.destroy()
    end

  end

  
  
  
  player_vehicles.get_gui_table = function(player, element, flags)

    player = AD.ascertain_player(player)

    element, flags = AD_gui.swap_args(element, flags)

    local gui, container
    if element and element.valid then
      gui = (element.type == "frame") and element or nil
      container = (element.type == "flow" and element) or
                  (gui and get_gui_tabcontainer(player, gui, flags))
    else
      container = get_gui_tabcontainer(player, flags)
    end

    local dont_create = flags and flags.dont_create

    local tab_name = gui_names.tables.vehicle_list
    local tab = container and container.valid and container[tab_name]
    if not ((tab and tab.valid) or dont_create) then
      tab = create_table(container, tab_name)
    end

    return tab
  end

  
  
  
  player_vehicles.toggle_gui = function(player)

    player = AD.ascertain_player(player)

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

  end

  
  
  
  player_vehicles.toggle_button_is_visible = function(player, button_state)

    player = AD.ascertain_player(player)

    local buttons = mod_gui.get_button_flow(player)
    local button_name = gui_names.buttons.toggle_gui
    local toggle_button = buttons and buttons[button_name]

    if not (toggle_button and toggle_button.valid and button_state) then
      create_gui(player)
      toggle_button = buttons and buttons[button_name]
    end

    if toggle_button and toggle_button.valid and
        toggle_button.visible ~= button_state then
      toggle_button.visible = button_state
      toggle_button.enabled = button_state
    end

  end

  
  
  
  player_vehicles.close_gui = function(player, gui)

    player = AD.ascertain_player(player)

    gui = gui or get_gui(player, {dont_create = true})

    if gui and gui.valid and gui.visible then
      player_vehicles.toggle_gui(player)
    end
    if M.follow_tab and M.follow_tab.exit_config_mode then
      M.follow_tab.exit_config_mode(player)
    elseif M.follow_tab and M.follow_tab.clear_preview then
      M.follow_tab.clear_preview(player)
    end
    if M.formation_preview and M.formation_preview.hide_preview_frame then
      M.formation_preview.hide_preview_frame(player)
    end

  end

  
  
  
  player_vehicles.hide_guis = function(force_or_player)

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
          gui_toggle.visible = false
        end

        gui = get_gui(player, {dont_create = true})
        if gui and gui.valid and gui.visible then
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

  end

  
  
  
  player_vehicles.unhide_guis = function(force_or_player)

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
          gui_toggle.visible = true
        end

        gui = get_gui(player, {dont_create = true})
        if p_data and p_data.show_main_gui and
            gui and gui.valid and not gui.visible then

          gui.visible = true
          p_data.show_main_gui = nil
          if M.formation_preview and M.formation_preview.show_preview_frame then
            M.formation_preview.show_preview_frame(player)
          end
        end
      end
    end

  end

  
  
  
  player_vehicles.add_to_force_guis = function(state, flags)

    local ignore_player = AD.ascertain_player(flags and flags.ignore_player)

    local force = state.force

    local vehicle = state.entity

    local f_data = mod.force_data[force.name]
    f_data.vehicles = f_data.vehicles or {}
    f_data.vehicles[vehicle.unit_number] = vehicle

    for p, player in pairs(force.players) do
      if player.valid and player.connected then
        if player ~= ignore_player then
          local main_frame = player.gui.screen[gui_names.frames.main]
          if main_frame and main_frame.valid and main_frame.visible then
            player_vehicles.add_to_gui(player, state)
            player_vehicles.update_gui(player, state)
          end
end
      end
    end

  end

  
  
  
  player_vehicles.update_gui = function(player, vehicles_or_state)

    player = AD.ascertain_player(player)

    if not player.connected then
      return
    end

    local main_frame = player.gui.screen[gui_names.frames.main]
    if not (main_frame and main_frame.valid and main_frame.visible) then
      return
    end

    local state, have_state, vehicles, v_id

    if vehicles_or_state.object_name == "LuaEntity" then
      vehicles = {vehicles_or_state}
    elseif vehicles_or_state.entity then
      vehicles = {vehicles_or_state.entity}
      state = vehicles_or_state
      have_state = true
    else
      local cnt = table_size(vehicles_or_state)
      vehicles = vehicles_or_state
    end

    for v, vehicle in pairs(vehicles) do
      if not have_state then
        v_id = vehicle and vehicle.valid and vehicle.unit_number
        state = v_id and mod.vehicles[v_id]
      end

      local target = state or (vehicle and vehicle.valid and vehicle)
      if target then
        player_vehicles.update_vehicle_entry(player, target)
end
    end

    if player_vehicles.update_master_header_controls then
      player_vehicles.update_master_header_controls(player)
    end

  end

  
  
  
  player_vehicles.swap_vehicle_on_gui = function(force, old_id, new_vehicle)

    force = AD.ascertain_force(force)

    local new_id = new_vehicle.unit_number
    local tab

    for p, player in pairs(force.players) do
      tab = player_vehicles.get_gui_table(player)
      if tab and tab.valid then
        AD_gui.swap_vehicle_in_table({
          gui_table = tab,
          column_names = col_names,
          old_id = old_id,
          new_id = new_id
        })
end
    end
  end

  
  
  
  player_vehicles.publish_vehicle = function(state, flags)

    local force = state.force
    local f_data = mod.force_data[force.name]

    for p, player in pairs(force.players) do
    end

    if force and force.valid and f_data and f_data.show_gui then
      player_vehicles.add_to_force_guis(state, flags)
    end

  end

  
  
  
  player_vehicles.unpublish_vehicle = function(state, flags)

    local dying = flags and flags.dying
    local is_alive = state.entity and state.entity.valid and not dying

    if state.force and state.force.valid then
      local vehicles, element, e_name

      for p, player in pairs(state.force.players) do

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
                element.destroy()
              end
            end
          end
        end
      end
    end

  end
end
