return function(M)
  local player_vehicles = M.player_vehicles
  local gui_names = M.gui_names
  local col_names = M.col_names
  local settings_data = require("scripts.gui.vehicles.settings_data")

  local SETTINGS_SLIDER_MAP = {
    set_spacing_mult = { section = "formations", key = "spacing_mult", min = 0.2, max = 3.0, step = 0.1, unit = "x" },
    set_spacing_padding = { section = "formations", key = "spacing_padding", min = 0, max = 20, step = 1, unit_key = "AD-GUI.unit-tiles" },
    set_spacing_tiles = { section = "formations", key = "spacing_tiles", min = 1.0, max = 60.0, step = 0.1, btn_step = 0.5, unit_key = "AD-GUI.unit-tiles" },
  }

  local function format_setting_value(cfg, raw_val, elem)
    local min_v = (elem and elem.tags and elem.tags.slider_min) or cfg.min
    local max_v = (elem and elem.tags and elem.tags.slider_max) or cfg.max
    local val = raw_val
    if cfg.step and cfg.step < 1 then
      val = math.floor((val / cfg.step) + 0.5) * cfg.step
    else
      val = math.floor(val + 0.5)
    end
    val = math.max(min_v, math.min(max_v, val))
    local str
    if cfg.step and cfg.step < 1 then
      val = tonumber(string.format("%.1f", val))
      str = string.format("%.1f", val)
    else
      val = math.floor(val)
      str = tostring(val)
    end
    if cfg.unit_key then
      return val, {"", str, {cfg.unit_key}}
    end
    if cfg.unit and cfg.unit ~= "" then
      str = str .. " " .. cfg.unit
    end
    return val, str
  end

  local function resolve_formation_target(player, elem)
    mod.player_data = mod.player_data or {}
    mod.player_data[player.index] = mod.player_data[player.index] or {}
    local p_data = mod.player_data[player.index]

    local mode = (elem.tags and elem.tags.filter_mode) or p_data.formation_cfg_mode or "type"
    local target_val = (elem.tags and elem.tags.filter_value) or p_data.formation_cfg_val or "ground"
    if mode == "all" then
      mode = "type"
      target_val = "ground"
    end
    local g_type = (elem.tags and elem.tags.group_type) or p_data.formation_cfg_group_type or (mode == "type" and target_val ~= "all" and target_val) or nil

    if mode == "model" and target_val ~= "all" and not g_type then
      g_type = (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(target_val))
            or (AD_sensors and AD_sensors.follow and AD_sensors.follow.get_model_movement_type and AD_sensors.follow.get_model_movement_type(target_val, player))
            or "ground"
    end

    p_data.formation_cfg_mode = mode
    p_data.formation_cfg_val = target_val
    p_data.formation_cfg_group_type = g_type
    return p_data, mode, target_val, g_type
  end

  local function save_formation_setting(player, p_data, mode, target_val, g_type, section, key, val)
    if section == "formations" and mode ~= "all" then
      if mode == "model" and target_val ~= "all" then
        p_data.formation_settings_models = p_data.formation_settings_models or {}
        local cur_m = p_data.formation_settings_models[target_val] or {}
        cur_m[key] = val
        p_data.formation_settings_models[target_val] = cur_m
      elseif mode == "type" and target_val ~= "all" then
        p_data.formation_settings_types = p_data.formation_settings_types or {}
        local cur_t = p_data.formation_settings_types[target_val] or {}
        cur_t[key] = val
        p_data.formation_settings_types[target_val] = cur_t
      end

      local main_gui = player.gui.screen[gui_names.frames.main]
      local inner = main_gui and main_gui.valid and main_gui["inner-frame"]
      local tabbed_pane = inner and inner.valid and inner["AD_vehicles_tabbed_pane"]
      local pane_formation = tabbed_pane and tabbed_pane.valid and tabbed_pane["AD_formation_tab_pane"]
      local filter_card = pane_formation and pane_formation["formation_filter_frame"]
      local status_flow = filter_card and filter_card["formation_status_row"]
      if status_flow and status_flow.valid then
        local status_lbl = status_flow["formation_status_lbl"]
        if status_lbl and status_lbl.valid then
          status_lbl.caption = {"AD-GUI.follow-status-custom"}
          pcall(function() status_lbl.style = "bold_label" end)
        end
        if not status_flow[AD.gui_vehicles_prefix .. "formation_reset_override"] then
          status_flow.add({
            type = "button",
            name = AD.gui_vehicles_prefix .. "formation_reset_override",
            caption = {"AD-GUI.follow-reset-override"},
            tooltip = {"AD-GUI.follow-reset-override-tt"},
            style = "tool_button",
            tags = { action = "reset_formation_override", is_global_tab = true },
          })
        end
      end
    else
      settings_data.set_setting_value(player, section, key, val)
    end
  end

  
  
  
  player_vehicles.on_gui_click = function(event)
    AD.entered_function({event})

    local element = event.element
    AD.show("element.name", element.name)

    if not (AD.prefixed(element.name, AD.gui_vehicles_prefix) or (element.tags and (element.tags.is_global_tab or element.tags.action))) then
      AD.entered_function(AD.EMPTY_TAB, "leave", "Nothing to do for "..AD.argprint(element).."!")
      return
    end

    local player = AD.ascertain_player(event.player_index)



    
    if element.tags and element.tags.action == "switch_fleet_filter" then
      local f_mode = element.tags.filter_mode
      local f_val = element.tags.filter_value

      mod.player_data = mod.player_data or {}
      mod.player_data[player.index] = mod.player_data[player.index] or {}
      local p_data = mod.player_data[player.index]

      local cur_mode = p_data.fleet_filter_mode or "all"
      local cur_val = p_data.fleet_filter_value or "all"

      
      if cur_mode == f_mode and cur_val == f_val then
        AD.entered_function(AD.EMPTY_TAB, "leave", "filter already active")
        return
      end

      p_data.fleet_filter_mode = f_mode
      p_data.fleet_filter_value = f_val

      local gui = player.gui.screen[gui_names.frames.main]
      if player_vehicles.update_fleet_filters then
        player_vehicles.update_fleet_filters(player, gui)
      end

      
      player_vehicles.init_gui(player)

      AD.entered_function(AD.EMPTY_TAB, "leave", "switched fleet filter")
      return
    end

    
    if element.tags and element.tags.action == "switch_follow_fleet_filter" then
      local f_mode = element.tags.filter_mode or "all"
      local f_val = element.tags.filter_value or "all"
      local g_type = element.tags.group_type

      mod.player_data = mod.player_data or {}
      mod.player_data[player.index] = mod.player_data[player.index] or {}
      local p_data = mod.player_data[player.index]

      local cur_mode = p_data.follow_cfg_mode or "all"
      local cur_val = p_data.follow_cfg_val or "all"
      if cur_mode == f_mode and cur_val == f_val then
        AD.entered_function(AD.EMPTY_TAB, "leave", "follow filter already active")
        return
      end

      p_data.follow_cfg_mode = f_mode
      p_data.follow_cfg_val = f_val
      p_data.follow_cfg_group_type = g_type
      p_data.follow_cfg_manual_select = true

      local pane_follow
      local cur = element
      while cur and cur.valid do
        if cur.name == "AD_follow_tab_pane" then
          pane_follow = cur
          break
        end
        cur = cur.parent
      end
      if not (pane_follow and pane_follow.valid) then
        local main_frame = player.gui.screen[gui_names.frames.main]
        local inner = main_frame and main_frame.valid and main_frame["inner-frame"]
        local tabbed_pane = inner and inner.valid and inner["AD_vehicles_tabbed_pane"]
        pane_follow = tabbed_pane and tabbed_pane.valid and tabbed_pane["AD_follow_tab_pane"]
      end
      if pane_follow and pane_follow.valid and M.follow_tab and M.follow_tab.populate_follow_tab then
        M.follow_tab.populate_follow_tab(player, pane_follow)
      end
      if M.follow_tab and M.follow_tab.update_preview then
        M.follow_tab.update_preview(player)
      end

      AD.entered_function(AD.EMPTY_TAB, "leave", "switched follow filter")
      return
    end

    
    if element.tags and element.tags.action == "reset_follow_override" then
      mod.player_data = mod.player_data or {}
      mod.player_data[player.index] = mod.player_data[player.index] or {}
      local p_data = mod.player_data[player.index]

      local mode = p_data.follow_cfg_mode or "all"
      local val = p_data.follow_cfg_val or "all"
      if p_data.in_follow_config then
        if mode == "model" and p_data.follow_settings_models_draft then
          p_data.follow_settings_models_draft[val] = nil
        elseif mode == "type" and p_data.follow_settings_types_draft then
          p_data.follow_settings_types_draft[val] = nil
        end
      else
        if mode == "model" and p_data.follow_settings_models then
          p_data.follow_settings_models[val] = nil
        elseif mode == "type" and p_data.follow_settings_types then
          p_data.follow_settings_types[val] = nil
        end
        p_data.escort_force_reposition = true
      end

      local pane_follow
      local cur = element
      while cur and cur.valid do
        if cur.name == "AD_follow_tab_pane" then
          pane_follow = cur
          break
        end
        cur = cur.parent
      end
      if not (pane_follow and pane_follow.valid) then
        local main_frame = player.gui.screen[gui_names.frames.main]
        local inner = main_frame and main_frame.valid and main_frame["inner-frame"]
        local tabbed_pane = inner and inner.valid and inner["AD_vehicles_tabbed_pane"]
        pane_follow = tabbed_pane and tabbed_pane.valid and tabbed_pane["AD_follow_tab_pane"]
      end
      if pane_follow and pane_follow.valid and M.follow_tab and M.follow_tab.populate_follow_tab then
        M.follow_tab.populate_follow_tab(player, pane_follow)
      end
      if M.follow_tab and M.follow_tab.update_preview then
        M.follow_tab.update_preview(player)
      end

      AD.entered_function(AD.EMPTY_TAB, "leave", "reset follow override")
      return
    end

    
    if element.tags and (element.tags.action == "switch_formation_fleet_filter" or element.tags.action == "switch_settings_fleet_filter") then
      local f_mode = element.tags.filter_mode or "all"
      local f_val = element.tags.filter_value or "all"
      local g_type = element.tags.group_type or (f_mode == "type" and f_val) or nil

      mod.player_data = mod.player_data or {}
      mod.player_data[player.index] = mod.player_data[player.index] or {}
      local p_data = mod.player_data[player.index]

      local cur_mode = p_data.formation_cfg_mode or "all"
      local cur_val = p_data.formation_cfg_val or "all"
      if cur_mode == f_mode and cur_val == f_val then
        AD.entered_function(AD.EMPTY_TAB, "leave", "formation filter already active")
        return
      end

      if f_mode == "model" and f_val ~= "all" and not g_type then
        g_type = (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(f_val))
              or (AD_sensors and AD_sensors.follow and AD_sensors.follow.get_model_movement_type and AD_sensors.follow.get_model_movement_type(f_val, player))
              or "ground"
      end

      p_data.formation_cfg_mode = f_mode
      p_data.formation_cfg_val = f_val
      p_data.formation_cfg_group_type = g_type

      local pane_formation
      local cur = element
      while cur and cur.valid do
        if cur.name == "AD_formation_tab_pane" or cur.name == "AD_settings_tab_pane" then
          pane_formation = cur
          break
        end
        cur = cur.parent
      end
      if not (pane_formation and pane_formation.valid) then
        local main_frame = player.gui.screen[gui_names.frames.main]
        local inner = main_frame and main_frame.valid and main_frame["inner-frame"]
        local tabbed_pane = inner and inner.valid and inner["AD_vehicles_tabbed_pane"]
        pane_formation = tabbed_pane and tabbed_pane.valid and (tabbed_pane["AD_formation_tab_pane"] or tabbed_pane["AD_settings_tab_pane"])
      end
      if pane_formation and pane_formation.valid and M.formation_tab and M.formation_tab.populate_formation_tab then
        M.formation_tab.populate_formation_tab(player, pane_formation)
      end
      if M.formation_preview and M.formation_preview.update_preview_slots then
        M.formation_preview.update_preview_slots(player, f_mode, f_val, g_type)
      end

      AD.entered_function(AD.EMPTY_TAB, "leave", "switched formation filter")
      return
    end

    
    if (element.tags and (element.tags.action == "reset_formation_override" or element.tags.action == "reset_settings_override"))
       or element.name == AD.gui_vehicles_prefix .. "formation_reset_override"
       or element.name == AD.gui_vehicles_prefix .. "settings_reset_override" then
      mod.player_data = mod.player_data or {}
      mod.player_data[player.index] = mod.player_data[player.index] or {}
      local p_data = mod.player_data[player.index]

      local mode = p_data.formation_cfg_mode or "all"
      local val = p_data.formation_cfg_val or "all"
      if mode == "model" and p_data.formation_settings_models then
        p_data.formation_settings_models[val] = nil
      elseif mode == "type" and p_data.formation_settings_types then
        p_data.formation_settings_types[val] = nil
      end

      local pane_formation
      local cur = element
      while cur and cur.valid do
        if cur.name == "AD_formation_tab_pane" or cur.name == "AD_settings_tab_pane" then
          pane_formation = cur
          break
        end
        cur = cur.parent
      end
      if not (pane_formation and pane_formation.valid) then
        local main_frame = player.gui.screen[gui_names.frames.main]
        local inner = main_frame and main_frame.valid and main_frame["inner-frame"]
        local tabbed_pane = inner and inner.valid and inner["AD_vehicles_tabbed_pane"]
        pane_formation = tabbed_pane and tabbed_pane.valid and (tabbed_pane["AD_formation_tab_pane"] or tabbed_pane["AD_settings_tab_pane"])
      end
      if pane_formation and pane_formation.valid and M.formation_tab and M.formation_tab.populate_formation_tab then
        M.formation_tab.populate_formation_tab(player, pane_formation)
      end
      if M.formation_preview and M.formation_preview.update_preview_slots then
        M.formation_preview.update_preview_slots(player, mode, val, p_data.formation_cfg_group_type)
      end

      AD.entered_function(AD.EMPTY_TAB, "leave", "reset formation override")
      return
    end

    
    if element.tags and element.tags.action == "set_formation_shape" then
      local shape_id = element.tags.shape or "circle"
      local p_data, mode, target_val, g_type = resolve_formation_target(player, element)
      save_formation_setting(player, p_data, mode, target_val, g_type, "formations", "shape", shape_id)

      local shapes_flow = element.parent
      if shapes_flow and shapes_flow.valid then
        for _, child in ipairs(shapes_flow.children) do
          if child and child.valid and child.tags and child.tags.action == "set_formation_shape" then
            child.toggled = (child.tags.shape == shape_id)
          end
        end
      end
      if M.formation_preview and M.formation_preview.update_preview_slots then
        M.formation_preview.update_preview_slots(player, mode, target_val, g_type)
      end

      AD.entered_function(AD.EMPTY_TAB, "leave", "selected formation shape")
      return
    end



    
    if element.name == gui_names.buttons.toggle_gui then
      AD.writeDebug("Must toggle GUI of %s!", {AD.argprint(player)})
      player_vehicles.toggle_gui(player)
      AD.entered_function(AD.EMPTY_TAB, "leave", "toggled GUI")
      return

    
    elseif element.name == gui_names.buttons.main_frame_close then
      AD.writeDebug("Must close main GUI of %s.", {AD.argprint(player)})
      player_vehicles.close_gui(player)
      AD.entered_function(AD.EMPTY_TAB, "leave", "GUI closed")
      return

    
    elseif (element.tags and element.tags.action == "reset_follow_defaults") or element.name == "AD_tab_reset_follow" then
      local p_data = mod.player_data[player.index]
      if p_data then
        if p_data.in_follow_config then
          p_data.follow_settings_types_draft = {}
          p_data.follow_settings_models_draft = {}
          p_data.follow_settings_draft = { min_dist = 1, mid_dist = 10, max_dist = 16, vehicle_spacing = 7, layout_mode = "arc", wing_angle_from = 45, wing_angle_to = 150 }
        else
          p_data.follow_settings_types = {}
          p_data.follow_settings_models = {}
          p_data.escort_force_reposition = true
        end
        local main_frame = player.gui.screen[gui_names.frames.main]
        local inner = main_frame and main_frame.valid and main_frame["inner-frame"]
        local tabbed_pane = inner and inner.valid and inner["AD_vehicles_tabbed_pane"]
        local pane_follow = tabbed_pane and tabbed_pane.valid and tabbed_pane["AD_follow_tab_pane"]
        if pane_follow and pane_follow.valid and M.settings_tabs and M.settings_tabs.populate_follow_tab then
          M.settings_tabs.populate_follow_tab(player, pane_follow)
          if M.follow_tab and M.follow_tab.update_preview then
            M.follow_tab.update_preview(player)
          end
        end
      end
      AD.entered_function(AD.EMPTY_TAB, "leave", "reset follow defaults executed")
      return

    
    elseif AD.prefixed(element.name, AD.gui_vehicles_prefix.."global_") then
      local sensor_type = element.name:match("global_(%w+)_sensor_btn")
      if sensor_type then
        if sensor_type == "ammo" or sensor_type == "fuel" or sensor_type == "logistic" then
          if remote.interfaces["vehicle-_-auto-supply"] and remote.interfaces["vehicle-_-auto-supply"]["toggle_settings_window"] then
            remote.call("vehicle-_-auto-supply", "toggle_settings_window", player)
            AD.entered_function(AD.EMPTY_TAB, "leave", "delegated to vehicle-_-auto-supply")
            return
          elseif remote.interfaces["vehicle_auto_supply"] and remote.interfaces["vehicle_auto_supply"]["toggle_settings_window"] then
            remote.call("vehicle_auto_supply", "toggle_settings_window", player)
            AD.entered_function(AD.EMPTY_TAB, "leave", "delegated to vehicle_auto_supply")
            return
          end
        elseif sensor_type == "repair" then
          if remote.interfaces["vehicle-_-auto-repair"] and remote.interfaces["vehicle-_-auto-repair"]["toggle_settings_window"] then
            remote.call("vehicle-_-auto-repair", "toggle_settings_window", player)
            AD.entered_function(AD.EMPTY_TAB, "leave", "delegated to vehicle-_-auto-repair")
            return
          elseif remote.interfaces["vehicle_auto_repair"] and remote.interfaces["vehicle_auto_repair"]["toggle_settings_window"] then
            remote.call("vehicle_auto_repair", "toggle_settings_window", player)
            AD.entered_function(AD.EMPTY_TAB, "leave", "delegated to vehicle_auto_repair")
            return
          end
        end
      end
      AD.entered_function(AD.EMPTY_TAB, "leave", "global pref clicked")
      return
    end

    local function clear_player_follow_and_trail(p)
      local p_data = mod.player_data and mod.player_data[p.index]
      if p_data then
        p_data.escort_order = nil
      end

      local follow_cid = "follow_convoy_" .. p.index
      if mod.active_convoys and mod.active_convoys[follow_cid] then
        mod.active_convoys[follow_cid] = nil
      end

      if mod.vehicles then
        for _, v_st in pairs(mod.vehicles) do
          if v_st.follow == p.index or v_st.convoy_id == follow_cid then
            v_st.drive_mode = nil
            v_st.convoy_id = nil
            v_st.convoy_index = nil
            v_st.convoy_leader = nil
            v_st.convoy_front = nil
            v_st.convoy_rear = nil
            v_st.convoy_status = nil
            if v_st.follow == p.index then
              v_st.follow_order = nil
              v_st.path = nil
              v_st.goal = nil
              if v_st.entity and v_st.entity.valid then
                if v_st.entity.type == "car" then
                  AD_vehicle.brake(v_st)
                elseif v_st.entity.type == "spider-vehicle" then
                  v_st.entity.autopilot_destination = nil
                end
              end
            end
          end
        end
      end
    end

    if element.name == AD.gui_vehicles_prefix .. "master_stop_button" then
      clear_player_follow_and_trail(player)

      for v_id, v_state in pairs(mod.vehicles or {}) do
        local v = v_state.entity
        if v and v.valid and v.force.name == player.force.name then
          if AD_vehicle and AD_vehicle.clear_vehicle_orders then
            AD_vehicle.clear_vehicle_orders(v_state, { brake = true, clear_whole_convoy = true })
          else
            AD_vehicle.reset_vehicle(v_state)
          end
          if v.type == "spider-vehicle" then
            v.autopilot_destination = nil
          end
          AD_gui.update_guis(v_state)
        end
      end
      if player_vehicles.refresh_activity_states then
        player_vehicles.refresh_activity_states(player)
      end
      AD.entered_function(AD.EMPTY_TAB, "leave", "master stop executed")
      return
    elseif element.name == AD.gui_vehicles_prefix .. "master_select_button" or element.name == AD.gui_vehicles_prefix .. "master_deselect_button" then
      local any_selected = false
      local p_data = mod.player_data and mod.player_data[player.index]
      local f_func = player_vehicles.is_vehicle_matching_filters
      for v_id, v_state in pairs(mod.vehicles or {}) do
        if v_state.selected and (not f_func or f_func(v_state, p_data)) and
           (v_state.owner == player.index or v_state.GCKI_owned_by == player.index or AD_vehicle.vehicle_owner(v_state) == player) then
          any_selected = true
          break
        end
      end

      if any_selected then
        if AD_player and AD_player.clear_player_selection then
          AD_player.clear_player_selection(player.index)
        end
        if p_data then
          p_data.last_selected_units = nil
        end
      else
        local vehicle_entities = {}
        local vehicle_list = player_vehicles.get_gui_table(player)
        if vehicle_list and vehicle_list.valid then
          local follow_prefix = col_names.follow
          local first_surf = nil
          for _, child in ipairs(vehicle_list.children) do
            if AD.prefixed(child.name, follow_prefix) then
              local v_id = AD.number_from_string(child.name, AD_gui.vehicles_id_pattern)
              if v_id then
                local v = (mod.vehicles and mod.vehicles[v_id] and mod.vehicles[v_id].entity) or game.get_entity_by_unit_number(v_id)
                if v and v.valid and v.force.name == player.force.name and (not f_func or f_func(v, p_data)) then
                  first_surf = first_surf or v.surface
                  if v.surface == player.surface then
                    table.insert(vehicle_entities, v)
                  end
                end
              end
            end
          end
          if #vehicle_entities == 0 and first_surf then
            for _, child in ipairs(vehicle_list.children) do
              if AD.prefixed(child.name, follow_prefix) then
                local v_id = AD.number_from_string(child.name, AD_gui.vehicles_id_pattern)
                if v_id then
                  local v = (mod.vehicles and mod.vehicles[v_id] and mod.vehicles[v_id].entity) or game.get_entity_by_unit_number(v_id)
                  if v and v.valid and v.force.name == player.force.name and v.surface == first_surf and (not f_func or f_func(v, p_data)) then
                    table.insert(vehicle_entities, v)
                  end
                end
              end
            end
          end
        end
        if #vehicle_entities > 0 and AD_player and AD_player.select_vehicles then
          AD_player.select_vehicles(player.index, vehicle_entities)
          if AD_player.player_control then
            AD_player.player_control(player)
          end
        end
      end

      local v_list = player_vehicles.get_gui_table(player, {dont_create = true})
      if v_list and v_list.valid then
        for _, child in ipairs(v_list.children) do
          if AD.prefixed(child.name, col_names.follow) then
            local v_id = AD.number_from_string(child.name, AD_gui.vehicles_id_pattern)
            local v_state = v_id and mod.vehicles and mod.vehicles[v_id]
            if v_state then
              player_vehicles.update_vehicle_entry(player, v_state)
            end
          end
        end
        if player_vehicles.update_master_header_controls then
          player_vehicles.update_master_header_controls(player, v_list)
        end
      end
      AD.entered_function(AD.EMPTY_TAB, "leave", "master select toggle executed")
      return

    elseif AD.prefixed(element.name, AD.gui_vehicles_prefix .. "follow_") then
      local p_data = mod.player_data and mod.player_data[player.index]
      if p_data then
        local card = element.parent and element.parent.parent
        local f_set = player_vehicles.get_active_follow_settings_for_edit and player_vehicles.get_active_follow_settings_for_edit(player, card) or (p_data and p_data.follow_settings)

        if element.name == AD.gui_vehicles_prefix .. "follow_mid_auto" then
          f_set.mid_auto = (f_set.mid_auto == false)
          if f_set.mid_auto then
            local min_comm = (AD_sensors and AD_sensors.follow and AD_sensors.follow.get_commander_min_distance and AD_sensors.follow.get_commander_min_distance(2.5, f_set.vehicle_spacing or 7)) or math.max(4.0, (f_set.vehicle_spacing or 7) * 0.6 + 1.25)
            f_set.mid_dist = math.floor((min_comm + (f_set.max_dist or 16)) / 2 + 0.5)
          end
          local main_frame = player.gui.screen[gui_names.frames.main]
          local inner = main_frame and main_frame.valid and main_frame["inner-frame"]
          local tabbed_pane = inner and inner.valid and inner["AD_vehicles_tabbed_pane"]
          local pane_follow = tabbed_pane and tabbed_pane.valid and tabbed_pane["AD_follow_tab_pane"]
          if pane_follow and pane_follow.valid and M.follow_tab and M.follow_tab.populate_follow_tab then
            M.follow_tab.populate_follow_tab(player, pane_follow)
          end
          if M.follow_tab and M.follow_tab.update_preview then
            M.follow_tab.update_preview(player)
          end
        elseif element.name == AD.gui_vehicles_prefix .. "follow_mid_dec" then
          if f_set.mid_auto == false then
            player_vehicles.apply_follow_dist_change(player, f_set, card, "follow_mid", math.max(2, (f_set.mid_dist or 10) - 1))
          end
        elseif element.name == AD.gui_vehicles_prefix .. "follow_mid_inc" then
          if f_set.mid_auto == false then
            player_vehicles.apply_follow_dist_change(player, f_set, card, "follow_mid", math.min(50, (f_set.mid_dist or 10) + 1))
          end
        elseif element.name == AD.gui_vehicles_prefix .. "follow_max_dec" then
          player_vehicles.apply_follow_dist_change(player, f_set, card, "follow_max", math.max(3, (f_set.max_dist or 16) - 1))
        elseif element.name == AD.gui_vehicles_prefix .. "follow_max_inc" then
          player_vehicles.apply_follow_dist_change(player, f_set, card, "follow_max", math.min(50, (f_set.max_dist or 16) + 1))
        elseif element.name == AD.gui_vehicles_prefix .. "follow_spacing_dec" then
          player_vehicles.apply_follow_dist_change(player, f_set, card, "follow_spacing", math.max(3, (f_set.vehicle_spacing or 7) - 1))
        elseif element.name == AD.gui_vehicles_prefix .. "follow_spacing_inc" then
          player_vehicles.apply_follow_dist_change(player, f_set, card, "follow_spacing", math.min(30, (f_set.vehicle_spacing or 7) + 1))
        elseif element.name == AD.gui_vehicles_prefix .. "follow_wing_from_dec" then
          local row = element.parent
          local card = row and row.parent
          player_vehicles.apply_follow_wing_from_change(player, f_set, card, math.max(0, (f_set.wing_angle_from or 45) - 5))
        elseif element.name == AD.gui_vehicles_prefix .. "follow_wing_from_inc" then
          local row = element.parent
          local card = row and row.parent
          player_vehicles.apply_follow_wing_from_change(player, f_set, card, math.min(180, (f_set.wing_angle_from or 45) + 5))
        elseif element.name == AD.gui_vehicles_prefix .. "follow_wing_to_dec" then
          local row = element.parent
          local card = row and row.parent
          player_vehicles.apply_follow_wing_to_change(player, f_set, card, math.max(0, (f_set.wing_angle_to or 150) - 5))
        elseif element.name == AD.gui_vehicles_prefix .. "follow_wing_to_inc" then
          local row = element.parent
          local card = row and row.parent
          player_vehicles.apply_follow_wing_to_change(player, f_set, card, math.min(180, (f_set.wing_angle_to or 150) + 5))
        elseif element.name == AD.gui_vehicles_prefix .. "follow_angle_dec" then
          local row = element.parent
          player_vehicles.apply_follow_angle_change(player, f_set, row, math.max(30, (f_set.arc_angle or 150) - 5))
        elseif element.name == AD.gui_vehicles_prefix .. "follow_angle_inc" then
          local row = element.parent
          player_vehicles.apply_follow_angle_change(player, f_set, row, math.min(360, (f_set.arc_angle or 150) + 5))
        end
      end
      AD.entered_function(AD.EMPTY_TAB, "leave", "follow stepper button clicked")
      return

    end

    
    if AD.prefixed(element.name, AD.gui_vehicles_prefix .. "set_") then
      local is_dec = string.sub(element.name, -4) == "_dec"
      local is_inc = string.sub(element.name, -4) == "_inc"
      if is_dec or is_inc then
        local base = string.sub(element.name, string.len(AD.gui_vehicles_prefix) + 1, -5)
        local cfg = SETTINGS_SLIDER_MAP[base]
        if cfg then
          local p_data, mode, target_val, g_type = resolve_formation_target(player, element)

          local cur
          if cfg.section == "formations" and mode ~= "all" then
            local eff = settings_data.get_effective_formation_settings(player, (mode == "model" and target_val), (mode == "type" and target_val) or g_type)
            cur = eff[cfg.key]
            if cur == nil and cfg.key == "spacing_tiles" then
              local v_size = settings_data.get_vehicle_size(target_val, player)
              cur = settings_data.compute_spacing(v_size, eff)
            end
          else
            local s = settings_data.get_player_settings(player)
            cur = (s and s[cfg.section] and s[cfg.section][cfg.key]) or cfg.min
          end

          local step_delta = cfg.btn_step or cfg.step or 1
          local raw_val = is_dec and (cur - step_delta) or (cur + step_delta)
          local val, str = format_setting_value(cfg, raw_val, element)

          save_formation_setting(player, p_data, mode, target_val, g_type, cfg.section, cfg.key, val)

          local row = element.parent
          if row and row.valid then
            local slider = row[AD.gui_vehicles_prefix .. base .. "_slider"]
            local lbl = row[AD.gui_vehicles_prefix .. base .. "_lbl"]
            if slider and slider.valid then slider.slider_value = val end
            if lbl and lbl.valid then lbl.caption = str end
          end
          if M.formation_preview and M.formation_preview.update_preview_slots then
            M.formation_preview.update_preview_slots(player, mode, target_val, g_type)
          end
          AD.entered_function(AD.EMPTY_TAB, "leave", "settings stepper clicked")
          return
        end
      end
    end

    local id  = AD.number_from_string(element.name, AD_gui.vehicles_id_pattern)
    local state = mod.vehicles[id]
    AD.show("state", state)
    local vehicle = state and state.entity
    AD.show("vehicle", vehicle)

    if not (vehicle and vehicle.valid) and id then
      vehicle = game.get_entity_by_unit_number(id)
      if vehicle and vehicle.valid then
        if not state and AD_vehicle and AD_vehicle.add_vehicle then
          state = AD_vehicle.add_vehicle({entity = vehicle, owner = player.index})
        end
        state = state or (mod.vehicles and mod.vehicles[id])
      end
    end

    if not (vehicle and vehicle.valid) then
      if state then
        AD.writeDebug("Removing invalid vehice from GUIs!")
        AD_vehicle.remove_vehicle(state)
      end
      AD.entered_function(AD.EMPTY_TAB, "leave", "not a valid vehicle")
      return
    end

    local p_data = player and player.valid and mod.player_data[player.index]
    if AD.prefixed(element.name, col_names.select) or AD.prefixed(element.name, AD.gui_vehicles_prefix .. "sel_btn_") then
      AD.writeDebug("%s clicked %s!", {AD.argprint(player), AD.argprint(element)})
      local is_already_selected = state and state.selected and
        (state.owner == player.index or state.GCKI_owned_by == player.index or AD_vehicle.vehicle_owner(state) == player)

      if is_already_selected then
        state.selected = nil
        if AD_vehicle and AD_vehicle.remove_vehicle_selected_rendering and vehicle and vehicle.valid then
          AD_vehicle.remove_vehicle_selected_rendering(vehicle)
        end
        AD_vehicle.remove_owner(state, {keep_gui = true, skip_camera = true, skip_minimap = true})
        if p_data and p_data.last_selected_units then
          p_data.last_selected_units[vehicle.unit_number] = nil
          if not next(p_data.last_selected_units) then p_data.last_selected_units = nil end
        end
        player_vehicles.update_vehicle_entry(player, state)
        local vehicle_list = player_vehicles.get_gui_table(player, {dont_create = true})
        if player_vehicles.update_master_header_controls then
          player_vehicles.update_master_header_controls(player, vehicle_list)
        end
      else
        local to_select = {vehicle}
        if event.shift then
          for _, v_s in pairs(mod.vehicles or {}) do
            if v_s.selected and (v_s.owner == player.index or v_s.GCKI_owned_by == player.index or AD_vehicle.vehicle_owner(v_s) == player) then
              if v_s.entity and v_s.entity.valid and v_s.entity ~= vehicle then
                table.insert(to_select, v_s.entity)
              end
            end
          end
        end
        if AD_player.select_vehicles(player.index, to_select) > 0 then
          AD.writeDebug("Give remote control to %s!", {AD.argprint(player)})
          AD_player.player_control(player)
        end
        player_vehicles.update_vehicle_entry(player, state or mod.vehicles[vehicle.unit_number])
        local vehicle_list = player_vehicles.get_gui_table(player, {dont_create = true})
        if player_vehicles.update_master_header_controls then
          player_vehicles.update_master_header_controls(player, vehicle_list)
        end
      end

    
    elseif AD.prefixed(element.name, col_names.locate) then
      AD.writeDebug("Locating vehicle %s for player %s", {vehicle.unit_number, player.name})
      if player and player.valid and vehicle and vehicle.valid then
        local ok = pcall(function()
          player.centered_on = vehicle
        end)
        if not ok then
          pcall(function()
            player.set_controller({
              type = defines.controllers.remote,
              surface = vehicle.surface,
              position = vehicle.position,
            })
            player.centered_on = vehicle
          end)
        end
      end

    
    elseif AD.prefixed(element.name, col_names.stop) then
      AD_vehicle.notify(state, {"AUTODRIVE-messages.stop"})
      AD_vehicle.reset_vehicle(state)
      if player_vehicles.refresh_activity_states then
        player_vehicles.refresh_activity_states(player)
      end

    else
      AD.writeDebug("Nothing to do for %s!", {AD.argprint(element)})
    end

    AD.entered_function("leave")
  end

  player_vehicles.on_gui_text_changed = function(event)
  end

  player_vehicles.on_gui_confirmed = function(event)
  end

  
  
  
  player_vehicles.on_gui_checked_state_changed = function(event)
    AD.entered_function({event})

    local element = event.element
    if not (element and element.valid) then return end

    if AD.prefixed(element.name, AD.gui_vehicles_prefix .. "form_") then
      player_vehicles.on_gui_click(event)
    end

    AD.entered_function("leave")
  end

  
  
  
  player_vehicles.on_gui_switch_state_changed = function(event)
    AD.entered_function({event})

    local element = event.element
    local clicked_switch_state = element and element.valid and element.switch_state
    AD.show("element.name", element.name)

    if not AD.prefixed(element.name, AD.gui_vehicles_prefix) then
      AD.entered_function(AD.EMPTY_TAB, "leave", "Nothing to do for "..AD.argprint(element).."!")
      return
    end

    if element.name == AD.gui_vehicles_prefix .. "master_follow_switch" then
      local player = AD.ascertain_player(event.player_index)
      if not (player and player.valid) then return end

      local p_veh = player.vehicle or (player.character and player.character.vehicle)
      local p_data = mod.player_data and mod.player_data[player.index]
      local is_on = (element.switch_state == "right")
      local count = 0
      local vehicle_list = player_vehicles.get_gui_table(player)
      local f_func = player_vehicles.is_vehicle_matching_filters

      if is_on then
        if vehicle_list and vehicle_list.valid then
          local follow_prefix = col_names.follow
          local cand_ids = {}
          for _, child in ipairs(vehicle_list.children) do
            if AD.prefixed(child.name, follow_prefix) then
              local v_id = AD.number_from_string(child.name, AD_gui.vehicles_id_pattern)
              if v_id then
                local v = (mod.vehicles and mod.vehicles[v_id] and mod.vehicles[v_id].entity) or game.get_entity_by_unit_number(v_id)
                if v and v.valid and v ~= p_veh and v.surface == player.surface and v.force.name == player.force.name then
                  table.insert(cand_ids, v_id)
                end
              end
            end
          end

          if AD_sensors and AD_sensors.follow and AD_sensors.follow.would_exceed_escort_limit
             and AD_sensors.follow.would_exceed_escort_limit(player.index, nil, cand_ids) then
            element.switch_state = "left"
            player.create_local_flying_text{
              text = {"AUTODRIVE-messages.escort-limit-exceeded", AD_sensors.follow.MAX_ESCORT_VEHICLES or 20},
              create_at_cursor = true,
              color = {r = 1, g = 0.25, b = 0.25}
            }
            player.play_sound{path = "utility/cannot_build"}
            AD.entered_function(AD.EMPTY_TAB, "leave", "escort limit reached")
            return
          end

          for _, v_id in ipairs(cand_ids) do
            local v = (mod.vehicles and mod.vehicles[v_id] and mod.vehicles[v_id].entity) or game.get_entity_by_unit_number(v_id)
            if v and v.valid and v ~= p_veh and v.surface == player.surface and v.force.name == player.force.name then
              local v_state = mod.vehicles and mod.vehicles[v_id]
              if not v_state and AD_vehicle and AD_vehicle.add_vehicle then
                v_state = AD_vehicle.add_vehicle({entity = v, owner = player.index}, {dont_publish = true})
              end
              v_state = v_state or (mod.vehicles and mod.vehicles[v_id])

              if v_state then
                v_state.follow = player.index
                count = count + 1
                if AD_vehicle and AD_vehicle.clear_vehicle_orders then
                  AD_vehicle.clear_vehicle_orders(v_state, { brake = false, keep_follow = true })
                else
                  v_state.follow_order = nil
                  v_state.trail_node_id = nil
                  v_state.path = nil
                  v_state.goal = nil
                end
                local is_taking_off = false
                if AD_vehicle and AD_vehicle.check_helicopter_takeoff then
                  is_taking_off = AD_vehicle.check_helicopter_takeoff(v, player, v_state)
                end
                if not is_taking_off and AD_sensors and AD_sensors.follow and AD_sensors.follow.check_follow then
                  AD_sensors.follow.check_follow(v_state)
                end
                if player_vehicles.update_vehicle_entry then
                  player_vehicles.update_vehicle_entry(player, v_state)
                end
              end
            end
          end
        end
      else
        for v_id, v_state in pairs(mod.vehicles or {}) do
          local v = v_state.entity
          if v and v.valid and v.force.name == player.force.name then
            if v_state.follow == player.index then
              if p_data and p_data.escort_order then
                p_data.escort_order[v_id] = nil
              end
              if AD_vehicle and AD_vehicle.clear_vehicle_orders then
                AD_vehicle.clear_vehicle_orders(v_state, { brake = true, clear_whole_convoy = true })
              else
                v_state.follow = nil
                v_state.follow_order = nil
                v_state.trail_node_id = nil
                v_state.path = nil
                v_state.goal = nil
                AD_vehicle.reset_vehicle(v_state)
              end
              if player_vehicles.update_vehicle_entry then
                player_vehicles.update_vehicle_entry(player, v_state)
              end
            end
          end
        end

        if p_data then
          p_data.escort_order = nil
          if p_data.trail_renderings then
            for _, r in ipairs(p_data.trail_renderings) do
              if r and r.valid then r.destroy() end
            end
            p_data.trail_renderings = nil
          end
        end
        local follow_cid = "follow_convoy_" .. player.index
        if mod.active_convoys and mod.active_convoys[follow_cid] then
          mod.active_convoys[follow_cid] = nil
        end
      end

      if is_on and count == 0 then
        player.create_local_flying_text({
          text = {"AUTODRIVE-messages.no-follow-vehicles-on-surface"},
          create_at_cursor = true,
        })
        element.switch_state = "left"
      end

      if player_vehicles.update_master_header_controls then
        player_vehicles.update_master_header_controls(player, vehicle_list)
      end

      AD.entered_function(AD.EMPTY_TAB, "leave", "master follow switch updated")
      return
    end

    local player = AD.ascertain_player(event.player_index)
    local id  = AD.number_from_string(element.name, AD_gui.vehicles_id_pattern)
    AD.show("GUI element id", id)
    local state = mod.vehicles and mod.vehicles[id]

    if not (state and state.entity and state.entity.valid) and id then
      local ent = game.get_entity_by_unit_number(id)
      if ent and ent.valid then
        if AD_vehicle and AD_vehicle.add_vehicle then
          state = AD_vehicle.add_vehicle({entity = ent, owner = player.index}, {dont_publish = true})
        end
        state = state or (mod.vehicles and mod.vehicles[id])
      end
    end

    if not (state and state.entity and state.entity.valid) then
      if state then
        AD.writeDebug("Must remove invalid vehicle %s from GUIs!", {state.id or id})
        AD_vehicle.remove_vehicle(state)
      else
        AD.writeDebug("Vehicle %s has no active state in mod.vehicles", {id})
        if element and element.valid then
          element.switch_state = "left"
        end
        if player and player.valid and player_vehicles and player_vehicles.remove_vehicle_from_gui and id then
          player_vehicles.remove_vehicle_from_gui(player, {{unit_number = id}})
        end
      end
      AD.entered_function(AD.EMPTY_TAB, "leave", "invalid vehicle")
      return
    end

    local vehicle_list = player_vehicles.get_gui_table(player)

    if AD.prefixed(event.element.name, col_names.follow) then
      local switch = (vehicle_list and vehicle_list[col_names.follow..id]) or element
      AD.show("switch", switch)

      if switch and switch.valid then
        local p_veh = player.vehicle or (player.character and player.character.vehicle)
        local p_data = mod.player_data and mod.player_data[player.index]
        local is_on = (clicked_switch_state == "right") or (element and element.valid and element.switch_state == "right") or (AD_gui.get_element_value(switch) == "right")

        if is_on then
          if p_veh and state.entity == p_veh then
            switch.switch_state = "left"
            player.create_local_flying_text{
              text = {"AUTODRIVE-messages.cannot-follow-self"},
              create_at_cursor = true,
            }
            AD.entered_function(AD.EMPTY_TAB, "leave", "cannot follow self")
            return
          end

          if state.entity.surface ~= player.surface then
            switch.switch_state = "left"
            player.create_local_flying_text{
              text = {"AUTODRIVE-messages.no-follow-vehicles-on-surface"},
              create_at_cursor = true,
            }
            AD.entered_function(AD.EMPTY_TAB, "leave", "different surface")
            return
          end

          if AD_sensors and AD_sensors.follow and AD_sensors.follow.would_exceed_escort_limit
             and AD_sensors.follow.would_exceed_escort_limit(player.index, nil, { state.id or (state.entity and state.entity.unit_number) }) then
            switch.switch_state = "left"
            player.create_local_flying_text{
              text = {"AUTODRIVE-messages.escort-limit-exceeded", AD_sensors.follow.MAX_ESCORT_VEHICLES or 20},
              create_at_cursor = true,
              color = {r = 1, g = 0.25, b = 0.25}
            }
            player.play_sound{path = "utility/cannot_build"}
            AD.entered_function(AD.EMPTY_TAB, "leave", "escort limit reached")
            return
          end

          AD.writeDebug("Switch position: right")
          state.follow = player.index

          if AD_vehicle and AD_vehicle.clear_vehicle_orders then
            AD_vehicle.clear_vehicle_orders(state, { brake = false, keep_follow = true })
          else
            state.follow_order = nil
            state.trail_node_id = nil
            state.path = nil
            state.goal = nil
          end

          local is_taking_off = false
          if AD_vehicle and AD_vehicle.check_helicopter_takeoff then
            is_taking_off = AD_vehicle.check_helicopter_takeoff(state.entity, player, state)
          end

          if not is_taking_off and AD_sensors and AD_sensors.follow and AD_sensors.follow.check_follow then
            AD_sensors.follow.check_follow(state)
          end

          player.create_local_flying_text{
            text = {"AUTODRIVE-messages.follow-started"},
            create_at_cursor = true,
          }
        else
          AD.writeDebug("Switch position: left")
          if p_data and p_data.escort_order then
            p_data.escort_order[id] = nil
          end

          if AD_vehicle and AD_vehicle.clear_vehicle_orders then
            AD_vehicle.clear_vehicle_orders(state, { brake = true, clear_whole_convoy = true })
          else
            state.follow = nil
            state.follow_order = nil
            state.trail_node_id = nil
            state.path = nil
            state.goal = nil
            AD_vehicle.reset_vehicle(state)
          end

          player.create_local_flying_text{
            text = {"AUTODRIVE-messages.follow-stopped"},
            create_at_cursor = true,
          }

          local any_following = false
          for _, st in pairs(mod.vehicles or {}) do
            if st.follow == player.index then
              any_following = true
              break
            end
          end
          if not any_following then
            if p_data then
              p_data.escort_order = nil
              if p_data.trail_renderings then
                for _, r in ipairs(p_data.trail_renderings) do
                  if r and r.valid then r.destroy() end
                end
                p_data.trail_renderings = nil
              end
            end
            local follow_cid = "follow_convoy_" .. player.index
            if mod.active_convoys and mod.active_convoys[follow_cid] then
              mod.active_convoys[follow_cid] = nil
            end
          end
        end

        if player_vehicles.update_master_header_controls then
          player_vehicles.update_master_header_controls(player, vehicle_list)
        end
        AD_gui.gui_vehicle_publish(state)
      end
    end

    AD.entered_function("leave")
  end

  
  
  
  player_vehicles.on_gui_elem_changed = function(event)
  end

  
  
  
  player_vehicles.on_gui_text_changed = function(event)
    local elem = event.element
    if not (elem and elem.valid) then return end

    if AD.prefixed(elem.name, AD.gui_vehicles_prefix .. "follow_") then
      local player = game.players[event.player_index]
      if not (player and player.valid) then return end
      local p_data = mod.player_data and mod.player_data[player.index]
      if not p_data then return end
      local card = elem.parent and elem.parent.parent
      local f_set = player_vehicles.get_active_follow_settings_for_edit and player_vehicles.get_active_follow_settings_for_edit(player, card) or (p_data and p_data.follow_settings)
      local val = tonumber(elem.text) or 1

      if elem.name == AD.gui_vehicles_prefix .. "follow_mid_text" then
        f_set.mid_dist = math.max(2, val)
      elseif elem.name == AD.gui_vehicles_prefix .. "follow_max_text" then
        f_set.max_dist = math.max(3, val)
      elseif elem.name == AD.gui_vehicles_prefix .. "follow_spacing_text" then
        f_set.vehicle_spacing = math.max(3, val)
      end
      return
    end
  end

  
  
  
  player_vehicles.on_gui_selected_tab_changed = function(event)
    local elem = event.element
    if not (elem and elem.valid and elem.name == "AD_vehicles_tabbed_pane") then return end
    local player = game.players[event.player_index]
    if not (player and player.valid) then return end

    local p_data = mod.player_data[player.index]
    if p_data then
      p_data.active_vehicles_tab = elem.selected_tab_index
    end

    if elem.selected_tab_index == 1 then
      if M.formation_preview and M.formation_preview.hide_preview_frame then
        M.formation_preview.hide_preview_frame(player)
      end
      if M.follow_tab and M.follow_tab.exit_config_mode then
        M.follow_tab.exit_config_mode(player)
      elseif M.follow_tab and M.follow_tab.clear_preview then
        M.follow_tab.clear_preview(player)
      end
      player_vehicles.init_gui(player)
    elseif elem.selected_tab_index == 2 then
      if M.formation_preview and M.formation_preview.hide_preview_frame then
        M.formation_preview.hide_preview_frame(player)
      end
      if p_data then
        p_data.follow_cfg_manual_select = nil
      end
      local pane_follow = elem["AD_follow_tab_pane"]
      if pane_follow and pane_follow.valid and M.follow_tab then
        M.follow_tab.populate_follow_tab(player, pane_follow)
      end
      if M.follow_tab and M.follow_tab.enter_config_mode then
        M.follow_tab.enter_config_mode(player)
      elseif M.follow_tab and M.follow_tab.update_preview then
        M.follow_tab.update_preview(player)
      end
    elseif elem.selected_tab_index == 3 then
      if M.follow_tab and M.follow_tab.exit_config_mode then
        M.follow_tab.exit_config_mode(player)
      elseif M.follow_tab and M.follow_tab.clear_preview then
        M.follow_tab.clear_preview(player)
      end
      local pane_formation = elem["AD_formation_tab_pane"]
      if pane_formation and pane_formation.valid and M.formation_tab and M.formation_tab.populate_formation_tab then
        M.formation_tab.populate_formation_tab(player, pane_formation)
      end
    else
      if M.formation_preview and M.formation_preview.hide_preview_frame then
        M.formation_preview.hide_preview_frame(player)
      end
      if M.follow_tab and M.follow_tab.exit_config_mode then
        M.follow_tab.exit_config_mode(player)
      elseif M.follow_tab and M.follow_tab.clear_preview then
        M.follow_tab.clear_preview(player)
      end
    end
  end

  
  
  
  local function sync_slider_row(card, prefix_key, new_val)
    if not (card and card.valid) then return end
    local row = card["row_" .. prefix_key]
    if not (row and row.valid) then return end
    local slider = row[AD.gui_vehicles_prefix .. prefix_key .. "_dist_slider"]
    local lbl = row[AD.gui_vehicles_prefix .. prefix_key .. "_dist_lbl"]
    if slider and slider.valid then slider.slider_value = new_val end
    if lbl and lbl.valid then lbl.caption = {"", tostring(new_val), {"AD-GUI.unit-tiles"}} end
  end

  player_vehicles.update_follow_status_row = function(player, card, is_overridden)
    local pane = card and card.parent
    local filter_card = pane and pane.follow_filter_frame
    local status_flow = filter_card and filter_card.follow_status_row
    if not (status_flow and status_flow.valid) then return end

    local lbl = status_flow.follow_status_lbl
    if lbl and lbl.valid then
      lbl.caption = {"AD-GUI.follow-status-custom"}
      lbl.style = "bold_label"
    end

    if is_overridden and not status_flow[AD.gui_vehicles_prefix .. "follow_reset_override"] then
      status_flow.add({
        type = "button",
        name = AD.gui_vehicles_prefix .. "follow_reset_override",
        caption = {"AD-GUI.follow-reset-override"},
        tooltip = {"AD-GUI.follow-reset-override-tt"},
        style = "tool_button",
        tags = { action = "reset_follow_override", is_global_tab = true },
      })
    end
  end

  player_vehicles.get_active_follow_settings_for_edit = function(player, card)
    mod.player_data = mod.player_data or {}
    mod.player_data[player.index] = mod.player_data[player.index] or {}
    local p_data = mod.player_data[player.index]

    local mode = p_data.follow_cfg_mode or "type"
    local val = p_data.follow_cfg_val or "ground"
    if mode == "all" then
      mode = "type"
      val = "ground"
    end
    local g_type = p_data.follow_cfg_group_type

    local is_draft = (p_data.in_follow_config == true)
    local models_tbl
    local types_tbl
    local base_set

    if is_draft then
      p_data.follow_settings_models_draft = p_data.follow_settings_models_draft or {}
      p_data.follow_settings_types_draft = p_data.follow_settings_types_draft or {}
      p_data.follow_settings_draft = p_data.follow_settings_draft or p_data.follow_settings or { min_dist = 1, mid_dist = 10, max_dist = 16, vehicle_spacing = 7, layout_mode = "arc", wing_angle_from = 45, wing_angle_to = 150 }
      models_tbl = p_data.follow_settings_models_draft
      types_tbl = p_data.follow_settings_types_draft
      base_set = p_data.follow_settings_draft
    else
      p_data.follow_settings_models = p_data.follow_settings_models or {}
      p_data.follow_settings_types = p_data.follow_settings_types or {}
      p_data.follow_settings = p_data.follow_settings or { min_dist = 1, mid_dist = 10, max_dist = 16, vehicle_spacing = 7, layout_mode = "arc", wing_angle_from = 45, wing_angle_to = 150 }
      models_tbl = p_data.follow_settings_models
      types_tbl = p_data.follow_settings_types
      base_set = p_data.follow_settings
    end

    local view_data = {
      follow_settings = base_set,
      follow_settings_types = types_tbl,
      follow_settings_models = models_tbl,
    }

    if mode == "model" and val ~= "all" then
      if not models_tbl[val] then
        local mtype = g_type or (AD_sensors and AD_sensors.follow and AD_sensors.follow.get_model_movement_type and AD_sensors.follow.get_model_movement_type(val, player)) or "ground"
        local eff = (AD_sensors and AD_sensors.follow and AD_sensors.follow.get_effective_settings and AD_sensors.follow.get_effective_settings(view_data, val, mtype)) or base_set
        models_tbl[val] = {
          min_dist = eff.min_dist,
          mid_dist = eff.mid_dist,
          max_dist = eff.max_dist,
          mid_auto = eff.mid_auto,
          vehicle_spacing = eff.vehicle_spacing or 7,
          wing_angle_from = eff.wing_angle_from,
          wing_angle_to = eff.wing_angle_to,
          layout_mode = eff.layout_mode or "arc",
          arc_side = eff.arc_side or "behind",
        }
        player_vehicles.update_follow_status_row(player, card, true)
      end
      return models_tbl[val]

    elseif mode == "type" and val ~= "all" then
      if not types_tbl[val] then
        local eff = (AD_sensors and AD_sensors.follow and AD_sensors.follow.get_effective_settings and AD_sensors.follow.get_effective_settings(view_data, nil, val)) or base_set
        types_tbl[val] = {
          min_dist = eff.min_dist,
          mid_dist = eff.mid_dist,
          max_dist = eff.max_dist,
          mid_auto = eff.mid_auto,
          vehicle_spacing = eff.vehicle_spacing or 7,
          wing_angle_from = eff.wing_angle_from,
          wing_angle_to = eff.wing_angle_to,
          layout_mode = eff.layout_mode or "arc",
          arc_side = eff.arc_side or "behind",
        }
        player_vehicles.update_follow_status_row(player, card, true)
      end
      return types_tbl[val]

    else
      local t_name = (mode == "type" and val ~= "all" and val) or "ground"
      if not types_tbl[t_name] then
        local eff = (AD_sensors and AD_sensors.follow and AD_sensors.follow.get_effective_settings and AD_sensors.follow.get_effective_settings(view_data, nil, t_name)) or {}
        types_tbl[t_name] = {
          mid_dist = eff.mid_dist or 11,
          max_dist = eff.max_dist or 15,
          mid_auto = (eff.mid_auto ~= false),
          vehicle_spacing = eff.vehicle_spacing or 8,
          wing_angle_from = eff.wing_angle_from or 40,
          wing_angle_to = eff.wing_angle_to or 140,
          layout_mode = eff.layout_mode or "arc",
          arc_side = eff.arc_side or "behind",
        }
      end
      return types_tbl[t_name]
    end
  end

  player_vehicles.apply_follow_dist_change = function(player, f_set, card, prefix_key, val)
    local is_auto = (f_set.mid_auto ~= false)
    local min_comm = (AD_sensors and AD_sensors.follow and AD_sensors.follow.get_commander_min_distance and AD_sensors.follow.get_commander_min_distance(2.5, f_set.vehicle_spacing or 7)) or math.max(4.0, (f_set.vehicle_spacing or 7) * 0.6 + 1.25)

    if prefix_key == "follow_mid" then
      if not is_auto then
        f_set.mid_dist = math.max(math.floor(min_comm + 0.5), val)
        sync_slider_row(card, "follow_mid", f_set.mid_dist)

        
        if f_set.mid_dist >= (f_set.max_dist or 16) then
          f_set.max_dist = math.min(50, f_set.mid_dist + 2)
          sync_slider_row(card, "follow_max", f_set.max_dist)
        end
      end

    elseif prefix_key == "follow_max" then
      f_set.max_dist = math.max(math.floor(min_comm + 2), val)
      sync_slider_row(card, "follow_max", f_set.max_dist)

      if is_auto then
        f_set.mid_dist = math.floor((min_comm + f_set.max_dist) / 2 + 0.5)
        sync_slider_row(card, "follow_mid", f_set.mid_dist)
      else
        
        if f_set.max_dist <= (f_set.mid_dist or 10) then
          f_set.mid_dist = math.max(math.floor(min_comm + 1), f_set.max_dist - 1)
          sync_slider_row(card, "follow_mid", f_set.mid_dist)
        end
      end

    elseif prefix_key == "follow_spacing" then
      f_set.vehicle_spacing = val
      sync_slider_row(card, "follow_spacing", val)

      if is_auto then
        local new_comm = (AD_sensors and AD_sensors.follow and AD_sensors.follow.get_commander_min_distance and AD_sensors.follow.get_commander_min_distance(2.5, val)) or math.max(4.0, val * 0.6 + 1.25)
        f_set.mid_dist = math.floor((new_comm + (f_set.max_dist or 16)) / 2 + 0.5)
        sync_slider_row(card, "follow_mid", f_set.mid_dist)
      end
    end

    if M.follow_tab and M.follow_tab.update_preview then
      M.follow_tab.update_preview(player)
    end
  end

  local function sync_wing_row(row, slider_name, lbl_name, new_val)
    if not (row and row.valid) then return end
    local slider = row[AD.gui_vehicles_prefix .. slider_name]
    local lbl = row[AD.gui_vehicles_prefix .. lbl_name]
    if slider and slider.valid then slider.slider_value = new_val end
    if lbl and lbl.valid then lbl.caption = {"", tostring(new_val), {"AD-GUI.unit-degrees"}} end
  end

  player_vehicles.apply_follow_wing_from_change = function(player, f_set, card, val)
    val = math.max(0, math.min(180, val))
    f_set.wing_angle_from = val
    if (f_set.wing_angle_to or 150) < val then
      f_set.wing_angle_to = val
      if card and card.valid and card["row_wing_to"] then
        sync_wing_row(card["row_wing_to"], "follow_wing_to_slider", "follow_wing_to_lbl", val)
      end
    end
    if card and card.valid and card["row_wing_from"] then
      sync_wing_row(card["row_wing_from"], "follow_wing_from_slider", "follow_wing_from_lbl", val)
    end
    if M.follow_tab and M.follow_tab.update_preview then
      M.follow_tab.update_preview(player)
    end
  end

  player_vehicles.apply_follow_wing_to_change = function(player, f_set, card, val)
    val = math.max(0, math.min(180, val))
    f_set.wing_angle_to = val
    if (f_set.wing_angle_from or 45) > val then
      f_set.wing_angle_from = val
      if card and card.valid and card["row_wing_from"] then
        sync_wing_row(card["row_wing_from"], "follow_wing_from_slider", "follow_wing_from_lbl", val)
      end
    end
    if card and card.valid and card["row_wing_to"] then
      sync_wing_row(card["row_wing_to"], "follow_wing_to_slider", "follow_wing_to_lbl", val)
    end
    if M.follow_tab and M.follow_tab.update_preview then
      M.follow_tab.update_preview(player)
    end
  end

  local function sync_angle_row(row, new_val)
    if not (row and row.valid) then return end
    local slider = row[AD.gui_vehicles_prefix .. "follow_angle_slider"]
    local lbl = row[AD.gui_vehicles_prefix .. "follow_angle_lbl"]
    if slider and slider.valid then slider.slider_value = new_val end
    if lbl and lbl.valid then lbl.caption = {"", tostring(new_val), {"AD-GUI.unit-degrees"}} end
  end

  player_vehicles.apply_follow_angle_change = function(player, f_set, row, val)
    val = math.max(30, math.min(360, val))
    f_set.arc_angle = val
    sync_angle_row(row, val)
    if M.follow_tab and M.follow_tab.update_preview then
      M.follow_tab.update_preview(player)
    end
  end

  
  
  
  player_vehicles.on_gui_value_changed = function(event)
    local elem = event.element
    if not (elem and elem.valid) then return end
    local player = game.players[event.player_index]
    if not (player and player.valid) then return end

    if AD.prefixed(elem.name, AD.gui_vehicles_prefix .. "set_") and string.sub(elem.name, -7) == "_slider" then
      local base = string.sub(elem.name, string.len(AD.gui_vehicles_prefix) + 1, -8)
      local cfg = SETTINGS_SLIDER_MAP[base]
      if cfg then
        local raw_val = elem.slider_value
        local val, str = format_setting_value(cfg, raw_val, elem)
        local p_data, mode, target_val, g_type = resolve_formation_target(player, elem)
        save_formation_setting(player, p_data, mode, target_val, g_type, cfg.section, cfg.key, val)

        local row = elem.parent
        if row and row.valid then
          local lbl = row[AD.gui_vehicles_prefix .. base .. "_lbl"]
          if lbl and lbl.valid then lbl.caption = str end
        end
        if M.formation_preview and M.formation_preview.update_preview_slots then
          M.formation_preview.update_preview_slots(player, mode, target_val, g_type)
        end
        return
      end
    end

    mod.player_data = mod.player_data or {}
    mod.player_data[player.index] = mod.player_data[player.index] or {}
    local p_data = mod.player_data[player.index]
    local val = math.floor(elem.slider_value + 0.5)
    local parent = elem.parent
    local card = parent and parent.parent
    local f_set = player_vehicles.get_active_follow_settings_for_edit and player_vehicles.get_active_follow_settings_for_edit(player, card) or (p_data and p_data.follow_settings)

    if elem.name == AD.gui_vehicles_prefix .. "follow_mid_dist_slider" then
      player_vehicles.apply_follow_dist_change(player, f_set, card, "follow_mid", val)
    elseif elem.name == AD.gui_vehicles_prefix .. "follow_max_dist_slider" then
      player_vehicles.apply_follow_dist_change(player, f_set, card, "follow_max", val)
    elseif elem.name == AD.gui_vehicles_prefix .. "follow_spacing_dist_slider" then
      player_vehicles.apply_follow_dist_change(player, f_set, card, "follow_spacing", val)
    elseif elem.name == AD.gui_vehicles_prefix .. "follow_wing_from_slider" then
      player_vehicles.apply_follow_wing_from_change(player, f_set, card, val)
    elseif elem.name == AD.gui_vehicles_prefix .. "follow_wing_to_slider" then
      player_vehicles.apply_follow_wing_to_change(player, f_set, card, val)
    elseif elem.name == AD.gui_vehicles_prefix .. "follow_angle_slider" then
      player_vehicles.apply_follow_angle_change(player, f_set, parent, val)
    end
  end

  
  
  
  player_vehicles.on_gui_location_changed = function(event)
    AD.entered_function({event})
    local elem = event.element
    if elem and elem.valid and elem.name == gui_names.frames.main then
      local player = AD.ascertain_player(event.player_index)
      if player and player.valid and M.formation_preview and M.formation_preview.sync_dock_location then
        M.formation_preview.sync_dock_location(player)
      end
    end
    AD.entered_function("leave")
  end
end
