AD.entered_file()


AD.patterns = AD.patterns or {}






local protos = {}


local our_mod_data
if data then
  our_mod_data = data.raw["mod-data"][AD.mod_data_name].data
else
  our_mod_data = prototypes.mod_data[AD.mod_data_name]
end
AD.show("our_mod_data.data", our_mod_data.data)





local mod_proto_map = {}
do
  local map = mod_proto_map

  
  map["Avatars"] = {
    ["car"] = {
      blacklist = {
        "avatar-control-center",
        "avatar-remote-deployment-unit",
      },
    },
  }

  
  map["Companion_Drones"] = {
    ["spider-vehicle"] = {
      blacklist = {"companion"},
    },
  }

  
  local heli_data = {
    ["car"] = {
      whitelist = {
        "heli%-entity%-_%-",
      },
      blacklist = {
        "heli%-body.*",
        "rotor.*",
        "heli%-shadow.*",
        "heli%-burner.*",
        "heli%-floodlight.*",
        "heli%-.*collision.*",
      },
    },
    ["spider-vehicle"] = {
      blacklist = {
        "heli.*",
        "helicopter.*",
        "rotor.*",
      },
    },
  }
  map["HelicopterRevival"] = heli_data
  map["Helicopters"] = heli_data
  map["helicopter-revival"] = heli_data
  
  map["IndustrialRevolution"] = {
    ["car"] = {
      blacklist = {
        
        "monowheel",
        
        "limbo-car",
      },
    },
  }


  
  map["IndustrialRevolution3"] = {
    ["car"] = {
      blacklist = {
        
        "monowheel",
      },
    },
  }

  
  map["kj_40kbunker"] = {
    ["car"] = {
      blacklist = {"kj_40kbunker"},
    },
  }

  
  map["logicarts"] = {
    ["car"] = {
      blacklist = {"logicarts-car", "logicarts-car-electric"},
    },
  }
  
  map["logicarts2"] = map["logicarts"]    
  map["logicarts3"] = map["logicarts"]    

  
  
  map["Long_Range_Delivery_Drones"] = {
    ["car"] = {
      blacklist = {"long-range-delivery-drone"},
    },
  }

  
  map["maraxsis"] = {
    ["car"] = {
      blacklist = {"h2o-pressure-dome-collision"},
    },
  }

  
  map["RenaiTransportation"] = {
    ["car"] = {
      blacklist = {"RTPropCar"},
    },
  }

  
  map["Satisfactorio"] = {
    ["car"] = {
      blacklist = {
        "lookout-tower",
        "jump-pad-car",
        "jump-pad-flying",
        "hyper-tube-entrance-car",
        "zipline-flying",
        "parachute-flying",
        "jetpack-flying",
        "hover-pack-flying",
        "tractor",
        "truck",
        "explorer",
      },
    },
    ["spider-vehicle"] = {
      blacklist = {"drone"},
    }
  }

  
  map["space-exploration"] = {
    ["car"] = {
      blacklist = {"se%-spaceship%-obstacle%-.+%-vehicle"},
    },
  }

  
  map["shield-projector"] = {
    ["car"] = {
      blacklist = {"shield-projector-barrier"},
    },
  }

  
  map["space-spidertron"] = {
    ["spider-vehicle"] = {
      blacklist = {"ss%-docked%-.+"},
    },
  }

  
  
  map["SpidertronEnhancements"] = {
    ["spider-vehicle"] = {
      blacklist = {"spidertron%-enhancements%-dummy%-.+"},
    },
  }

  
  local raven_data = {
    ["car"] = {
      blacklist = {"raven2%-shadow"},
    },
  }
  map["raven_mk2_fork"] = raven_data
  map["raven_mk2"] = raven_data
  map["Raven"] = raven_data
end












  

  

  

  
                  

  
  
  
  
  
    
    
      
    
  

  

  

    
    
      
      
      
    
  

  
  



local function get_vehicles_from_patterns()
  AD.entered_function()

  local ret = {}
  local vehicles

  local pattern_lists = AD.patterns
AD.show("pattern_lists", pattern_lists)
  local add_it, filter


  our_mod_data.vehicle_prototypes_map = {}
  our_mod_data.autopilot_blacklist_map = {}

  for p, proto_type in ipairs(AD.vehicle_types) do
    filter = {filter = "type", type = proto_type}
    ret[proto_type] = {}
    our_mod_data.vehicle_prototypes_map[proto_type] = {}
    our_mod_data.autopilot_blacklist_map[proto_type] = {}

    
    vehicles = (data and data.raw[proto_type]) or
                
                (prototypes.get_entity_filtered({filter}))
