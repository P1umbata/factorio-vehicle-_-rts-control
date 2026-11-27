return function(common_events)
  local helper = common_events.helper

  
  
  
  common_events.on_force_created = function(event)
    AD.entered_event(event)

    if AD.hide_formation_preview_surface then
      AD.hide_formation_preview_surface(nil, event.force)
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_force_reset = function(event)
    AD.entered_event(event)

    local force = event.force
    if AD.hide_formation_preview_surface then
      AD.hide_formation_preview_surface(nil, force)
    end
    local f_data = mod.force_data[force.name]

    AD.writeDebugNewBlock("Do we have force data?")
    if f_data then
      AD.writeDebug("Yes!")
      f_data.researched = nil
      f_data.enable_selectiontool = nil
      f_data.show_gui = nil

      if not next(f_data) then
        mod.force_data[force.name] = nil
      end

      AD.writeDebugNewBlock("Are any players on %s?", {AD.argprint(force)})
      if next(force.players) then
        AD.writeDebug("Yes: removing GUIs of all force players!")
        AD_gui.remove_guis(force)
      else
        AD.writeDebug("No!")
      end

      AD.writeDebugNewBlock("Updating optional events!")
      helper.update_optional_events_list()
    else
      AD.writeDebug("No!")
    end

    AD.entered_event(event, "leave")
  end


  
  
  
  common_events.on_forces_merging = function(event)
    AD.entered_event(event)

    local old_force = event.source
    local new_force = event.destination
    local old_data = mod.force_data[old_force.name]
    local new_data = mod.force_data[new_force.name]
    AD.show("old_force", old_force)
    AD.show("old_data", old_data)
    AD.show("new_force", new_force)
    AD.show("new_data", new_data)

    AD.writeDebugNewBlock("Initialize data for new force?")
    if new_data then
      AD.writeDebug("No: already have data for %s!", {AD.argprint(new_force)})
    else
      AD.writeDebug("Yes!")
      local passon_flags = {
        ignore_players = true,
        ignore_vehicles = old_data and old_data.vehicles and next(old_data.vehicles) and true or nil,
        ignore_events = true,
      }
      AD_force.init_force_data(new_force, passon_flags)
      new_data = mod.force_data[new_force.name]
    end

    AD.writeDebugNewBlock("Do we have data for old and new force?")
    if old_data and new_data then
      AD.writeDebug("Yes!")
      new_data.new_players = {}
      for p, player in pairs(old_force.connected_players) do
        new_data.new_players[player.index] = player
      end

      AD.writeDebugNewBlock("Create temporary lists for vehicles and groups?")
      if old_data.vehicles and next(old_data.vehicles) then
        AD.writeDebug("Yes: creating temporary list of vehicles changing to %s!", {AD.argprint(new_force)})
        new_data.new_vehicles = table.deepcopy(old_data.vehicles)

        AD.writeDebugNewBlock("Creating temporary list of vehicle groups of %s!", {AD.argprint(old_force)})
        new_data.new_vehicle_groups = {}
        local store_groups = new_data.new_vehicle_groups
        local groups = mod.vehicle_groups or AD.EMPTY_TAB
        local old_name = old_force.name

        for c, category in pairs({"manual", "radio"}) do
          if groups[category] and groups[category][old_name] then
            AD.writeDebugNewBlock("Adding data of %s groups!", {category})
            store_groups[category] = table.deepcopy(groups[category][old_name])
          end
        end

        AD.writeDebugNewBlock("Keep new_data.new_vehicle_groups?")
        if next(store_groups) then
          AD.writeDebug("Yes!")
        else
          AD.writeDebug("No: removing empty table!")
          new_data.new_vehicle_groups = nil
        end
      else
        AD.writeDebug("No: old force has no vehicles!")
      end
    else
      AD.writeDebug("No: missing data for %s force!", {old_data and "new" or "old"})
    end

    AD.writeDebug("Move suspended players from %s to %s?", {AD.argprint(old_force), AD.argprint(new_force)})
    if old_data and old_data.suspended_players then
      AD.writeDebug("Yes!")
      new_data.suspended_players = new_data.suspended_players or {}
      for player, p in pairs(old_data.suspended_players) do
        new_data.suspended_players[player] = p
        AD.writeDebug("Moved player %s.", {player})
      end
    else
      AD.writeDebug("No: no suspended players on old force!")
    end

    AD.writeDebugNewBlock("Mark players on %s to skip on_player_changed_force?", {AD.argprint(old_force)})
    if next(old_force.players) then
      AD.writeDebug("Yes!")
      mod.expect_playerforce_change = mod.expect_playerforce_change or {}
      for p, player in pairs(old_force.players) do
        mod.expect_playerforce_change[player.index] = true
      end
    else
      AD.writeDebug("No: no players on force!")
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_forces_merged = function(event)
    AD.entered_event(event)

    local old_name = event.source_name
    local old_data = mod.force_data[old_name]

    local new_force = event.destination
    local new_name = new_force.name

    AD.writeDebugNewBlock("Updating data of new force!")
    AD_force.init_force_data(new_force, {create_only = true})
    local new_data = mod.force_data[new_name]

    local remove_from_new_data = {
      "new_players",
      "new_vehicles",
      "new_vehicle_groups",
    }

    AD.writeDebugNewBlock("Did the old force have any vehicles?")
    if new_data and new_data.new_vehicles then
      AD.writeDebug("Yes! Moving vehicles from %s to %s!", {AD.enquote(old_name), AD.enquote(new_name)})
      new_data.vehicles = new_data.vehicles or {}
      local state
      for v, vehicle in pairs(new_data.new_vehicles or AD.EMPTY_TAB) do
        new_data.vehicles[v] = vehicle
        state = mod.vehicles[v]
        if state then
          state.force = new_force
        end
      end
    else
      AD.writeDebug("No: old force had no vehicles!")
    end

    AD.writeDebugNewBlock("Did the old force have any vehicle groups?")
    if new_data and new_data.new_vehicle_groups then
      AD.writeDebug("Yes: migrating groups from %s to %s!", {AD.enquote(old_name), AD.enquote(new_name)})
      AD_vehiclegroup.migrate_groups(old_name, new_name, new_data.new_vehicle_groups)
    else
      AD.writeDebug("No!")
    end

    do
      local passon_flags = {
        force_rebuild = true,
        keep_show_on_camera = true,
        keep_show_on_map = true,
      }

      local update_new, update_old, is_new_player
      do
        local v_new = new_data.new_vehicles or AD.EMPTY_TAB
        local v_old = new_data.vehicles or AD.EMPTY_TAB
        update_new = table_size(v_old) > table_size(v_new)
        update_old = next(v_new) and true
      end

      for p, player in pairs(new_force.players) do
        is_new_player = new_data.new_players and new_data.new_players[p] and true
        if (update_new and is_new_player) or (update_old and not is_new_player) then
          AD.writeDebug("Yes (%s player)!", {is_new_player and "new" or "old"})
          AD_gui.initialize_guis(player, passon_flags)
        else
          AD.writeDebug("No!")
        end
      end
    end

    AD.writeDebugNewBlock("Adjusting shortcut availability for players on %s!", {AD.argprint(new_force)})
    AD_force.set_shortcut_available(new_force)

    AD.writeDebugNewBlock("Removing temporary tables created in on_forces_merging!")
    for k, key in pairs(remove_from_new_data) do
      new_data[key] = nil
    end

    AD.writeDebugNewBlock("Remove data of force %s?", {AD.enquote(old_name)})
    if old_data then
      AD.writeDebug("Yes!")
      mod.force_data[old_name] = nil
    else
      AD.writeDebug("No: no data stored!")
    end


    AD.writeDebugNewBlock("Updating optional events!")
    helper.update_optional_events_list({dont_create = true})

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_research_finished = function(event)
    AD.entered_event(event)

    local tech = event.research
    local force = tech.force

    do
      local is_unlock = mod.prototypes.unlock_techs[tech.name]
      local is_our_tech = AD.prefixed(tech.name, AD.tech_name_prefix)
      if not (is_unlock or is_our_tech) then
        AD.entered_event(event, "leave", "not interested in "..AD.argprint(tech))
        return
      end
    end

    if event.by_script and not next(force.players) then
      if mod.force_data[force.name] then
        mod.force_data[force.name] = nil
        AD.writeDebug("Removed mod.force_data[%s]!", {AD.enquote(force.name)})
      end
      AD.entered_event(event, "leave", AD.argprint(force).." has no players!")
      return
    end

    if mod.prototypes.unlock_techs[tech.name] then
      AD.writeDebug("Researched unlock tech %s!", {AD.enquote(tech.name)})
      AD_force.unlock_tech_researched(tech)
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_research_reversed = function(event)
    AD.entered_event(event)

    local tech = event.research
    local force = tech.force

    if mod.prototypes.unlock_techs[tech.name] then
      AD_force.unlock_tech_unresearched(tech)
      helper.update_optional_events_list()
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_vehicle_changed_force = function(event)
    AD.entered_event(event)

    local old = AD.ascertain_force(event.old_force)
    local new = AD.ascertain_force(event.new_force)
    local vehicles = event.vehicles
    AD.assert(event.vehicles, "table", "vehicle list")

    local reason
    if not (vehicles and next(vehicles)) then
      reason = "missing vehicles"
    elseif not (old and old.valid) then
      reason = "no valid old force"
    elseif not (new and new.valid) then
      reason = "no valid new force"
    elseif old == new then
      reason = "new and old force are identical"
    end
    if reason then
      AD.entered_event(event, "leave", reason)
      return
    end

    local player = AD.ascertain_player(event.player)
    if not (player and player.valid) then
      AD.arg_err(event.player, "player specification")
    end
    local p_data = mod.player_data[player.index]

    AD_force.init_force_data(new)
    local old_data = mod.force_data[old.name]
    local new_data = mod.force_data[new.name]
    new_data.vehicles = new_data.vehicles or {}

    local state, args, flags
    local owner, follow, GCKI_locked_by, GCKI_owned_by, v_id
    local cam_is_on, map_is_on

    for v, vehicle in pairs(vehicles) do
      v_id = vehicle.valid and vehicle.unit_number
      state = v_id and mod.vehicles[v_id]

      if state then
        owner = AD.ascertain_player(state.owner)
        owner = (owner and owner.valid and owner.force == new) and owner.index or nil
        follow = owner and state.follow
        GCKI_locked_by = state.GCKI_locked_by
        GCKI_owned_by = state.GCKI_owned_by

        if state.circuit and state.circuit.channel then
          if SHORTWAVE then
            AD.writeDebug("Trying to remove shortwave link!")
            AD_sensors.circuit.remove_link(state)
          end
          state.circuit.channel = nil
        end

        if state.force == old then
          AD.writeDebug("Must unpublish %s for %s!", {AD.argprint(vehicle), AD.argprint(old)})
          AD_gui.gui_vehicle_unpublish(state, {keep_color = true})

          if old_data and old_data.vehicles then
            old_data.vehicles[v_id] = nil
            if not next(old_data.vehicles) then
              old_data.vehicles = nil
            end
          end
        end

        if new_data.show_gui then
          flags = {
            dont_publish = true,
            keep_color = true,
          }
          args = {
            entity = vehicle,
            owner = owner,
            follow = follow,
            GCKI_locked_by = GCKI_locked_by,
            GCKI_owned_by = GCKI_owned_by
          }
          AD_vehicle.add_vehicle(args, flags)

          if p_data then
            args = {
              player_index = player.index,
              vehicle = vehicle,
            }
            flags = {
              sync_with_button = true,
              dont_update_button = true,
            }

            if p_data.show_on_camera and p_data.show_on_camera.id == v_id then
              cam_is_on = true
              AD_gui_vehicles_camera.update_camera(args, flags)
            end

            if p_data.show_on_map and p_data.show_on_map.id == v_id then
              map_is_on = true
              AD_gui_vehicles_map.update_map(args, flags)
            end
          end

          AD_gui.gui_vehicle_publish(mod.vehicles[vehicle.unit_number])
        else
          AD_vehicle.remove_vehicle(state, {keep_custom_name = true})
        end
      end
    end

    if new_data and new_data.vehicles and not next(new_data.vehicles) then
      new_data.vehicles = nil
      if not next(new_data) then
        mod.force_data[new.name] = nil
      end
    end

    if p_data and p_data.show_on_camera and not cam_is_on then
      p_data.show_on_camera = nil
    end
    if p_data and p_data.show_on_map and not map_is_on then
      p_data.show_on_map = nil
    end

    AD.entered_event(event, "leave")
  end
end
