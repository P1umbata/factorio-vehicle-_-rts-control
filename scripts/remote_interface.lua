if not remote.interfaces["autodrive_gui"] then
  remote.add_interface("autodrive_gui", {
    is_host_active = function() return true end,
  })
end

if remote.interfaces[AUTODRIVE_NAME] then
  AD.entered_file(AD.EMPTY_TAB, "leave", "interface already exists!")
  return
end








local RemoteOrders = require("scripts.remote_orders")

local remote_funcs = {
  
  
  on_entity_replaced = function(event)
    AD.writeDebugNewBlock("Autodrive: Entered remote function on_entity_replaced(%s)",
                  {event}, "line")
    AD_vehicle.on_entity_replaced(event)

    AD.writeDebug("Autodrive: Leaving function on_entity_replaced")
  end,


  
  
  get_vehicle_data = function(vehicle)
    AD.writeDebugNewBlock("Autodrive: Entered remote function get_vehicle_data(%s)",
                  {vehicle}, "line")

    local id = (type(vehicle) == "number" and vehicle) or
               (AD_vehicle.is_autodrive_vehicle(vehicle) and vehicle.unit_number) or
               error("Autodrive error! Invalid value for vehicle: " .. serpent.line(vehicle))

    local state = mod.vehicles[id]
    local data = {}
    if state then
      data.owner = state.owner

      data.GCKI_owner = state.GCKI_owned_by
      data.GCKI_locker = state.GCKI_locked_by
    end

    
    local named = mod.named_vehicles.by_id[id]
    data.custom_name = named and named.name
    data.named_by = named and named.named_by

    
    local orig_color = mod.vehicles_orig_color[id]
    data.orig_color = (orig_color and orig_color.color) or
                      (state and state.entity and
                        state.entity.valid and state.entity.color)
AD.show("Transmitting data", data)

    local ret = next(data) and data or nil

    AD.writeDebug("Autodrive: End of remote function get_vehicle_data (RETURN: %s)",
                  {ret or "nil"})
    return ret
  end,


  
  
  
  get_vehicle_owner = function(id_or_vehicle)
    AD.writeDebugNewBlock("Autodrive: Entered remote function get_vehicle_owner(%s)",
                  {AD.argprint(id_or_vehicle) or "nil"})

    AD.assert(id_or_vehicle, {"number", "LuaEntity"}, "unit number or entity")
    local id = (type(id_or_vehicle) == "number" and id_or_vehicle) or
                (AD_vehicle.is_autodrive_vehicle(id_or_vehicle) and
                  id_or_vehicle.unit_number)

    local state = id and mod.vehicles[id]
    local owner = state and state.owner

    AD.writeDebug("Autodrive: End of remote function get_vehicle_owner (RETURN: %s)",
                  {AD.argprint(owner) or "nil"})
    return owner
  end,


  
  
    
                  

    
    
                
                  

    
    

    
                  
    
  


  
  get_controlled_by_autodrive = function()
    AD.writeDebugNewBlock("Autodrive: Entered remote function get_controlled_by_autodrive()")
    local ret = {}
    local vehicle
AD.show("mod.vehicles", mod.vehicles)
    for id, state in pairs(mod.vehicles or AD.EMPTY_TAB) do
      vehicle = state.entity
      if vehicle and vehicle.valid then
        AD.writeDebug("Adding %s to list!", {AD.argprint(vehicle)})
        
        ret[vehicle.unit_number] = vehicle
      else
        AD.writeDebugNewBlock("Removing invalid state: %s vehicle!",
                              {vehicle and "no valid" or "no"})
        AD_vehicle.remove_vehicle(state)
      end
    end

    AD.writeDebug("Autodrive: End of remote function get_controlled_by_autodrive (RETURN: %s vehicles)",
                  {ret and #ret})
    return ret
  end,



  get_car_prototypes = function()
    AD.writeDebugNewBlock("Autodrive: Entered remote function get_vehicle_prototypes()")

    local ret = {}
    local cars = storage.prototypes and storage.prototypes.vehicles and
                                        storage.prototypes.vehicles.map and
                                        storage.prototypes.vehicles.map.car

    for c_name, c_data in pairs(cars or AD.EMPTY_TAB) do
      ret[c_name] = true
    end

    AD.writeDebug("Autodrive: End of remote function get_vehicle_prototypes (RETURN: %s)",
                  {ret})

    return next(ret) and ret
  end,


  
  can_load_unload_vehicle = function(args, mod_name)
    AD.writeDebugNewBlock("Autodrive: Entered remote function can_load_unload_vehicle(%s, %s)",
                          {args, AD.enquote(mod_name or "")}, "line")

    AD.assert(args, "table", "table of arguments")
    AD.assert(mod_name, {"string", "nil"}, "name of the mod calling this function")

    local player = AD.ascertain_player(args.player)
    if not (player and player.valid) then
      AD.arg_err(player, "player specification")
    end

    local vehicle = args.vehicle
    AD.assert(vehicle, {"LuaEntity", "number"}, "vehicle entity or unit_number")

    local v_id = (type(vehicle) == "number") and
                    vehicle or
                    (vehicle.valid and vehicle.unit_number)


    local v_data = (mod.vehicles and mod.vehicles[v_id]) or               
                    (mod.on_vehicle_wagon and mod.on_vehicle_wagon[v_id]) 
AD.show("v_id", v_id)
AD.show("v_data", v_data)
AD.show("not v_data", not v_data)
AD.show("v_data.owner == player.index", v_data and v_data.owner == player.index)
AD.show("v_data.GCKI_locked_by == player.index", v_data and v_data.GCKI_locked_by == player.index)

    local ret = true
    local blocked_by

    if v_data then
      blocked_by = AD.ascertain_player(v_data and v_data.owner) 

      ret = (not blocked_by) or
            (not blocked_by.valid) or
            (blocked_by.index == player.index)
    end
AD.show("blocked_by", blocked_by)
AD.show("ret", ret)

    AD.writeDebug("%s: End of remote function can_load_unload_vehicle",
                    {script.mod_name})
    return ret, not ret and blocked_by or nil
  end,


  
  
  
  
  
  vehicle_wagons_migration = function(vehicles)
    AD.writeDebug("AD: Entered interface function vehicle_wagons_migration(%s)",
                    {AD.argprint(vehicles)})
    AD.assert(vehicles, "table", "vehicle data from Vehicle Wagons")

    if not next(vehicles) then
      AD.writeDebug("Nothing to do: received no data!")
      return
    end

    mod.on_vehicle_wagon = mod.on_vehicle_wagon or {}
    local vehicle

    local GCKI_owner, GCKI_locker
    for v, v_data in pairs(vehicles) do
      AD.show(v, v_data)
      vehicle = v_data.entity
      AD.writeDebugNewBlock("Add data for %s?", {AD.argprint(vehicle)})
      if vehicle and vehicle.valid then
        
        
        AD.writeDebugNewBlock("Migrate GCKI variables?")
        if v_data.GCKI_locker or v_data.GCKI_owner then
          AD.writeDebug("Yes: checking GCKI_owner!")
          GCKI_owner = AD.ascertain_player(v_data.GCKI_owner)
          if GCKI_owner and GCKI_owner.valid then
            AD.writeDebug("Setting GCKI_owned_by to %s!", {v_data.GCKI_owner})
            v_data.GCKI_owned_by = v_data.GCKI_locker
            v_data.GCKI_owner = nil
          else
            AD.writeDebug("%s GCKI owner!", {GCKI_owner and "No valid" or "No"})
          end

          AD.writeDebug("Checking GCKI_locker!")
          GCKI_locker = AD.ascertain_player(v_data.GCKI_locker)
          if GCKI_locker and GCKI_locker.valid then
            AD.writeDebug("Setting GCKI_locked_by to %s!", {v_data.GCKI_locker})
            v_data.GCKI_locked_by = v_data.GCKI_locker
            v_data.GCKI_locker = nil
          else
            AD.writeDebug("%s GCKI locker!", {GCKI_locker and "No valid" or "No"})
          end

        else
          AD.writeDebug("No: GCKI data found!")
        end

        AD.writeDebug("Adding data for %s!", {AD.argprint(vehicle)})
        mod.on_vehicle_wagon[vehicle.unit_number] = table.deepcopy(v_data)

      else
        AD.writeDebug("No: %s vehicle!", {vehicle and "no valid" or "no"})
      end
    end

    AD.writeDebug("AD: End of interface function vehicle_removed")
  end,


  
  
  vehicle_removed = function(vehicle, modname)
    AD.writeDebugNewBlock("Autodrive: Entered remote function vehicle_removed(%s, %s)",
                  {AD.argprint(vehicle) or "nil", AD.argprint(modname) or "nil"})

    AD.assert(vehicle, {"LuaEntity", "number"}, "vehicle or unit_number")
    local id = (type(vehicle) == "number" and vehicle) or
               (vehicle.valid and vehicle.unit_number)

    local state = id and mod.vehicles[id]
    if state then
      local pass_on_flags = {
        keep_color = true,
        keep_custom_name = true,
        ignore_GCKI = true,
      }

      AD.writeDebug("Removing %s!", {AD.argprint(state.entity) or "nil"})
      AD_vehicle.remove_vehicle(state, pass_on_flags)
    end


    
    local named = id and mod.named_vehicles.by_id[id]
    if named then
      named.not_available = true
      AD.writeDebug("Marked custom name %s as reserved!", {AD.enquote(named.name)})
    end

    AD.writeDebug("Autodrive: End of remote function vehicle_removed")
  end,



  
  
  
  can_rename_vehicle = function(args, mod_name)
    AD.writeDebugNewBlock("Autodrive: Entered remote function can_rename_vehicle(%s, %s)",
                  {args, AD.enquote(mod_name or "")}, "line")

    AD.assert(args.mod_name, {"string", "nil"}, "custom name")
    AD.assert(args.vehicle, {"number", "LuaEntity"}, "unit_number or entity")
    AD.assert(args.new_name, {"string"}, "custom name")
    local player = AD.ascertain_player(args.player)
    if not (player and player.valid) then
      AD.arg_err(player, "player specification")
    end

    AD.writeDebug("Autodrive: Tail call to AD_vehicle.can_rename_vehicle()")
    return AD_vehicle.can_rename_vehicle(args, mod_name)
  end,


  
  renamed_vehicle = function(args, mod_name)
    AD.writeDebugNewBlock("Autodrive: Entered remote function renamed_vehicle(%s, %s)",
                  {args, mod_name}, "line")

    AD.assert(mod_name, {"string", "nil"}, "mod name")

    local vehicle, player = args.vehicle, args.player
    local new_name, render_text_id = args.new_name, args.render_text_id

    AD.assert(vehicle, {"number", "LuaEntity"}, "unit_number or entity")
    AD.assert(new_name, {"string"}, "custom name")
    
    AD.assert(render_text_id, {"LuaRenderObject", "number", "nil"}, "render_text_id")

    local named_by = AD.ascertain_player(player)
    if not (named_by and named_by.valid) then
      AD.arg_err(player, "player specification")
    end
AD.show("named_by", named_by)

    AD.writeDebug("Changing name of %s!", {AD.argprint(vehicle) or "nil"})
    AD_vehicle.edit_vehicle_name(args, mod_name)

    AD.writeDebug("Autodrive: End of remote function renamed_vehicle")
  end,


  
  remove_custom_name = function(id_or_name, mod_name)
    AD.writeDebugNewBlock("Autodrive: Entered remote function remove_custom_name(%s, %s)",
                  {id_or_name, mod_name})

    AD.assert(id_or_name, {"number", "string"}, "unit_number")
    AD.assert(mod_name, {"string", "nil"}, "mod name")

    mod.named_vehicles = mod.named_vehicles or { by_id = {}, by_name = {} }
    local named = mod.named_vehicles

    local id = (type(id_or_name) == "number" and id_or_name) or
                named.by_name[id_or_name]

    if id and named.by_id[id] then
      AD.writeDebug("Removing custom name of %s!",
                    {AD.argprint(named.by_id[id].entity) or "nil"})
      AD_vehicle.remove_vehicle_name(id, mod_name)
    end

    AD.writeDebug("Autodrive: End of remote function remove_custom_name")
  end,


  
  
  
  get_custom_name = function(id_or_vehicle, mod_name)
    AD.writeDebugNewBlock("Autodrive: Entered remote function get_custom_name(%s, %s)",
                  {id_or_vehicle, mod_name})

    AD.assert(id_or_vehicle, {"number", "LuaEntity"}, "unit_number or entity")
    AD.assert(mod_name, {"string", "nil"}, "mod name")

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
AD.show("id", id)

    ret = id and mod.named_vehicles.by_id[id]
    
    
      
      
    

    AD.writeDebug("Autodrive: End of remote function get_custom_name")
    return ret
  end,


  
  sync_names = function(custom_names, mod_name)
    AD.writeDebugNewBlock("Autodrive: Entered remote function sync_names(%s, %s)",
                  {custom_names, mod_name})

    AD.assert(custom_names, "table", "table of custom names")
    AD.assert(mod_name, {"string", "nil"})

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
    AD.writeDebug("Added %s names, discarded %s.",
                  {added, discarded})

    AD.writeDebug("Autodrive: End of remote function sync_names")
    return mod.named_vehicles
  end,


  
  sync_colors = function(orig_colors, mod_name)
    AD.writeDebugNewBlock("Autodrive: Entered remote function sync_colors(%s, %s)",
      {orig_colors and "table ("..table_size(orig_colors).." entries)", mod_name})

    AD.assert(orig_colors, "table", "table of original vehicle colors")
    AD.assert(mod_name, {"string", "nil"})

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
    AD.writeDebug("Added %s vehicles, discarded %s.", {added, discarded})
AD.show("mod.vehicles_orig_color after merging", mod.vehicles_orig_color)
    
    
    
    ret = util.table.deepcopy(ours)
AD.show("returning", ret)

    
    AD_cleanup.vehicles_orig_color()
AD.show("mod.vehicles_orig_color after cleanup", mod.vehicles_orig_color)
AD.show("table_size(ours)", table_size(ours))
AD.show("table_size(ret)", table_size(ret))

    AD.writeDebug("Autodrive: End of remote function sync_colors")
    return ret
  end,


  
  exchange_mod_data = function(mod_data, mod_name)
    AD.writeDebugNewBlock("Autodrive: Entered remote function exchange_mod_data(%s, %s)",
      {mod_data, mod_name}, "line")

    AD.assert(mod_name, "string", "mod name")
    if mod_name ~= GCKI_NAME then
      AD.writeDebug("Nothing to do for mod \"%s\"!", {mod_name})
      return
    end

    AD.assert(mod_data, "table", "table with mod data")

AD.show("mod", mod)
    mod = storage

    local states = mod.vehicles
    local cnt = 0

    local owned, locked = mod_data.owned, mod_data.locked
    
    local locker, owner, updated

    
    AD.writeDebug("Updating list of prototypes supported by GCKI!")
    mod.GCKI_prototypes = {}
    for t, proto_types in pairs(mod_data.protos or AD.EMPTY_TAB) do
      for p_name, p in pairs(proto_types or AD.EMPTY_TAB) do
        mod.GCKI_prototypes[p_name] = true
        cnt = cnt + 1
      end
    end
    AD.writeDebug("Added %s prototypes!", {cnt})
AD.show("mod.GCKI_prototypes", mod.GCKI_prototypes)

    
    AD.writeDebug("Updating GCKI owners in vehicle list!")
    cnt = 0
    for s, state in pairs(states or AD.EMPTY_TAB) do
      owner = state.GCKI_owned_by
      locker = state.GCKI_locked_by
      updated = false

      if owned and owned[s] ~= owner then
        state.GCKI_owned_by = owned[s]
        AD.writeDebug("%s owner of vehicle %s!", {
          (owner and owned[s] and "Changed") or (not owner and "Added") or "Removed",
          s
        })
        updated = true
      end

      if locked and locked[s] ~= locker then
        state.GCKI_locked_by = locked[s]
        AD.writeDebug("%s locker of vehicle %s!", {
          (locker and locked and locked[s] and "Changed") or
           (not locker and "Added") or
           "Removed",
          s
        })
        updated = true
      end
      cnt = updated and cnt + 1 or cnt
    end
    AD.writeDebug("Updated locker and/or owner in data of %s vehicles!", {cnt})


    AD.writeDebug("Cleaning GCKI data!")
    AD_cleanup.GCKI_data()

    
    local ours = mod.prototypes and mod.prototypes.vehicles and
                                    mod.prototypes.vehicles.map
    local ret = {protos = {}, owned = {}}
    for t, proto_types in pairs(ours or AD.EMPTY_TAB) do
      for p_name, p in pairs(proto_types or AD.EMPTY_TAB) do
        ret.protos[p_name] = true
      end
    end

    cnt = 0
    for s, state in pairs(states) do
      if state.owner then
        ret.owned[s] = state.owner
        cnt = cnt + 1
      end
    end
    AD.writeDebug("%s vehicles have an Autodrive owner!", {cnt})
AD.show("ret", ret)

    AD.writeDebug("Autodrive: End of remote function exchange_mod_data")
    return ret
  end,


  
  
  store_orig_color = function(vehicle, color, mod_name)
    AD.writeDebugNewBlock("AD: Entered interface function store_orig_color!")

AD.show("vehicle", vehicle)
AD.show("color", color, "line")
AD.show("mod_name", mod_name)

    local condition = color and not AD.ascertain_color(color)
    color, mod_name = AD.swap_args(color, mod_name, condition)
AD.show("color after swap_args", color)
AD.show("mod_name after swap_args", mod_name)

    AD_vehicle.store_orig_color(vehicle, color, mod_name)

    AD.writeDebug("AD: End of function store_orig_color")
  end,


  
  
  mark_for_colorchange = function(vehicle, new_color, mod_name)
    AD.writeDebugNewBlock("Autodrive: Entered remote function mark_for_colorchange(%s, %s, \"%s\")",
                  {AD.argprint(vehicle), new_color, mod_name or "nil"})

    if vehicle and vehicle.valid and new_color then
      AD.writeDebug("Marking %s for coming color change!", AD.argprint(vehicle))
      AD_vehicle.mark_for_color_change(vehicle, new_color)
    else
      AD.writeDebug("Missing %s!",
                    {vehicle and vehicle.valid and "color" or "vehicle"})
    end

    AD.writeDebug("Autodrive: End of remote function mark_for_colorchange")
  end,


  
  
  
  
  store_related_rendering = function(vehicle_id, rendering_id, mod_name)
    AD.writeDebugNewBlock("Autodrive: Entered remote function store_related_rendering(%s, %s, %s)",
                  {vehicle_id, rendering_id, mod_name})

    AD.assert(vehicle_id, "number", "vehicle unit_number")
    AD.assert(rendering_id, {"LuaRenderObject", "number"}, "rendering ID")
    AD.assert(mod_name, {"string", "nil"}, "mod name or nil")

    local on_cam

    for p, p_data in pairs(mod.player_data) do
      on_cam = p_data.show_on_camera
      if on_cam and on_cam.id == vehicle_id then
        on_cam.related_rendering = rendering_id
        AD.writeDebug("Added mod.player_data[%s].related_rendering!", {p})
      end
    end

    AD.writeDebug("Autodrive: End of remote function store_related_rendering")
  end,



  
  set_GCKI_owner = function(vehicle, owner)
    AD.writeDebugNewBlock("Autodrive: Entered remote function set_GCKI_owner(%s, %s)",
                  {AD.argprint(vehicle), AD.argprint(owner)})

    local v_id = (type(vehicle) == "number" and vehicle) or
                 (AD_vehicle.is_autodrive_vehicle(vehicle) and vehicle.unit_number) or
                 nil

    mod.vehicles = mod.vehicles or {}
    local state = v_id and mod.vehicles[v_id]
AD.show("state.entity", state and state.entity or "no state")

    if state then
      if state.GCKI_owned_by == owner then
        AD.writeDebug("No change!")
      else
        state.GCKI_owned_by = owner
AD.show("Publishing state", state)
        AD_gui.gui_vehicle_publish(state)
      end
    else
      AD.writeDebug("Ignoring vehicle because it's not on the GUI.")
    end

    AD.writeDebug("Autodrive: End of remote function set_GCKI_owner()")
  end,


  
  set_GCKI_locker = function(vehicle, locker)
    AD.writeDebugNewBlock("Autodrive: Entered remote function set_GCKI_locker(%s, %s)",
                  {AD.argprint(vehicle), AD.argprint(locker)})

    AD.assert(vehicle, {"number", "LuaEntity"}, "vehicle specification")
    locker = AD.ascertain_player(locker)
    locker = locker and locker.valid and locker.index

    local v_id = (type(vehicle) == "number" and vehicle) or
                 (AD_vehicle.is_autodrive_vehicle(vehicle) and vehicle.unit_number) or
                 nil
    local state = v_id and mod.vehicles and mod.vehicles[v_id]
AD.show("state", state)

    if state then
      if state.GCKI_locked_by == locker then
        AD.writeDebug("No change!")
      else
        state.GCKI_locked_by = locker
AD.show("Publishing state", state)
        AD_gui.gui_vehicle_publish(state)
      end
    end

    AD.writeDebug("Autodrive: End of remote function set_GCKI_locker()")
  end,


  
  
  
  
  
  
  
  
  vehicle_proxy_destroyed = function(vehicle_data)
    AD.writeDebugNewBlock("autodrive: Entered interface function vehicle_proxy_destroyed")

    AD.writeDebug("Proxy for a stored vehicle has been removed!\nVehicle data: %s",
                  {vehicle_data})

    local name = vehicle_data and vehicle_data.autodrive_data and
                                  vehicle_data.autodrive_data.custom_name
    if name and mod.named_vehicles and
                mod.named_vehicles.by_name and
                mod.named_vehicles.by_name[name] then

      AD.writeDebug("Must release custom vehicle name \"%s\"!", {name})
      AD_vehicle.remove_vehicle_name(name, script.mod_name)
    end

    AD.writeDebug("autodrive: End of interface function vehicle_proxy_destroyed")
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



AD.entered_file("leave")