AD.show("vehicles", data and type(vehicles) or vehicles)

    
    for name, proto in pairs(vehicles) do
      
      add_it = nil
      
      for w, w_pattern in pairs(pattern_lists.whitelist_vehicles[proto.type] or AD.EMPTY_TAB) do
AD.show("Whitelist pattern "..w, w_pattern)
        
        if name:find(w_pattern, 1, true) or name:find(w_pattern) then
          AD.writeDebug("Whitelisted pattern \"%s\" found!", {w_pattern})
          add_it = true
          break
        end
      end

      
      if not add_it then
        local flags = proto.flags
        local has_not_selectable = false
        if flags then
          for _, f in pairs(flags) do
            if f == "not-selectable-in-game" then
              has_not_selectable = true
              break
            end
          end
        end
        if proto.selectable_in_game ~= false and not has_not_selectable and not name:find("radar%-friend") then
          add_it = true
        else
          AD.writeDebug("Not selectable in game: %s", {name})
        end
      end

      AD.writeDebug("%s %s \"%s\"",
                        {add_it and "Adding" or "Ignoring", proto_type, name})
      if add_it then
        table.insert(ret[proto_type], name)
        table.insert(our_mod_data.vehicle_prototypes_map[proto_type], name)

        
        local is_autopilot_bl = false
        if proto.allow_passengers == false then
          is_autopilot_bl = true
        else
          local is_whitelisted = false
          for w, w_pattern in pairs(pattern_lists.whitelist_vehicles[proto.type] or AD.EMPTY_TAB) do
            if name:find(w_pattern, 1, true) or name:find(w_pattern) then
              is_whitelisted = true
              break
            end
          end
          if not is_whitelisted then
            for b, b_pattern in pairs(pattern_lists.blacklist_vehicles[proto.type] or AD.EMPTY_TAB) do
              if name:find(b_pattern, 1, true) or name:find(b_pattern) then
                is_autopilot_bl = true
                break
              end
            end
          end
        end
        if is_autopilot_bl then
          our_mod_data.autopilot_blacklist_map[proto_type][name] = true
        end
      end
    end
  end

  AD.writeDebug("Made list of suitable vehicles!")
AD.show("ret", ret)

  AD.entered_function("leave")
  return ret
end


local function get_combined_fuel_items(categories)
  AD.entered_function({categories})

  AD.assert(categories, {"table", "nil"}, "fuel categories")

  local ret = {}

  local fuel_cats = mod.prototypes.items.fuel_cats

  for c_name, c in pairs(categories or AD.EMPTY_TAB) do
    AD.writeDebugNewBlock("Looking for fuels from category %s!",
                          {AD.argprint(c_name)})
    for f_name, f_data in pairs(fuel_cats[c_name] or AD.EMPTY_TAB) do
      ret[f_name] = c_name
    end
  end
AD.show("ret", ret)

  AD.entered_function("leave")
  return next(ret) and ret
end













local function add_to_prototype_list(list, pattern)
  AD.entered_function({list, pattern})
  local add_it = true
  for l, l_pattern in pairs(list) do
    if l_pattern == pattern then
      AD.writeDebug("Pattern \"%s\" is already in list!", {pattern})
      add_it = false
      break
    end
  end

  if add_it then
    table.insert(list, pattern)
  end

  AD.entered_function("leave")
  return add_it
end



local function add_mod_patterns(patterns, mod_name, list)
  AD.entered_function({patterns, mod_name, list})

  AD.assert(patterns, "table", "table with patterns")
  AD.assert(mod_name, "string", "mod name")
  AD.assert(list, "string", "black- or whitelist")

  AD.mod_patterns = AD.mod_patterns or {}
  AD.mod_patterns[mod_name] = AD.mod_patterns[mod_name] or {}

  local target = AD.mod_patterns[mod_name]
  local list_changed

  for proto_type, proto_names in pairs(patterns) do
    target[proto_type] = target[proto_type] or {}
    target[proto_type][list] = target[proto_type][list] or {}

    for p, proto_name in pairs(proto_names) do
      if add_to_prototype_list(target[proto_type][list], proto_name) then
        list_changed = true
        AD.writeDebug("Added %s to mod_patterns[\"%s\"][\"%s\"][\"%s\"]",
                        {proto_name, mod_name, proto_type, list})
      end
    end
  end
