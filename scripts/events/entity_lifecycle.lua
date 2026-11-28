return function(common_events)
  local helper = common_events.helper

  local shortwave_filters = {
    built = {{filter = "name", name = AD.shortwave_link_name}},
    removed = {{filter = "name", name = AD.shortwave_radio_name}},
  }
  local additional_event_filters = {}

  
  
  
  common_events.on_built_entity = function(event)

    local entity = event.created_entity or event.destination or event.entity

    if entity.name == AD.shortwave_link_name then
      if AD.is_same_position({0, 0}, entity.position) then
        local channel = AD.remote_call(AD.shortwave_interface_name, "get_relay_channel", entity)
        if channel then
          local f_name = entity.force.name
          mod.radio_channels[f_name] = mod.radio_channels[f_name] or {}
          mod.radio_channels[f_name][channel] = entity
end
end
    else
      AD_vehicle.store_orig_color(entity)

      if entity.valid and (entity.type == "car" or entity.type == "spider-vehicle") then
        if entity.force and entity.force.players and AD_gui_vehicles then
          for _, p in pairs(entity.force.players) do
            if p.valid and p.connected then
              local v_table = AD_gui_vehicles.get_gui_table(p, {dont_create = true})
              if v_table and v_table.valid then
                AD_gui_vehicles.add_to_gui(p, {entity})
                AD_gui_vehicles.update_vehicle_entry(p, entity)
              end
            end
          end
        end
      end
    end

  end

  do
    local e_names = {
      "on_built_entity",
      "on_entity_cloned",
      "on_robot_built_entity",
      "script_raised_built",
      "script_raised_revive",
    }
    for e, e_name in pairs(e_names) do
      common_events[e_name] = common_events[e_name] or common_events.on_built_entity
      additional_event_filters[e_name] = SHORTWAVE and shortwave_filters.built
    end
  end

  
  
  
  common_events.on_entity_died = function(event)
    if event.entity and event.entity.valid and event.entity.name == AD.waypoint_marker_name then
      if AD_path and AD_path.on_marker_mined then
        AD_path.on_marker_mined(event)
      end
      return
    end

    if event.entity and event.entity.valid and event.entity.name == AD.shortwave_radio_name then
      if mod.vehicles and next(mod.vehicles) then
        AD_sensors.circuit.radio_destroyed(event.entity)
      end

      return
    end

    local vehicle = event.entity
    local v_id = event.unit_number or (vehicle and vehicle.valid and vehicle.unit_number)
    if v_id and mod.target_pending_damage and mod.target_pending_damage[v_id] then
      mod.target_pending_damage[v_id] = nil
    end

    local state = v_id and mod.vehicles and mod.vehicles[v_id]

    local keep_custom_name = event.vehicle_loaded

    if state then
      if state.convoy_id and AD_driving and AD_driving.convoy and AD_driving.convoy.handle_convoy_vehicle_loss then
        AD_driving.convoy.handle_convoy_vehicle_loss(v_id, state.convoy_id)
      end
      local flags = { keep_color = true, keep_camera = true, dying = true}
      AD_vehicle.remove_vehicle(state, flags)
    elseif mod.named_vehicles and mod.named_vehicles.by_id and mod.named_vehicles.by_id[v_id] then
      if not keep_custom_name then
        AD_vehicle.remove_vehicle_name(v_id, {keep_gui = true, dying = true}, script.mod_name)
      end
    end

    if mod.vehicles_orig_color and mod.vehicles_orig_color[v_id] then
      mod.vehicles_orig_color[v_id] = nil
    end
    if mod.controlled_vehicles and mod.controlled_vehicles[v_id] then
      mod.controlled_vehicles[v_id] = nil
    end

    AD_custom_input.helper.check_optional_events()
  end

  do
    local e_names = {
      "on_entity_died",
      "on_player_mined_entity",
      "on_robot_mined_entity",
      "script_raised_destroy",
    }
    for e, e_name in pairs(e_names) do
      common_events[e_name] = common_events[e_name] or common_events.on_entity_died
      if e_name ~= "on_object_destroyed" then
        additional_event_filters[e_name] = SHORTWAVE and shortwave_filters.removed
      end
    end
  end

  
  
  
  common_events.on_object_destroyed = function(event)

    if event.type ~= defines.target_type.entity then
      return
    end

    local v_id = event.useful_id

    if mod.waypoint_markers and v_id and mod.waypoint_markers[v_id] then
      if AD_path and AD_path.on_marker_mined then
        AD_path.on_marker_mined({unit_number = v_id})
      end
    elseif mod.vehicles[v_id] then
      common_events.on_entity_died({unit_number = v_id})
    elseif mod.on_vehicle_wagon and mod.on_vehicle_wagon[v_id] then
      mod.on_vehicle_wagon[v_id] = nil
      if not next(mod.on_vehicle_wagon) then
        mod.on_vehicle_wagon = nil
      end
end

  end

  
  
  
  common_events.on_spidertron_switched = function(event)

    local new_entity = event.new_spidertron
    local old_entity = event.old_spidertron

    if AD_vehicle.is_autodrive_vehicle(new_entity) and
        AD_vehicle.is_autodrive_vehicle(old_entity) then
      AD_vehicle.on_entity_replaced({
        new_entity = new_entity,
        old_entity_unit_number = old_entity.unit_number,
      })
    end

  end
end
