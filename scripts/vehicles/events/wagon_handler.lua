return function(common_vehicle)
  
  
  
  common_vehicle.vehicle_wagons_load = function(state_or_vehicle, old_surface)

    old_surface = AD.ascertain_surface(old_surface, "LuaSurface", "old surface")

    local state, id, vehicle
    if state_or_vehicle.object_name == "LuaEntity" then
      vehicle = state_or_vehicle
      id = vehicle and vehicle.valid and vehicle.unit_number
      state = mod.vehicles[id]
    else
      state = state_or_vehicle
      id = state.id
      vehicle = state.entity
    end

    if not state then
      return
    end

    local player = AD.ascertain_player(state and state.owner)

    
    AD_vehiclegroup.remove_from_group(state, old_surface)

    
    local pass_on_flags = {
      keep_gui = true,
      loading_vehicle = true,
    }
    state = common_vehicle.reset_vehicle(state, pass_on_flags)

    
    mod.on_vehicle_wagon = mod.on_vehicle_wagon or {}
    mod.on_vehicle_wagon[id] = table.deepcopy(state)
    local vw_data = mod.on_vehicle_wagon[id]

    
    common_vehicle.remove_vehicle(state, {
      keep_custom_name = true,
      keep_color = true,
      remove_camera = true,
      dont_tell_CustomColor = true,
      ignore_GCKI = true,
    })

    
    local named = mod.named_vehicles.by_id[id]
    if named then
      named.not_available = true
    end

  end

  
  
  
  common_vehicle.vehicle_wagons_unload = function(state_or_vehicle)

    local id, vehicle, v_data

    if state_or_vehicle.object_name == "LuaEntity" then
      vehicle = state_or_vehicle
      id = vehicle and vehicle.valid and vehicle.unit_number
    else
      vehicle = state_or_vehicle.entity
      id = state_or_vehicle.id
    end
    v_data = mod.on_vehicle_wagon and mod.on_vehicle_wagon[id]

    local player, p_data
    do
      local p = v_data and (v_data.owner or v_data.locker or v_data.follow)
      player = AD.ascertain_player(p)
      p_data = player and player.valid and mod.player_data[p]
    end

    if v_data then
      
      mod.vehicles = mod.vehicles or {}
      mod.vehicles[id] = table.deepcopy(v_data)

      
      local custom_name = v_data.custom_name
      if custom_name then
        local by_id, by_name = mod.named_vehicles.by_id, mod.named_vehicles.by_name
        local old_id = by_name[custom_name]
        local named_by = (v_data.named_by or v_data.owner) or
                          (old_id and by_id[old_id] and by_id[old_id].named_by)

        local args = {
          player = named_by,
          vehicle = vehicle,
          new_name = custom_name,
        }
        local passon_flags = {
          restore = true,
          keep_gui = true,
        }
        common_vehicle.edit_vehicle_name(args, passon_flags, script.mod_name)

        if by_id[id] and by_id[id].not_available then
          by_id[id].not_available = nil
        end
      end

      
      if (not v_data.custom_name) or table_size(v_data) > 1 then
        if not GCKI then
          v_data.GCKI_owned_by = nil
          v_data.GCKI_locked_by = nil
        end

        local pass_on_flags = {ignore_GCKI = true, vehicle_unloaded = true}
        common_vehicle.add_vehicle(v_data, pass_on_flags)

        if p_data then
          p_data.show_main_gui = true
          AD_gui_vehicles.unhide_guis(player)
        end
      end

      mod.on_vehicle_wagon[id] = nil
    else
      common_vehicle.reset_color(vehicle)
    end

  end
end
