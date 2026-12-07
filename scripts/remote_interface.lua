if not remote.interfaces["autodrive_gui"] then
  remote.add_interface("autodrive_gui", {
    is_host_active = function() return true end,
  })
end

if remote.interfaces[AUTODRIVE_NAME] then
  return
end






local RemoteOrders = require("scripts.remote_orders")

local remote_funcs = {
  
  
  on_entity_replaced = function(event)
    AD_vehicle.on_entity_replaced(event)

  end,

  
  
  get_vehicle_data = function(vehicle)

    local id = (type(vehicle) == "number" and vehicle) or
               (AD_vehicle.is_autodrive_vehicle(vehicle) and vehicle.unit_number) or
               error("Autodrive error! Invalid value for vehicle: " .. serpent.line(vehicle))

    local state = mod.vehicles[id]
    local data = {}
    if state then
      data.owner = state.owner
    end

    
    local named = mod.named_vehicles.by_id[id]
    data.custom_name = named and named.name
    data.named_by = named and named.named_by

    
    local orig_color = mod.vehicles_orig_color[id]
    data.orig_color = (orig_color and orig_color.color) or
                      (state and state.entity and
                        state.entity.valid and state.entity.color)

    local ret = next(data) and data or nil

    return ret
  end,

  
  
  
  get_vehicle_owner = function(id_or_vehicle)

    local id = (type(id_or_vehicle) == "number" and id_or_vehicle) or
                (AD_vehicle.is_autodrive_vehicle(id_or_vehicle) and
                  id_or_vehicle.unit_number)

    local state = id and mod.vehicles[id]
    local owner = state and state.owner

    return owner
  end,

  
  
    
                  

    
    
                
                  

    
    

    
                  
    
  

  
  get_controlled_by_autodrive = function()
    local ret = {}
    local vehicle
    for id, state in pairs(mod.vehicles or AD.EMPTY_TAB) do
      vehicle = state.entity
      if vehicle and vehicle.valid then
        
        ret[vehicle.unit_number] = vehicle
      else
        AD_vehicle.remove_vehicle(state)
      end
    end

    return ret
  end,

  get_car_prototypes = function()

    local ret = {}
    local cars = storage.prototypes and storage.prototypes.vehicles and
                                        storage.prototypes.vehicles.map and
                                        storage.prototypes.vehicles.map.car

    for c_name, c_data in pairs(cars or AD.EMPTY_TAB) do
      ret[c_name] = true
    end

    return next(ret) and ret
  end,

  
  can_load_unload_vehicle = function(args, mod_name)

    local player = AD.ascertain_player(args.player)

    local vehicle = args.vehicle

    local v_id = (type(vehicle) == "number") and
                    vehicle or
                    (vehicle.valid and vehicle.unit_number)

    local v_data = (mod.vehicles and mod.vehicles[v_id]) or               
                    (mod.on_vehicle_wagon and mod.on_vehicle_wagon[v_id]) 

    local ret = true
    local blocked_by

    if v_data then
      blocked_by = AD.ascertain_player(v_data and v_data.owner) 

      ret = (not blocked_by) or
            (not blocked_by.valid) or
            (blocked_by.index == player.index)
    end

    return ret, not ret and blocked_by or nil
  end,

  
  
  
  
  
  vehicle_wagons_migration = function(vehicles)

    if not next(vehicles) then
      return
    end

    mod.on_vehicle_wagon = mod.on_vehicle_wagon or {}
    local vehicle

    for v, v_data in pairs(vehicles) do
      vehicle = v_data.entity
      if vehicle and vehicle.valid then
        mod.on_vehicle_wagon[vehicle.unit_number] = table.deepcopy(v_data)
      end
    end

  end,

  
  
  vehicle_removed = function(vehicle, modname)

    local id = (type(vehicle) == "number" and vehicle) or
               (vehicle.valid and vehicle.unit_number)

    local state = id and mod.vehicles[id]
    if state then
      local pass_on_flags = {
        keep_color = true,
        keep_custom_name = true,
      }

      AD_vehicle.remove_vehicle(state, pass_on_flags)
    end

    
    local named = id and mod.named_vehicles.by_id[id]
    if named then
      named.not_available = true
    end

  end,

  
  
  
  can_rename_vehicle = function(args, mod_name)

    local player = AD.ascertain_player(args.player)

    return AD_vehicle.can_rename_vehicle(args, mod_name)
  end,

  
  renamed_vehicle = function(args, mod_name)

    local vehicle, player = args.vehicle, args.player
    local new_name, render_text_id = args.new_name, args.render_text_id

    

    local named_by = AD.ascertain_player(player)

    AD_vehicle.edit_vehicle_name(args, mod_name)

  end,

  
  remove_custom_name = function(id_or_name, mod_name)

    mod.named_vehicles = mod.named_vehicles or { by_id = {}, by_name = {} }
    local named = mod.named_vehicles

    local id = (type(id_or_name) == "number" and id_or_name) or
                named.by_name[id_or_name]

    if id and named.by_id[id] then
      AD_vehicle.remove_vehicle_name(id, mod_name)
    end

  end,

  
  
  
  get_custom_name = function(id_or_vehicle, mod_name)

    local id, ret

    if type(id_or_vehicle) == "number" then
      id = id_or_vehicle
    elseif id_or_vehicle.valid then
      for t, v_type in pairs(AD.vehicle_types) do
        if id_or_vehicle.type == v_type then
          id = id_or_vehicle.unit_number
          break
        end
      end
    end

    ret = id and mod.named_vehicles.by_id[id]

    return ret
  end,

  
  sync_names = function(custom_names, mod_name)

    local ours_by_id    = mod.named_vehicles.by_id
    local ours_by_name  = mod.named_vehicles.by_name
    local by_id         = custom_names.by_id
    local by_name       = custom_names.by_name

    local vehicle
    local added, discarded = 0, 0

    for name, id in pairs(by_name) do
      
      if by_id[id] and by_id[id].name == name then
        vehicle = by_id[id].entity

        
        if (vehicle and vehicle.valid) or by_id[id].not_available then
          ours_by_id[id] = table.deepcopy(by_id[id])
          ours_by_name[name] = id
          added = added + 1
        else
          discarded = discarded + 1
        end
      else
        discarded = discarded + 1
      end
    end

    return mod.named_vehicles
  end,

  
  sync_colors = function(orig_colors, mod_name)

    local ours = mod.vehicles_orig_color
    local ret

    local added, discarded = 0, 0

    
    for v_id, v_data in pairs(orig_colors) do
      if v_data.entity and v_data.entity.valid then
        ours[v_id] = table.deepcopy(v_data)
        added = added + 1
      else
        discarded = discarded + 1
      end
    end
    
    
    
    ret = util.table.deepcopy(ours)

    
    AD_cleanup.vehicles_orig_color()

    return ret
  end,

  
  
  store_orig_color = function(vehicle, color, mod_name)

    local condition = color and not AD.ascertain_color(color)
    color, mod_name = AD.swap_args(color, mod_name, condition)

    AD_vehicle.store_orig_color(vehicle, color, mod_name)

  end,

  
  
  mark_for_colorchange = function(vehicle, new_color, mod_name)

    if vehicle and vehicle.valid and new_color then
      AD_vehicle.mark_for_color_change(vehicle, new_color)
end

  end,

  
  store_related_rendering = function(vehicle_id, rendering_id, mod_name)

    local on_cam

    for p, p_data in pairs(mod.player_data) do
      on_cam = p_data.show_on_camera
      if on_cam and on_cam.id == vehicle_id then
        on_cam.related_rendering = rendering_id
      end
    end

  end,

  
  
  
  
  
  
  
  
  vehicle_proxy_destroyed = function(vehicle_data)

    local name = vehicle_data and vehicle_data.autodrive_data and
                                  vehicle_data.autodrive_data.custom_name
    if name and mod.named_vehicles and
                mod.named_vehicles.by_name and
                mod.named_vehicles.by_name[name] then

      AD_vehicle.remove_vehicle_name(name, script.mod_name)
    end

  end,

  
  add_vehicle_exclusion = function(name)
    if not name then return false end
    mod.vehicle_exclusions = mod.vehicle_exclusions or {}
    mod.vehicle_exclusions[name] = true
    return true
  end,

  
  remove_vehicle_exclusion = function(name)
    if not name or not mod.vehicle_exclusions then return false end
    mod.vehicle_exclusions[name] = nil
    return true
  end,

  
  is_vehicle_excluded = function(vehicle_or_name)
    return AD_vehicle.is_excluded_vehicle(vehicle_or_name)
  end,

  
  get_vehicle_exclusions = function()
    return mod.vehicle_exclusions or {}
  end,

  
  
  
  give_order = function(params)
    return RemoteOrders.give_order(params)
  end,

  get_order_status = function(vehicle_or_id)
    return RemoteOrders.get_order_status(vehicle_or_id)
  end,

  get_selected_id = function(player_arg)
    return RemoteOrders.get_selected_id(player_arg)
  end,

  get_selected_vehicle_id = function(player_arg)
    return RemoteOrders.get_selected_id(player_arg)
  end,

  stop = function(vehicle)
    return RemoteOrders.give_order({ vehicle = vehicle, action = "stop" })
  end,

  
  is_dummy_needed = function(vehicle_or_id)
    local vehicle, state
    if type(vehicle_or_id) == "number" then
      state = mod.vehicles and mod.vehicles[vehicle_or_id]
      vehicle = state and state.entity
    elseif vehicle_or_id and vehicle_or_id.valid then
      vehicle = vehicle_or_id
      state = mod.vehicles and mod.vehicles[vehicle.unit_number]
    end
    if not (vehicle and vehicle.valid and AD_vehicle and AD_vehicle.has_transport_dummy_goal) then
      return false
    end
    return AD_vehicle.has_transport_dummy_goal(vehicle, state)
  end,

  sync_vehicle_dummy = function(vehicle_or_id)
    local vehicle, state
    if type(vehicle_or_id) == "number" then
      state = mod.vehicles and mod.vehicles[vehicle_or_id]
      vehicle = state and state.entity
    elseif vehicle_or_id and vehicle_or_id.valid then
      vehicle = vehicle_or_id
      state = mod.vehicles and mod.vehicles[vehicle.unit_number]
    end
    if vehicle and vehicle.valid and AD_vehicle and AD_vehicle.update_vehicle_dummy then
      AD_vehicle.update_vehicle_dummy(vehicle, state)
      return true
    end
    return false
  end,
}

remote.add_interface(AUTODRIVE_NAME, remote_funcs)
if AUTODRIVE_NAME ~= "autodrive" and not remote.interfaces["autodrive"] then
  remote.add_interface("autodrive", remote_funcs)
end
if AUTODRIVE_NAME ~= "autodrive-fixed" and not remote.interfaces["autodrive-fixed"] then
  remote.add_interface("autodrive-fixed", remote_funcs)
end
if not remote.interfaces["rts_control"] then
  remote.add_interface("rts_control", remote_funcs)
end


