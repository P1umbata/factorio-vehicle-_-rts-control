return function(common_events)
  local helper = common_events.helper or {}
  common_events.helper = helper

  local additional_event_filters = {}

  
  
  
  helper.add_optional_event = function(event_id, event_handler)
    AD.entered_function({event_id, event_handler})

    local name = (type(event_id) == "string") and event_id or AD.event_names[event_id]
    script.on_event(event_id, event_handler)
    AD.show("name", name)
    mod.enable_optional_events = mod.enable_optional_events or {}
    mod.enable_optional_events[name] = true
    AD.writeDebug("Enabled event %s.", {name})
  end

  helper.enable_optional_events = function(event_list)
    AD.entered_function({event_list})

    event_list = type(event_list) == "table" and event_list or {event_list}

    local id, handler

    for e, e_name in pairs(event_list or AD.EMPTY_TAB) do
      if type(e) == "string" and type(e_name) == "function" then
        AD.writeDebug("Event for custom-input!")
        id, handler = e, e_name
      elseif type(e) == "number" and type(e_name) == "string" then
        AD.writeDebug("Regular optional event!")
        id, handler = defines.events[e_name], common_events[e_name]
      else
        AD.writeDebug("Invalid format!")
        local msg = ( type(e) ~= "number" and type(e) ~= "string" and
                        string.format("%s is not a number or string!", e) ) or
                    ( type(e_name) ~= "string" and type(e_name) ~= "function" and
                        string.format("%s is not a string or function!", e_name) )
        error(msg)
      end

      helper.add_optional_event(id, handler)
    end

    AD.entered_function("leave")
  end

  helper.disable_optional_events = function(event_list)
    AD.entered_function({event_list})

    AD.assert(event_list, {"table", "number", "string"})
    event_list = type(event_list) == "table" and event_list or {event_list}

    local id, name, is_string

    AD.writeDebugNewBlock("Does mod.enable_optional_events exist?")
    if mod.enable_optional_events then
      AD.writeDebug("Yes!")
      for e, event in pairs(event_list) do
        is_string = (type(event) == "string")
        id = is_string and defines.events[event] or event
        name = is_string and event or AD.event_names[event]

        script.on_event(id, nil)
        mod.enable_optional_events[name] = nil
        AD.writeDebug("Disabled handler for event \"%s\"", {name})
      end
    else
      AD.writeDebug("No!")
    end

    AD.entered_function("leave")
  end

  helper.check_optional_events = function()
    AD.entered_function()
    AD.show("mod.enable_optional_events", mod.enable_optional_events)
    for e_name, e_state in pairs(mod.enable_optional_events or AD.EMPTY_TAB) do
      if e_state then
        helper.add_optional_event(defines.events[e_name], common_events[e_name])
      end
    end
    AD.entered_function("leave")
  end

  helper.is_on_tick_needed = function()
    
    if mod.vehicles and next(mod.vehicles) then return true end
    
    if mod.path_engine_queue and next(mod.path_engine_queue) then return true end
    
    if mod.bouncing_other and next(mod.bouncing_other) then return true end
    
    if mod.players_with_remote and next(mod.players_with_remote) then return true end
    if mod.player_cursor_renders and next(mod.player_cursor_renders) then return true end
    
    if mod.rescue_scan_queue and next(mod.rescue_scan_queue) then return true end
    return false
  end

  helper.need_gui_events = function()
    AD.entered_function()

    local keep_events = helper.is_on_tick_needed()
    AD.show("keep_events after checking is_on_tick_needed", keep_events)

    if not keep_events then
      for p, p_data in pairs(mod.player_data) do
        if p_data.show_on_map or p_data.show_on_camera then
          AD.writeDebug("Player %s still needs events for %s!", {p, p_data.show_on_map and "map" or "camera"})
          keep_events = true
          break
        end
      end
    end
    AD.show("keep_events after checking mod.player_data", keep_events)

    if keep_events then
      AD.writeDebug("Must keep events!")
      helper.enable_optional_events(AD_event_lists.optional_events)
    else
      
      AD.writeDebugNewBlock("Disabling optional events!")
      AD_events.helper.disable_optional_events(AD_event_lists.optional_events)
    end

    AD.entered_function("leave")
  end

  helper.get_custom_events_other_mods = function()
    AD.entered_function()

    local function listen_to_event(event_name)
      for e, e_name in pairs(AD_event_lists.custom_events_other_mods) do
        if e_name == event_name then
          return true
        end
      end
    end

    local function check_mod_events(events, mod_name)
      for e_name, e in pairs(events or AD.EMPTY_TAB) do
        if listen_to_event(e_name) then
          AD.writeDebug("Adding custom event \"%s\" from %s to AD.event_names!", {e_name, mod_name or "unknown mod"})
          AD.event_names[e] = e_name
          AD.writeDebug("Registering handler for event \"%s\"!", {e_name})
          script.on_event(e, common_events[e_name])
        end
      end
    end

    local mod_map = {
      ["SpidertronWeaponSwitcher"] = {
        interface = "SpidertronWeaponSwitcher",
        get_list = "get_events"
      },
      ["CustomColor"] = {
        interface = "CustomColor",
        get_list = "get_event",
      },
    }

    local events
    for mod_name, mod_data in pairs(mod_map) do
      if script.active_mods[mod_name] then
        AD.writeDebug("Looking for custom events of %s!", {AD.enquote(mod_name)})
        events = AD.remote_call(mod_data.interface, mod_data.get_list)
        check_mod_events(events, mod_name)
      end
    end

    AD.entered_function("leave")
  end

  helper.update_optional_events_list = function(flags)
    AD.entered_function({flags})

    AD.assert(flags, {"table", "nil"}, "table of flags, or nil")
    local dont_create = flags and flags.dont_create
    local enable_gui, enable_selectiontool

    AD.writeDebugNewBlock("Try to initialize force data?")
    if dont_create then
      AD.writeDebug("No: forbidden by flag!")
    else
      AD.writeDebug("Yes!")
      local passon_flags = { ignore_events = true }
      AD_force.init_force_data(passon_flags)
    end
    AD.show("mod.force_data", mod.force_data)

    AD.writeDebugNewBlock("Enable events for selection tool?")
    for f_name, f_data in pairs(mod.force_data) do
      AD.writeDebug("Does force %s need selection tool events?", {AD.enquote(f_name)})
      if f_data.enable_selectiontool then
        AD.writeDebug("Yes: breaking out of loop!")
        enable_selectiontool = true
        break
      else
        AD.writeDebug("No!")
      end
    end

    AD.writeDebugNewBlock("Enable events for GUI?")
    for f_name, f_data in pairs(mod.force_data) do
      AD.writeDebug("Does force %s need GUI events?", {AD.enquote(f_name)})
      if f_data.show_gui then
        AD.writeDebug("Yes: breaking out of loop!")
        enable_gui = true
        break
      else
        AD.writeDebug("No!")
      end
    end
    AD.show("enable_selectiontool", enable_selectiontool)
    AD.show("enable_gui", enable_gui)

    AD.writeDebugNewBlock("Do any forces need GUI events?")
    if enable_gui then
      AD.writeDebug("Yes!")
    else
      AD.writeDebug("No: looking for players who still need them!")
      for p, p_data in pairs(mod.player_data) do
        if p_data.show_on_camera or p_data.show_on_map then
          enable_gui = true
          AD.writeDebug("Need events for player %s!", {p})
          break
        end
      end
    end

    AD.writeDebugNewBlock("Try to enable selection-tool events?")
    if enable_selectiontool then
      AD.writeDebug("Yes!")
      helper.enable_optional_events(AD_event_lists.selectiontool_events)
    else
      AD.writeDebug("No: trying to disable them!")
      helper.disable_optional_events(AD_event_lists.selectiontool_events)
    end

    
    helper.enable_optional_events(AD_event_lists.gui_events)
    if helper.is_on_tick_needed() then
      AD.writeDebugNewBlock("Trying to enable optional events!")
      helper.enable_optional_events(AD_event_lists.optional_events)
    else
      AD.writeDebugNewBlock("Trying to disable optional events!")
      helper.disable_optional_events(AD_event_lists.optional_events)
    end

    AD.entered_function("leave")
  end

  helper.register_custom_events = function()
    AD.entered_function()

    if AD.is_debug then
      AD.writeDebug("Debugging mode is on. Do we have custom events?")
      for c, c_name in pairs(AD.custom_events) do
        script.on_event(c_name, function(event)
          AD.entered_event(event)
          AD.entered_event({name = event.name}, "leave")
        end)
        AD.writeDebug("Enabled custom event \"%s\".", {c_name})
      end
    end

    AD.entered_function("leave")
  end

  helper.make_event_filters = function()
    AD.entered_function()
    local ret = {}
    for proto_type, protos in pairs(mod.prototypes.vehicles.map or AD.EMPTY_TAB) do
      AD.show(proto_type, protos)
      for proto_name, p in pairs(protos) do
        table.insert(ret, {filter = "name", name = proto_name})
      end
    end
    table.insert(ret, {filter = "name", name = AD.waypoint_marker_name})
    AD.show("ret", ret)
    AD.entered_function("leave")
    return ret
  end

  helper.set_event_filters = function()
    AD.entered_function()

    if not (mod.prototypes.vehicles and mod.prototypes.vehicles.event_filters) then
      AD.entered_function(AD.EMPTY_TAB, "leave", "Found no table for event filters!")
      return
    elseif not next(mod.prototypes.vehicles.event_filters) then
      AD.entered_function(AD.EMPTY_TAB, "leave", "No event filters yet!")
      return
    end
    AD.show("mod.prototypes.vehicles", mod.prototypes.vehicles)

    local id, use_filters
    for e, event in pairs(AD_event_lists.filterable_vehicle_events) do
      id = defines.events[event]
      if script.get_event_handler(id) then
        AD.writeDebugNewBlock("Add additional filters to event %s?", {AD.enquote(event)})
        if additional_event_filters[event] and next(additional_event_filters[event]) then
          AD.writeDebug("Yes: creating temporary filter list!")
          use_filters = table.deepcopy(mod.prototypes.vehicles.event_filters)
          for f, filter in pairs(additional_event_filters[event]) do
            AD.writeDebug("Adding additional filter %s: %s", {f, filter}, "line")
            table.insert(use_filters, filter)
          end
        else
          AD.writeDebug("No!")
          use_filters = mod.prototypes.vehicles.event_filters
        end
        AD.show("use_filters", use_filters)
        AD.writeDebug("Adding filters to event \"%s\".", {event})
        script.set_event_filter(id, use_filters)
      end
    end

    AD.entered_function("leave")
  end

  helper.add_to_event_skiplist = function(event_name, identifier)
    AD.entered_function({event_name, identifier})
    mod.skip_events = mod.skip_events or {}
    mod.skip_events[event_name] = mod.skip_events[event_name] or {}
    mod.skip_events[event_name][identifier] = true
    AD.writeDebug("Added mod.skip_events[%s][%s]!", {AD.argprint(event_name), identifier})
  end

  helper.remove_from_event_skiplist = function(event_name, identifier)
    AD.entered_function({event_name, identifier})
    if helper.check_event_skiplist(event_name, identifier) then
      mod.skip_events[event_name][identifier] = nil
      AD.writeDebug("Removed mod.skip_events[%s][%s]!", {AD.argprint(event_name), identifier})
      if not next (mod.skip_events[event_name]) then
        mod.skip_events[event_name] = nil
        AD.writeDebug("Removed mod.skip_events[%s]!", {AD.argprint(event_name)})
        if not next(mod.skip_events) then
          mod.skip_events = nil
          AD.writeDebug("Removed mod.skip_events!")
        end
      end
    end
  end

  helper.check_event_skiplist = function(event_name, identifier)
    AD.entered_function({event_name, identifier})
    return mod.skip_events and mod.skip_events[event_name] and
            mod.skip_events[event_name][identifier]
  end

  
  
  
  common_events.on_init = function(event)
    if event then
      AD.entered_event(event)
    else
      AD.entered_function()
    end

    mod = storage

    mod.sep_index = nil
    mod.base_friction = mod.base_friction or {}
    for k in pairs(mod.base_friction) do
      if type(k) == "number" then
        mod.base_friction[k] = nil
      end
    end
    mod.native_logistics_vehicles = mod.native_logistics_vehicles or {}

    if AD_player and AD_player.purge_all_cursor_renderings then
      AD_player.purge_all_cursor_renderings()
    elseif AD_player and AD_player.clear_cursor_icons and mod.player_cursor_renders then
      for p, _ in pairs(mod.player_cursor_renders) do
        AD_player.clear_cursor_icons(p)
      end
    end

    local function init_table(tab_name)
      AD.assert(tab_name, "string")
      if not mod[tab_name] then
        mod[tab_name] = {}
        AD.writeDebug("Initialized mod.%s", {tab_name})
        return true
      else
        AD.writeDebug("Reusing mod.%s", {tab_name})
      end
    end

    AD.writeDebugNewBlock("Clearing prototype list!")
    mod.prototypes = {}

    AD.writeDebugNewBlock("Creating table for quality prototypes!")
    mod.prototypes.quality = {}
    for q_name, quality in pairs(prototypes.quality) do
      mod.prototypes.quality[q_name] = true
    end

    AD.writeDebugNewBlock("Creating table for item prototypes!")
    mod.prototypes.items = {}
    do
      local items = mod.prototypes.items
      items.fuel_cats = AD_prototypes.get_fuel_cats_items{}
    end

    AD.writeDebugNewBlock("Creating table for vehicle prototypes!")
    mod.prototypes.vehicles = mod.prototypes.vehicles or {}
    do
      local vehicles = mod.prototypes.vehicles
      vehicles.map = AD_prototypes.get_vehicle_prototypes_map()
      AD.writeDebug("Initialized mod.prototypes.vehicles.map")
      vehicles.event_filters = helper.make_event_filters()
      helper.set_event_filters()
    end

    mod.prototypes.fuel_modifiers = {}
    mod.prototypes.tiles = {}

    mod.prototypes.unlock_techs = {}
    do
      local t_protos = prototypes.technology
      local t_proto
      for t, tech_name in pairs(AD.unlock_tech_map) do
        t_proto = t_protos[tech_name]
        if t_proto and t_proto.valid and not t_proto.hidden then
          mod.prototypes.unlock_techs[tech_name] = tech_name
        elseif mod.prototypes.unlock_techs[tech_name] then
          mod.prototypes.unlock_techs[tech_name] = nil
        end
      end
    end

    init_table("vehicles")
    init_table("rescue_scan_queue")
    init_table("active_rescue_slots")

    if init_table("named_vehicles") then
      mod.named_vehicles.by_id = {}
      mod.named_vehicles.by_name = {}
    end

    if init_table("vehicle_groups") then
      mod.vehicle_groups.manual = {}
      mod.vehicle_groups.radio = SHORTWAVE and {} or nil
    elseif mod.vehicle_groups.radio and not SHORTWAVE then
      mod.vehicle_groups.radio = nil
    end

    init_table("vehicles_orig_color")
    init_table("controlled_vehicles")
    init_table("player_data")
    init_table("force_data")
    init_table("player_copied_vehicle")

    AD_force.get_force_vehicles()

    init_table("path_requests")
    init_table("path_renderings")
    init_table("active_convoys")
    init_table("convoy_trunk_requests")
    init_table("convoy_entry_requests")
    init_table("convoy_exit_requests")
    init_table("formation_tasks")
    init_table("waypoint_markers")
    init_table("waypoint_networks")

    if SHORTWAVE then
      init_table("radio_channels")
      mod.radio_channels = {}
      local force
      local SW_data = AD.remote_call(AD.shortwave_interface_name, "get_relays")
      for f, f_data in pairs(SW_data and SW_data.teams or AD.EMPTY_TAB) do
        force = AD.ascertain_force(f)
        mod.radio_channels[force.name] = mod.radio_channels[force.name] or {}
        for channel, link in pairs(f_data) do
          mod.radio_channels[force.name][channel] = link.valid and link or nil
        end
      end
    elseif mod.radio_channels then
      AD.writeDebug("No: must remove mod.radio_channels!")
    end

    init_table("enable_optional_events")
    init_table("enable_optional_custom_inputs")

    if not event then
      helper.update_optional_events_list()
    end

    AD.get_startup_settings()
    AD.get_global_settings()
    if game and game.map_settings and game.map_settings.path_finder then
      game.map_settings.path_finder.general_entity_subsequent_collision_penalty = 40
    end
    helper.register_custom_events()
    helper.check_optional_events()

    if next(AD_event_lists.custom_events_other_mods) then
      for e, e_name in pairs(AD_event_lists.custom_events_other_mods) do
        script.on_event(e_name, common_events[e_name])
      end
    end

    if AD.hide_formation_preview_surface then
      AD.hide_formation_preview_surface()
    end

    if AD.clear_formation_preview_entities then
      AD.clear_formation_preview_entities()
    end

    if not event then
      AD_cleanup.cleanup_all_vehicle_lists({keep_gui = true, ignore_GCKI = true})
      if not (AD.is_vehicle_recolor_enabled and AD.is_vehicle_recolor_enabled()) and AD_vehicle and AD_vehicle.restore_all_orig_colors then
        AD_vehicle.restore_all_orig_colors()
      end
      AD_custom_input.helper.check_optional_events()

      local vehicle
      for s, state in pairs(mod.vehicles or AD.EMPTY_TAB) do
        vehicle = state.entity
        state.occupants = AD_vehicle.get_occupants(vehicle)
      end

      for p, player in pairs(game.players) do
        if player.valid then
          if player.gui.screen[AD_gui_names.vehicles.frames.main] then
            player.gui.screen[AD_gui_names.vehicles.frames.main].destroy()
          end
        end
      end
    end

    if event then
      AD.entered_event(event, "leave")
    else
      AD.entered_function("leave")
    end
  end

  
  
  
  common_events.on_load = function(event)
    AD.entered_event(event)
    mod = storage

    
    if mod.prototypes and mod.prototypes.vehicles and
        mod.prototypes.vehicles.event_filters then
      AD.writeDebug("Attaching filters to vehicle events!")
      helper.set_event_filters()
    end

    helper.check_optional_events()
    helper.register_custom_events()

    for e, e_name in pairs(AD_event_lists.custom_events_other_mods) do
      script.on_event(e_name, common_events[e_name])
    end

    AD_custom_input.helper.register_optional_custom_input_events()
    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_configuration_changed = function(event)
    AD.entered_event(event)
    common_events.on_init()

    if AD_player and AD_player.purge_all_cursor_renderings then
      AD_player.purge_all_cursor_renderings()
    end

    if event.mod_changes[GCKI_NAME] and not GCKI then
      local UnminableVehicles = settings.global["unminable_vehicles_make_unminable"]
      local unminable = (script.active_mods["unminable-vehicles"] and true) or
                        (UnminableVehicles and UnminableVehicles.value)
      local vehicles
      for s, surface in pairs(game.surfaces) do
        vehicles = surface.find_entities_filtered({type = AD.vehicle_types})
        for v, vehicle in ipairs(vehicles) do
          if not (vehicle.active and vehicle.operable and vehicle.minable) then
            vehicle.active = true
            vehicle.operable = true
            vehicle.minable = not unminable
          end
        end
      end

      for s, state in pairs(mod.vehicles) do
        state.GCKI_locked_by = nil
        state.GCKI_owned_by = nil
      end
    end

    do
      local vehicles = {}
      local vehicle
      for v, v_data in pairs(mod.vehicles) do
        vehicle = v_data.entity
        if vehicle and vehicle.valid then
          if vehicle.type == "car" then
            table.insert(vehicles, v_data.entity)
          end
        end
      end

      if next(vehicles) then
        AD.remote_call("CustomColor", "block_vehicle", vehicles, script.mod_name)
      end
    end

    for p, player in pairs(game.players) do
      if player.valid then
        if player.gui.screen[AD_gui_names.vehicles.frames.main] then
          player.gui.screen[AD_gui_names.vehicles.frames.main].destroy()
        end
        if player.connected then
          AD_player.init_player(player)
          mod.player_data[p].initialized = true
        end
      end
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  local settings_other_mods = {
    GCKI = {
      ["GCKI-render_color"] = true,
      ["GCKI-change-force_player-keeps-vehicles"] = true,
    },
    ["SchallTankWoodcutting-autodrive-fix"] = {
      ["Schall-TW-woodcutting-enable"] = true,
      ["Schall-TW-rockcrushing-enable"] = true,
    },
  }

  common_events.on_runtime_mod_setting_changed = function(event)
    AD.entered_event(event)

    local proceed
    if AD.prefixed(event.setting, "autodrive-") then
      proceed = true
    else
      for mod_name, mod_settings in pairs(settings_other_mods) do
        if script.active_mods[mod_name] then
          for s_name, s in pairs(mod_settings) do
            if event.setting == s_name then
              proceed = mod_name
              break
            end
          end
          if proceed then break end
        end
      end
      if not proceed then
        AD.entered_event(event, "leave", "nothing to do for "..event.setting)
        return
      end
    end

    mod.settings = mod.settings or {}

    if event.setting_type == "runtime-global" then
      if mod.settings.last_global_setting_changed ~= game.tick then
        AD.get_global_settings()
        mod.settings.last_global_setting_changed = game.tick
        if event.setting == "autodrive-vehicle-recolor" and not mod.settings.vehicle_recolor then
          if AD_vehicle and AD_vehicle.restore_all_orig_colors then
            AD_vehicle.restore_all_orig_colors()
          end
        end
        if event.setting == "autodrive-visual-show-selection-frame" and not mod.settings.visual_show_selection_frame then
          for p, _ in pairs(game.players) do
            if AD_player and AD_player.clear_selection_frames then
              AD_player.clear_selection_frames(p)
            end
          end
        end
        if event.setting == "autodrive-visual-show-status-ring" and not mod.settings.visual_show_status_ring then
          for _, st in pairs(mod.vehicles or {}) do
            if AD_sensors and AD_sensors.thought and AD_sensors.thought.destroy_thought then
              AD_sensors.thought.destroy_thought(st)
            else
              if st and st.thought_circle and st.thought_circle.valid then
                st.thought_circle.destroy()
                st.thought_circle = nil
              end
              if st and st.thought_corners and AD_sensors and AD_sensors.thought and AD_sensors.thought.destroy_corners then
                st.thought_corners = AD_sensors.thought.destroy_corners(st.thought_corners)
              end
              st.last_thought_status = nil
            end
          end
        end
        if event.setting == "autodrive-visual-show-stuck-arcs" and not mod.settings.visual_show_stuck_arcs then
          for _, st in pairs(mod.vehicles or {}) do
            if st and st.stuck_gauge_ids then
              for _, rid in ipairs(st.stuck_gauge_ids) do
                if rid and rid.valid then
                  rid.destroy()
                end
              end
              st.stuck_gauge_ids = nil
            end
          end
        end
        if (event.setting == "autodrive-path-color" or event.setting == "autodrive-path-line-thickness") and mod.players_with_remote then
          for p_idx, _ in pairs(mod.players_with_remote) do
            local pl = AD.ascertain_player(p_idx)
            if pl and pl.valid and AD_vehicle and AD_vehicle.update_escort_lines then
              AD_vehicle.update_escort_lines(pl)
            end
          end
        end
      end
    else
      if mod.settings.last_player_setting_changed ~= game.tick then
        AD_player.get_user_settings(event.player_index)
        if event.setting == "autodrive-render-color" or event.setting == "GCKI-render_color" then
          AD_vehicle.set_render_text_color(event.player_index)
        end
        mod.settings.last_player_setting_changed = game.tick
      end
    end

    AD.entered_event(event, "leave")
  end
end