AD.show("AD.mod_patterns", AD.mod_patterns)
AD.show("list_changed", list_changed)

  AD.entered_function("leave")
  return list_changed
end



local function remove_mod_patterns(patterns, mod_name, list)
  AD.entered_function({patterns, mod_name, list})

  AD.assert(patterns, "table", "table with patterns")
  AD.assert(mod_name, "string", "mod name")
  AD.assert(list, "string", "black- or whitelist")

  AD.mod_patterns = AD.mod_patterns or {}
  AD.mod_patterns[mod_name] = AD.mod_patterns[mod_name] or {}

  local target = AD.mod_patterns[mod_name]
  local list_changed

  if target then
    local stored_patterns

    
    for proto_type, proto_names in pairs(patterns) do
AD.show(proto_type, proto_names)

      if target[proto_type] and target[proto_type][list] then
        stored_patterns = target[proto_type][list]

        
        for p, proto_name in pairs(proto_names) do
          for p_index, pattern in pairs(stored_patterns) do
            if pattern == proto_name then
              table.remove(stored_patterns, p_index)
              list_changed = true
              AD.writeDebug("Removed mod_patterns[\"%s\"][\"%s\"][\"%s\"][%s]",
                              {mod_name, proto_type, list, p_index})
            end
          end

          if not next(stored_patterns) then
            target[proto_type][list] = nil
            AD.writeDebug("Removed mod_patterns[\"%s\"][\"%s\"][\"%s\"]",
                            {mod_name, proto_type, list})
          end
        end
      end

      if target[proto_type] and not next(target[proto_type]) then
        target[proto_type] = nil
        AD.writeDebug("Removed mod_patterns[\"%s\"][\"%s\"]", {mod_name, proto_type})
      end
    end

    if not next(target) then
      AD.mod_patterns[mod_name] = nil
      AD.writeDebug("Removed mod_patterns[\"%s\"]", {mod_name})
    end
AD.show("AD.mod_patterns", AD.mod_patterns)

  
  else
    AD.writeDebug("No pattern stored for mod \"%s\"!", {mod_name})
  end

  AD.entered_function("leave")
  return list_changed
end





local function clean_pattern_list(target)
  AD.entered_function({target})

  local removed_mod

  for mod_name, proto_data in pairs(target or AD.EMPTY_TAB) do
    if AD.check_mods(mod_name) then
      AD.writeDebug("Keeping patterns of mod \"%s\".", {mod_name})
    else
      target[mod_name] = nil
      removed_mod = true
      AD.writeDebug("Removed patterns of mod \"%s\".", {mod_name})
    end
  end

  AD.entered_function("leave")
  return removed_mod
end





local function make_blacklist_whitelist(mod_data, target)
  AD.entered_function({mod_data, target})

  AD.assert(mod_data, "table")
  AD.assert(target, "table")

  local target_list

  for mod_name, proto_data in pairs(mod_data) do
  AD.show("Data for "..mod_name, proto_data)
    if AD.check_mods(mod_name) then
      AD.writeDebug("Adding prototypes on account of mod \"%s\":", {mod_name})

      for proto_type, lists in pairs(proto_data) do
        AD.writeDebug("Looking for \"%s\" prototypes.", {proto_type})

        for list_name, patterns in pairs(lists) do
          target_list = target[list_name.."_vehicles"]
AD.show("target_list", target_list)
          for p, pattern in pairs(patterns) do
            
            if add_to_prototype_list(target_list[proto_type], pattern) then
              AD.writeDebug("Added \"%s\" to %s (\"%s\").",
                            {pattern, list_name, proto_type})
            end
          end
        end
      end
    end
  end
  AD.show("target", target)

  AD.entered_function("leave")
end






local function update_black_and_white_list()
  AD.entered_function()

  AD.mod_patterns = AD.mod_patterns or {}
  local source = AD.mod_patterns
  local target= AD.patterns
AD.show("source", source)
AD.show("target", target)

  
  target.blacklist_vehicles = {}
  target.whitelist_vehicles = {}

  for p, p_type in ipairs(AD.vehicle_types) do
    target.blacklist_vehicles[p_type] = {}
    target.whitelist_vehicles[p_type] = {}
  end

  
  make_blacklist_whitelist(source, target)

  AD.entered_function("leave")
