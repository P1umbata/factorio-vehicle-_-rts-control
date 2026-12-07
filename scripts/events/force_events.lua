return function(common_events)
  local helper = common_events.helper

  
  
  
  common_events.on_force_created = function(event)

    if AD.hide_formation_preview_surface then
      AD.hide_formation_preview_surface(nil, event.force)
    end

  end

  
  
  
  common_events.on_force_reset = function(event)

    local force = event.force
    if AD.hide_formation_preview_surface then
      AD.hide_formation_preview_surface(nil, force)
    end
    local f_data = mod.force_data[force.name]

    if f_data then
      f_data.researched = nil
      f_data.enable_selectiontool = nil
      f_data.show_gui = nil

      if not next(f_data) then
        mod.force_data[force.name] = nil
      end

      if next(force.players) then
        AD_gui.remove_guis(force)
end

      helper.update_optional_events_list()
end

  end

  
  
  
  common_events.on_forces_merging = function(event)

    local old_force = event.source
    local new_force = event.destination
    local old_data = mod.force_data[old_force.name]
    local new_data = mod.force_data[new_force.name]

    if not new_data then
      local passon_flags = {
        ignore_players = true,
        ignore_vehicles = old_data and old_data.vehicles and next(old_data.vehicles) and true or nil,
        ignore_events = true,
      }
      AD_force.init_force_data(new_force, passon_flags)
      new_data = mod.force_data[new_force.name]
    end

    if old_data and new_data then
      new_data.new_players = {}
      for p, player in pairs(old_force.connected_players) do
        new_data.new_players[player.index] = player
      end

      if old_data.vehicles and next(old_data.vehicles) then
        new_data.new_vehicles = table.deepcopy(old_data.vehicles)

        new_data.new_vehicle_groups = {}
        local store_groups = new_data.new_vehicle_groups
        local groups = mod.vehicle_groups or AD.EMPTY_TAB
        local old_name = old_force.name

        for c, category in pairs({"manual", "radio"}) do
          if groups[category] and groups[category][old_name] then
            store_groups[category] = table.deepcopy(groups[category][old_name])
          end
        end

        if not next(store_groups) then
          new_data.new_vehicle_groups = nil
        end
      end
    end

    if old_data and old_data.suspended_players then
      new_data.suspended_players = new_data.suspended_players or {}
      for player, p in pairs(old_data.suspended_players) do
        new_data.suspended_players[player] = p
      end
end

    if next(old_force.players) then
      mod.expect_playerforce_change = mod.expect_playerforce_change or {}
      for p, player in pairs(old_force.players) do
        mod.expect_playerforce_change[player.index] = true
      end
end

  end

  
  
  
  common_events.on_forces_merged = function(event)

    local old_name = event.source_name
    local old_data = mod.force_data[old_name]

    local new_force = event.destination
    local new_name = new_force.name

    AD_force.init_force_data(new_force, {create_only = true})
    local new_data = mod.force_data[new_name]

    local remove_from_new_data = {
      "new_players",
      "new_vehicles",
      "new_vehicle_groups",
    }

    if new_data and new_data.new_vehicles then
      new_data.vehicles = new_data.vehicles or {}
      local state
      for v, vehicle in pairs(new_data.new_vehicles or AD.EMPTY_TAB) do
        new_data.vehicles[v] = vehicle
        state = mod.vehicles[v]
        if state then
          state.force = new_force
        end
      end
end

    if new_data and new_data.new_vehicle_groups then
      AD_vehiclegroup.migrate_groups(old_name, new_name, new_data.new_vehicle_groups)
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
          AD_gui.initialize_guis(player, passon_flags)
end
      end
    end

    AD_force.set_shortcut_available(new_force)

    for k, key in pairs(remove_from_new_data) do
      new_data[key] = nil
    end

    if old_data then
      mod.force_data[old_name] = nil
end

    helper.update_optional_events_list({dont_create = true})

  end

  
  
  
  common_events.on_research_finished = function(event)

    local tech = event.research
    local force = tech.force

    do
      local is_unlock = mod.prototypes.unlock_techs[tech.name]
      local is_our_tech = AD.prefixed(tech.name, AD.tech_name_prefix)
      if not (is_unlock or is_our_tech) then
        return
      end
    end

    if event.by_script and not next(force.players) then
      if mod.force_data[force.name] then
        mod.force_data[force.name] = nil
      end
      return
    end

    if mod.prototypes.unlock_techs[tech.name] then
      AD_force.unlock_tech_researched(tech)
    end

  end

  
  
  
  common_events.on_research_reversed = function(event)

    local tech = event.research
    local force = tech.force

    if mod.prototypes.unlock_techs[tech.name] then
      AD_force.unlock_tech_unresearched(tech)
      helper.update_optional_events_list()
    end

  end
end
