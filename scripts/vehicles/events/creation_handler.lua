return function(common_vehicle)
  
  
  
  common_vehicle.on_built_entity = function(event)
    AD.entered_function({event})

    local vehicle = event.entity
    common_vehicle.store_grid(vehicle)


    AD.entered_function("leave")
  end

  
  
  
  common_vehicle.on_entity_replaced = function(event)
    AD.entered_function({event})

    local old_id = event.old_entity_unit_number or (event.old_entity and event.old_entity.valid and event.old_entity.unit_number)
    local old_state = old_id and mod.vehicles[old_id]
    local new_entity = event.new_entity or event.entity
    local is_new_valid_vehicle = new_entity and new_entity.valid and AD_vehicle.is_autodrive_vehicle(new_entity)

    if not is_new_valid_vehicle then
      
      if old_state then
        AD_vehicle.remove_vehicle(old_state, {dying = true})
      elseif old_id then
        if mod.named_vehicles and mod.named_vehicles.by_id and mod.named_vehicles.by_id[old_id] then
          AD_vehicle.remove_vehicle_name(old_id, {keep_gui = true}, script.mod_name)
        end
        if mod.vehicles_orig_color and mod.vehicles_orig_color[old_id] then
          mod.vehicles_orig_color[old_id] = nil
        end
        if mod.controlled_vehicles and old_id and mod.controlled_vehicles[old_id] then
          mod.controlled_vehicles[old_id] = nil
        end
        for _, f_data in pairs(mod.force_data or AD.EMPTY_TAB) do
          if f_data.vehicles and f_data.vehicles[old_id] then
            f_data.vehicles[old_id] = nil
          end
        end
      end
      AD.entered_function(AD.EMPTY_TAB, "leave", "replacement is not an autodrive vehicle")
      return
    end

    local new_id = event.new_entity_unit_number or new_entity.unit_number

    
    local new_name = old_id and mod.named_vehicles.by_id[old_id] and
                                mod.named_vehicles.by_id[old_id].name
    if new_name then
      local player = mod.named_vehicles.by_id[old_id].named_by
      local args = {
        player = player,
        vehicle = new_entity,
        new_name = new_name,
      }
      local passon_flags = {
        restore = true,
      }
      AD_vehicle.edit_vehicle_name(args, passon_flags, script.mod_name)
    end

    
    local v_colors = mod.vehicles_orig_color
    local new_color = v_colors[old_id] and v_colors[old_id].color and
                        util.table.deepcopy(v_colors[old_id].color)

    v_colors[new_id] = {
      entity = new_entity,
      color = new_color or util.table.deepcopy(new_entity.color)
    }
    v_colors[old_id] = nil

    if mod.controlled_vehicles and old_id and mod.controlled_vehicles[old_id] then
      mod.controlled_vehicles[old_id] = nil
      mod.controlled_vehicles[new_id] = true
    end

    
    AD_gui.swap_vehicle_on_guis(old_id, new_entity)

    
    if old_state and new_entity and new_entity.valid then
      local new_state = table.deepcopy(old_state)
      new_state.id = new_entity.unit_number
      new_state.entity = new_entity
      mod.vehicles[new_state.id] = new_state
      if old_id and old_id ~= new_state.id then
        mod.vehicles[old_id] = nil
      end

      local force = new_entity.force
      local f_data = mod.force_data[force.name]

      if f_data and f_data.vehicles then
        f_data.vehicles[new_id] = new_entity
        f_data.vehicles[old_id] = nil
      end

      
      for p_id, p_data in pairs(mod.player_data or AD.EMPTY_TAB) do
        if p_data.last_selected_units and p_data.last_selected_units[old_id] then
          p_data.last_selected_units[old_id] = nil
          p_data.last_selected_units[new_id] = new_entity
        end
      end

      
      local is_flying = AD_vehicle and AD_vehicle.is_flying_vehicle and AD_vehicle.is_flying_vehicle(new_entity)
      if is_flying then
        new_state.movement_type = "flying"
        new_state.is_flying = true
        new_state.is_taking_off = nil
        if new_state.goal and AD_path and AD_path.request_path_flying then
          AD_path.request_path_flying(new_state)
        end
      else
        new_state.movement_type = "ground"
        new_state.is_flying = false
      end
    end

    
    for s, state in pairs(mod.vehicles) do
      if state.bounce and state.bounce.hit_at_side_by == old_id then
        state.bounce.hit_at_side_by = new_id
      end
    end

    for v, v_data in pairs(mod.bouncing_other or AD.EMPTY_TAB) do
      if v_data.bounce and v_data.bounce.hit_at_side_by == old_id then
        v_data.bounce.hit_at_side_by = new_id
      end
    end

    AD.entered_function(AD.EMPTY_TAB, "leave")
  end
end