end




local function add_patterns_to_list(patterns, mod_name, list)
  AD.entered_function({patterns, mod_name, list})

  
  
  AD.writeDebug("Trying to add new patterns to mod's list.")
  local new_patterns = add_mod_patterns(patterns, mod_name, list)

  AD.writeDebug("Removing data of inactive mods from mod_patterns!")
  local stored = AD.mod_patterns
  local removed = clean_pattern_list(stored)

  if new_patterns or removed then
    AD.writeDebug("Must update black- and whitelists!")
    update_black_and_white_list()

    
    AD.writeDebug("Rebuilding vehicle prototype map!")
    AD.vehicle_prototypes_map = protos.get_vehicle_prototypes_map()
  end

  AD.entered_function("leave")
end




local function remove_patterns_from_list(patterns, mod_name, list)
  AD.entered_function({patterns, mod_name, list})

  
  
  AD.writeDebug("Trying to remove patterns from mod's list.")
  local removed = remove_mod_patterns(patterns, mod_name, list)
AD.show("removed", removed)

  if removed then
    AD.writeDebug("Must update black- and whitelists!")
    update_black_and_white_list()

    AD.writeDebug("Rebuilding vehicle prototype map!")
    AD.vehicle_prototypes_map = protos.get_vehicle_prototypes_map()
  end

  AD.entered_function("leave")
end













local function vehicle_is_placed_by(vehicle)
  AD.entered_function({vehicle})

  
  
  if type(vehicle) ~= "table" or not (vehicle.type and vehicle.name) then
    AD.arg_err(vehicle, "vehicle specification")
  end

  
  local items = prototypes.get_item_filtered({
    {filter = "place-result", elem_filters = {
      {filter = "type", type = vehicle.type},
      {filter = "name", name = vehicle.name, mode = "and"}
    }}
  })

  
  
  
  
  if AD.is_custom_table_empty(items) then
AD.writeDebug("Custom table is empty -- no items!")
    local pattern_map = {
      ["aai-programmable-vehicles"] = { "%-_%-ghost", "%-_%-solid", },
    }
    local look_for

    for mod_name, patterns in pairs(pattern_map) do
      if script.active_mods[mod_name] then
        for p, pattern in pairs(patterns) do
          look_for = vehicle.name:match("^(.+)"..pattern)
          
          items = look_for and prototypes.get_item_filtered({
            {filter = "place-result", elem_filters = {
              {filter = "type", type = vehicle.type},
              {filter = "name", name = look_for, mode = "and"}
            }}
          })
          if items and not AD.is_custom_table_empty(items) then
            break
          end
        end
      end
    end
  end

  
  
  local item
  
  do
    

    for name, data in pairs(items or AD.EMPTY_TAB) do
      item = name
      break
    end
  end
AD.show("item", item)

  AD.entered_function({vehicle}, "leave")
  return item
end





local function init_pattern_list()
  AD.entered_function()

  
  
  local target = data and AD.mod_patterns or mod.prototypes.vehicles.mod_patterns

  
  
  AD.writeDebug("Adding mod patterns!")
  for mod_name, mod_data in pairs(mod_proto_map) do
    if AD.check_mods(mod_name) then
      target[mod_name] = table.deepcopy(mod_data)
      AD.writeDebug("Added patterns for mod \"%s\"!", {mod_name})
    end
  end

  
  AD.writeDebug("Pruning list of mod_patterns!")
  clean_pattern_list(target)

  AD.entered_function("leave")
end





protos.init_black_and_white_list = function()
  AD.entered_function()

  AD.mod_patterns = AD.mod_patterns or {}
  local source = AD.mod_patterns
  local target = AD.patterns

  target.blacklist_vehicles = target.blacklist_vehicles or {}
  target.whitelist_vehicles = target.whitelist_vehicles or {}

  for p, p_type in ipairs(AD.vehicle_types) do
    target.blacklist_vehicles[p_type] = target.blacklist_vehicles[p_type] or {}
    target.whitelist_vehicles[p_type] = target.whitelist_vehicles[p_type] or {}
  end

  
  AD.writeDebug("Initializing list of mod_patterns!")
  init_pattern_list()

  
  
  make_blacklist_whitelist(source, target)

  AD.entered_function("leave")
end






