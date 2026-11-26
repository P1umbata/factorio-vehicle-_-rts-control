return function(common_player)
  
  common_player.clear_player_selection = function(player_index)
    local player = AD.ascertain_player(player_index)
    if not (player and player.valid) then return end
    local cleared_vehicles = {}
    for v_id, v_data in pairs(mod.vehicles or {}) do
      if v_data and v_data.selected then
        local owner = AD_vehicle.vehicle_owner(v_data)
        if owner == player or v_data.owner == player_index or v_data.owner == nil then
          v_data.selected = nil
          if AD_vehicle and AD_vehicle.remove_vehicle_selected_rendering and v_data.entity and v_data.entity.valid then
            AD_vehicle.remove_vehicle_selected_rendering(v_data.entity)
          end
          AD_vehicle.remove_owner(v_data, {skip_camera = true, skip_minimap = true, keep_gui = true})
          if v_data.entity and v_data.entity.valid then
            table.insert(cleared_vehicles, v_data.entity)
          end
        end
      end
    end
    if #cleared_vehicles > 0 and AD_gui_vehicles and AD_gui_vehicles.update_gui then
      AD_gui_vehicles.update_gui(player, cleared_vehicles)
    end
    if common_player.clear_cursor_icons then
      common_player.clear_cursor_icons(player_index)
    end
    if common_player.clear_selection_frames then
      common_player.clear_selection_frames(player_index)
    end
  end

  
  common_player.select_vehicles = function(player_index, vehicles, channel)
    AD.entered_function({player_index, vehicles, channel})

    local player = AD.ascertain_player(player_index)
    local force = player and player.valid and player.force
    local f_data = force and mod.force_data[force.name]
    
    AD.assert(vehicles, {"table", "LuaEntity"}, "vehicle or array of vehicles")
    if vehicles.object_name then
      vehicles = {vehicles}
    end

    AD.assert(channel, {"string", "nil"}, "channel name (string) or nil")

    AD.writeDebugNewBlock("Checking selected vehicles!")
    local ourvehicles, ourvehicles_data = {}, {}
    local GCKI_data, GCKI_owner, GCKI_locker
    local state, id, add_it

    for v, vehicle in ipairs(vehicles) do
      id = vehicle.unit_number
      state = mod.vehicles[id]

      if GCKI then
        if state then
          GCKI_data = { owner = state.GCKI_owned_by, locker = state.GCKI_locked_by}
        elseif AD_vehicle.is_GCKI_vehicle(vehicle) then
          GCKI_data = AD.remote_call(GCKI_NAME, "get_vehicle_data", vehicle)
        else
          GCKI_data = AD.EMPTY_TAB
        end
        GCKI_owner = AD.ascertain_player(GCKI_data.owner)
        GCKI_owner = GCKI_owner and GCKI_owner.valid and GCKI_data.owner or nil
        GCKI_locker = AD.ascertain_player(GCKI_data.locker)
        GCKI_locker = GCKI_locker and GCKI_locker.valid and GCKI_data.locker or nil
      else
        GCKI_data = AD.EMPTY_TAB
      end

      add_it = false

      local v_driver = vehicle.get_driver()
      if v_driver and v_driver.valid and v_driver.name and v_driver.name:find("%-_%-") then
        
        add_it = false
      elseif GCKI_locker and GCKI_locker ~= player_index then
        
      elseif GCKI_owner and GCKI_owner ~= player_index then
        
      elseif state and state.owner and state.owner ~= player_index then
        
      elseif state and state.follow and state.follow ~= player_index then
        
      else
        add_it = true
      end

      if add_it and not AD_vehicle.has_fuel(vehicle) then
        add_it = false
        if player and player.valid then
          player.create_local_flying_text{
            position = vehicle.position,
            text = {"AUTODRIVE-messages.no-fuel"},
            color = {r = 1, g = 0.25, b = 0.25}
          }
        end
        if state then
          if state.selected then
            AD_vehicle.remove_vehicle_selected_rendering(vehicle)
          end
          AD_vehicle.remove_vehicle(state)
        end
      end

      if add_it then
        table.insert(ourvehicles, vehicle)
        ourvehicles_data[id] = ourvehicles_data[id] or {}
        ourvehicles_data[id].GCKI = next(GCKI_data) and table.deepcopy(GCKI_data)
      end
    end

    if #ourvehicles == 0 then
      if mod.player_data and mod.player_data[player_index] then
        mod.player_data[player_index].last_selected_units = nil
      end
      if common_player.clear_cursor_icons then
        common_player.clear_cursor_icons(player_index)
      end
      AD.entered_function(AD.EMPTY_TAB, "leave", "no vehicles left in selection!")
      return 0
    end

    local owner, v_data

    
    common_player.clear_player_selection(player_index)

    for v, vehicle in pairs(ourvehicles) do
      AD_vehiclegroup.remove_from_group(vehicle)
    end

    local customcolor_ignore = {}
    local group_id, pass_on, passon_flags, v_id
    for i, vehicle in ipairs(ourvehicles) do
      v_id = vehicle.valid and vehicle.unit_number
      local cur_state = v_id and mod.vehicles and mod.vehicles[v_id]

      pass_on = {
        entity = vehicle,
        channel = channel,
        owner = player_index,
        selected = true,
        follow = cur_state and cur_state.follow,
        follow_order = cur_state and cur_state.follow_order,
      }
      if ourvehicles_data and ourvehicles_data[v_id] and
                              ourvehicles_data[v_id].GCKI then
        pass_on.GCKI_locked_by = ourvehicles_data[v_id].GCKI.locker
        pass_on.GCKI_owned_by = ourvehicles_data[v_id].GCKI.owner
      end
      passon_flags = {
        dont_publish = true,
      }
      AD_vehicle.add_vehicle(pass_on, passon_flags)
      state = mod.vehicles[vehicle.unit_number]

      
      if state then
        state.selected = true
        if AD_vehicle and AD_vehicle.check_helicopter_takeoff then
          AD_vehicle.check_helicopter_takeoff(vehicle, player_index, state)
        end
        group_id = group_id or AD_vehiclegroup.find_group_for_vehicle(ourvehicles[1])
        AD_vehiclegroup.add_to_group(vehicle, group_id)

        if vehicle.type == "car" then
          table.insert(customcolor_ignore, vehicle)
        end
      end
    end

    
    mod.player_data = mod.player_data or {}
    mod.player_data[player_index] = mod.player_data[player_index] or {}
    local p_data = mod.player_data[player_index]
    p_data.last_selected_units = {}
    for _, vehicle in ipairs(ourvehicles) do
      if vehicle and vehicle.valid and mod.vehicles[vehicle.unit_number] and AD_vehicle.has_fuel(vehicle) then
        p_data.last_selected_units[vehicle.unit_number] = vehicle
      end
    end
    if not next(p_data.last_selected_units) then
      p_data.last_selected_units = nil
    end

    if common_player.update_cursor_icons then
      common_player.update_cursor_icons(player_index)
    end
    if common_player.update_selection_frames then
      common_player.update_selection_frames(player_index)
    end

    
    if force and force.valid and AD_gui_vehicles then
      local main_frame_name = AD_gui_names and AD_gui_names.vehicles and AD_gui_names.vehicles.frames and AD_gui_names.vehicles.frames.main
      if main_frame_name then
        for _, f_player in pairs(force.players) do
          if f_player.valid and f_player.connected then
            local main_gui = f_player.gui.screen[main_frame_name]
            if main_gui and main_gui.valid and main_gui.visible then
              if AD_gui_vehicles.update_gui then
                AD_gui_vehicles.update_gui(f_player, ourvehicles)
              elseif AD_gui_vehicles.init_gui then
                AD_gui_vehicles.init_gui(f_player)
              end
            end
          end
        end
      end
    end

    if next(customcolor_ignore) then
      AD.remote_call("CustomColor", "block_vehicle",
                      customcolor_ignore, script.mod_name)
    end

    AD.entered_function("leave")
    return #ourvehicles
  end
end