protos.add_blacklist_patterns = function(patterns, mod_name)
  AD.entered_function({patterns, mod_name})

  add_patterns_to_list(patterns, mod_name, "blacklist")

  AD.entered_function("leave")
end




protos.remove_blacklist_patterns = function(patterns, mod_name)
  AD.entered_function({patterns, mod_name})

  remove_patterns_from_list(patterns, mod_name, "blacklist")

  AD.entered_function("leave")
end




protos.add_whitelist_patterns = function(patterns, mod_name)
  AD.entered_function({patterns, mod_name})

  add_patterns_to_list(patterns, mod_name, "whitelist")

  AD.entered_function("leave")
end




protos.remove_whitelist_patterns = function(patterns, mod_name)
  AD.entered_function({patterns, mod_name})

  remove_patterns_from_list(patterns, mod_name, "whitelist")

  AD.entered_function("leave")
end













protos.get_vehicle_prototypes_map = function()
  AD.entered_function()
  local ret = {}

  local proto, guns, fuels

AD.show("our_mod_data", our_mod_data)
  
  
                              
  local proto_list = data and get_vehicles_from_patterns() or
                              our_mod_data.get("vehicle_prototypes_map")
AD.show("proto_list", proto_list)
  local consumption, proto_effectivity, burner_effectivity

  
    
  

  for proto_type, proto_names in pairs(proto_list) do
    ret[proto_type] = {}
    
      
                            
      
    

    for p, p_name in ipairs(proto_names) do
      
      if data then
        ret[proto_type][p_name] = true

        

      
      else
        proto = prototypes.entity[p_name]
AD.show("proto", proto)
        if proto then
          consumption                 = proto.consumption or 1
          proto_effectivity           = proto.effectivity or 1
          burner_effectivity          = proto.burner_prototype and
                                        proto.burner_prototype.effectivity or 1
          fuels                       = proto.burner_prototype and
                                        proto.burner_prototype.fuel_categories
AD.show("fuels", fuels)
          
                                        
          guns                        = proto.guns and next(proto.guns) and
                                        table.deepcopy(proto.indexed_guns) or nil
AD.show("guns", guns)




          
          ret[proto_type][p_name] = {
            
            
            placeable_by              = vehicle_is_placed_by({
                                          type = proto_type,
                                          name = p_name
                                        }),

            
            raw_accel_energy_per_tick = consumption * proto_effectivity * burner_effectivity,
            weight                    = proto.weight,
            friction_force            = proto.friction_force,
            terrain_friction_modifier = proto.terrain_friction_modifier,

            
            collision_box_size        = AD_calc.box_size(proto.collision_box),

            
            half_length               = AD_calc.box_size(proto.collision_box)/2,
            half_width                = AD_calc.box_width(proto.collision_box)/2,

            
            
            repair_speed_modifier     = proto.repair_speed_modifier,

            
            
            
            guns                      = next(guns or AD.EMPTY_TAB) and guns or nil,



            
            
            
            
            
            fuel_items                = get_combined_fuel_items(fuels),

            
            
            
            

            
            
            
            
            max_speed_data            = {},
          }
        end
      end
    end
  end
  AD.show("Return", ret)

  AD.entered_function("leave")
  return ret
end





protos.get_fuel_cats_items = function()
  AD.entered_function()

  local ret = {}

  local fuel_items = prototypes.get_item_filtered({ {filter = "fuel"} })
  local cat

  AD.writeDebug("Looking for fuel items!")
  for i_name, i_proto in pairs(fuel_items) do
AD.show("Checking item "..AD.enquote(i_name), i_proto)
    local cats = AD.get_item_fuel_categories(i_proto)
    if cats and next(cats) then
      for _, cat in pairs(cats) do
        ret[cat] = ret[cat] or {}
        ret[cat][i_name] = {
          fuel_speed_modifier = i_proto.fuel_top_speed_multiplier,
          fuel_accel_modifier = i_proto.fuel_acceleration_multiplier,
        }
AD.show("ret["..AD.enquote(cat).."]["..AD.enquote(i_name).."]", ret[cat][i_name])
        AD.writeDebug("Added item %s to fuel category %s!",
                      {AD.enquote(i_name), AD.enquote(cat)})
      end
    else
      AD.writeDebug("Ignored item %s!", {AD.enquote(i_name)})
    end
  end
  AD.show("Return", ret)

  AD.entered_function("leave")
  return ret
end


AD.entered_file("leave")

return protos
