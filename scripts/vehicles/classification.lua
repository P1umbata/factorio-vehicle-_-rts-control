


return function(common_vehicle)

  
  common_vehicle.is_excluded_vehicle = function(vehicle_or_name)
    if not vehicle_or_name then return false end
    local name = (type(vehicle_or_name) == "string" and vehicle_or_name) or
                 (vehicle_or_name.valid and vehicle_or_name.name)
    if not name then return false end

    
    if mod and mod.vehicle_exclusions and mod.vehicle_exclusions[name] then
      return true
    end

    
    if name:find("heli%-body") or name:find("rotor") or name:find("heli%-shadow") or
       name:find("heli%-burner") or name:find("heli%-floodlight") or name:find("collision") or
       name:find("raven2%-shadow") then
      return true
    end

    
    if name:find("%-_%-solid") or name:find("%-_%-ghost") or name:find("%-_%-driver") or name:find("%-_%-navigator") then
      return true
    end

    
    if name:find("%-_%-") and not name:find("heli%-entity%-_%-") then
      return true
    end

    
    if name:find("hidden%-equipment%-radar%-friend") or name:find("radar%-friend") then
      return true
    end

    
    local proto
    if type(vehicle_or_name) ~= "string" and vehicle_or_name.valid then
      proto = (vehicle_or_name.object_name == "LuaEntityPrototype" and vehicle_or_name) or vehicle_or_name.prototype
    elseif type(vehicle_or_name) == "string" and prototypes and prototypes.entity then
      proto = prototypes.entity[name]
    end
    if proto and proto.valid then
      local ok, is_unselectable = pcall(function() return proto:has_flag("not-selectable-in-game") end)
      if ok and is_unselectable then
        return true
      end
    end

    return false
  end

  
  common_vehicle.is_flying_vehicle = function(vehicle_or_state)
    if not vehicle_or_state then return false end
    local pname = (type(vehicle_or_state) == "string" and vehicle_or_state)
               or (vehicle_or_state.valid and vehicle_or_state.name)
               or (type(vehicle_or_state) == "table" and vehicle_or_state.entity and vehicle_or_state.entity.valid and vehicle_or_state.entity.name)
    if pname and common_vehicle.prototype_metrics_cache then
      local cached = common_vehicle.prototype_metrics_cache[pname]
      if cached and cached.is_flying ~= nil then
        return cached.is_flying
      end
    end
    local vehicle = vehicle_or_state
    if type(vehicle_or_state) == "table" and not vehicle_or_state.object_name and vehicle_or_state.entity then
      vehicle = vehicle_or_state.entity
    end
    if not (vehicle and vehicle.valid) then return false end

    local name = string.lower(vehicle.name or "")
    if name:find("aircraft") or name:find("plane") or name:find("jet") or name:find("heli") or
       name:find("flying") or name:find("shuttle") or name:find("gunship") or name:find("drone") or
       name:find("airship") or name:find("vtol") or name:find("flying%-platform") or
       name:find("bomber") or name:find("fighter") or name:find("interceptor") or
       name:find("dropship") or name:find("blimp") or name:find("balloon") or
       name:find("dirigible") or name:find("rotorcraft") or name:find("aerial") or
       name:find("airborne") or name:find("avian") or name:find("aviation") or
       name:find("aeroplane") or name:find("cargoplane") or name:find("helicopter") or
       name:find("raven2%-2") or
       name:find("zephyr") or name:find("^su%-") or name:find("^f%-") or name:find("^b%-") or name:find("^ac%-") then
      return true
    end

    local proto = (vehicle.object_name == "LuaEntityPrototype" and vehicle) or vehicle.prototype
    local mask = (proto and proto.collision_mask) or vehicle.collision_mask
    if not mask then return true end

    local layers = mask.layers or mask
    if not layers then return true end

    if layers["water_tile"] or layers["is_object"] or layers["player"] or layers["ground_tile"] or layers["cliff"] or layers["train"] or layers["car"] then
      return false
    end

    local has_any = false
    pcall(function()
      for k, v in pairs(layers) do
        if v == true then
          has_any = true
          break
        end
      end
    end)

    if has_any then
      return false
    end

    return true
  end

  
  common_vehicle.is_spider_vehicle = function(vehicle_or_state)
    if not vehicle_or_state then return false end
    local pname = (type(vehicle_or_state) == "string" and vehicle_or_state)
               or (vehicle_or_state.valid and vehicle_or_state.name)
               or (type(vehicle_or_state) == "table" and vehicle_or_state.entity and vehicle_or_state.entity.valid and vehicle_or_state.entity.name)
    if pname and common_vehicle.prototype_metrics_cache then
      local cached = common_vehicle.prototype_metrics_cache[pname]
      if cached and cached.is_spider ~= nil then
        return cached.is_spider
      end
    end
    local vehicle = vehicle_or_state
    if type(vehicle_or_state) == "table" and not vehicle_or_state.object_name and vehicle_or_state.entity then
      vehicle = vehicle_or_state.entity
    end
    if not (vehicle and vehicle.valid) then return false end
    return vehicle.type == "spider-vehicle"
  end

  
  common_vehicle.is_walking_spider = function(vehicle_or_state)
    if not vehicle_or_state then return false end
    local vehicle = vehicle_or_state
    if type(vehicle_or_state) == "table" and not vehicle_or_state.object_name and vehicle_or_state.entity then
      vehicle = vehicle_or_state.entity
    end
    if not (vehicle and vehicle.valid) then return false end

    if vehicle.type ~= "spider-vehicle" then return false end
    if common_vehicle.is_flying_vehicle(vehicle) then return false end
    return true
  end

  
  common_vehicle.is_water_vehicle = function(vehicle_or_state)
    if not vehicle_or_state then return false end
    local pname = (type(vehicle_or_state) == "string" and vehicle_or_state)
               or (vehicle_or_state.valid and vehicle_or_state.name)
               or (type(vehicle_or_state) == "table" and vehicle_or_state.entity and vehicle_or_state.entity.valid and vehicle_or_state.entity.name)
    if pname and common_vehicle.prototype_metrics_cache then
      local cached = common_vehicle.prototype_metrics_cache[pname]
      if cached and cached.is_water ~= nil then
        return cached.is_water
      end
    end
    local vehicle = vehicle_or_state
    if type(vehicle_or_state) == "table" and not vehicle_or_state.object_name and vehicle_or_state.entity then
      vehicle = vehicle_or_state.entity
    end
    if not (vehicle and vehicle.valid) then return false end

    if common_vehicle.is_flying_vehicle(vehicle) or vehicle.type == "spider-vehicle" then
      return false
    end

    local name = vehicle.name or ""
    if name:find("ironclad") or name:find("gunboat") or name:find("boat") or name:find("ship") or name:find("dreadnought") or name:find("barge") or name:find("cargo%-ship") then
      return true
    end

    local proto = (vehicle.object_name == "LuaEntityPrototype" and vehicle) or vehicle.prototype
    local mask = (proto and proto.collision_mask) or vehicle.collision_mask
    if mask then
      local layers = mask.layers or mask
      local collides_ground = layers["ground_tile"] or layers["ground-tile"] or false
      local collides_water = layers["player"] or layers["water_tile"] or layers["water"] or layers["water_layer"] or false
      if collides_ground and not collides_water then
        return true
      end
    end

    return false
  end

  
  common_vehicle.is_amphibious_vehicle = function(vehicle_or_state)
    if not vehicle_or_state then return false end
    local vehicle = vehicle_or_state
    if type(vehicle_or_state) == "table" and not vehicle_or_state.object_name and vehicle_or_state.entity then
      vehicle = vehicle_or_state.entity
    end
    if not (vehicle and vehicle.valid) then return false end

    if common_vehicle.is_flying_vehicle(vehicle) or vehicle.type == "spider-vehicle" or common_vehicle.is_water_vehicle(vehicle) then
      return false
    end

    local name = vehicle.name or ""
    if name:find("hovercraft") or name:find("amphibious") or name:find("^hover") then
      return true
    end

    local proto = (vehicle.object_name == "LuaEntityPrototype" and vehicle) or vehicle.prototype
    local mask = (proto and proto.collision_mask) or vehicle.collision_mask
    if mask then
      local layers = mask.layers or mask
      if layers["hovercraft"] then
        return true
      end
      local collides_ground = layers["ground_tile"] or layers["ground-tile"] or false
      local collides_water = layers["player"] or layers["water_tile"] or layers["water"] or layers["water_layer"] or false
      local collides_objects = layers["is_object"] or layers["object"] or layers["item"] or layers["train"] or layers["car"] or false
      if not collides_ground and not collides_water and collides_objects then
        return true
      end
    end

    return false
  end

  
  common_vehicle.is_ground_vehicle = function(vehicle_or_state)
    if not vehicle_or_state then return false end
    return common_vehicle.master_get_vehicle_movement_type(vehicle_or_state) == "ground"
  end

  
  common_vehicle.resolve_raw_movement_type = function(vehicle_or_state, opt_proto)
    if not vehicle_or_state then return "ground" end
    local target = vehicle_or_state
    if type(target) == "string" then
      target = opt_proto or (prototypes.entity and prototypes.entity[target])
      if not (target and target.valid) then return "ground" end
    elseif type(target) == "table" and not target.object_name and target.entity then
      target = target.entity
    end
    if not (target and target.valid) then return "ground" end

    if common_vehicle.is_flying_vehicle(target) then
      return "flying"
    elseif common_vehicle.is_spider_vehicle(target) then
      return "spider"
    elseif common_vehicle.is_water_vehicle(target) then
      return "water"
    elseif common_vehicle.is_amphibious_vehicle(target) then
      return "amphibious"
    else
      return "ground"
    end
  end

  
  common_vehicle.master_get_vehicle_movement_type = function(vehicle_or_state)
    if not vehicle_or_state then return "ground" end
    local pname = (type(vehicle_or_state) == "string" and vehicle_or_state)
               or (vehicle_or_state.valid and vehicle_or_state.name)
               or (type(vehicle_or_state) == "table" and vehicle_or_state.entity and vehicle_or_state.entity.valid and vehicle_or_state.entity.name)
    if pname and common_vehicle.prototype_metrics_cache then
      local cached = common_vehicle.prototype_metrics_cache[pname]
      if cached and cached.mtype then
        return cached.mtype
      end
    end
    if common_vehicle.master_get_prototype_data then
      local pdata = common_vehicle.master_get_prototype_data(vehicle_or_state)
      if pdata and pdata.mtype then
        return pdata.mtype
      end
    end
    return common_vehicle.resolve_raw_movement_type(vehicle_or_state)
  end
  common_vehicle.get_vehicle_movement_type = common_vehicle.master_get_vehicle_movement_type

  
  common_vehicle.is_flying_or_spider = function(vehicle_or_state)
    if not vehicle_or_state then return false end
    local vehicle = vehicle_or_state
    if type(vehicle_or_state) == "table" and not vehicle_or_state.object_name then
      if vehicle_or_state.is_spider or vehicle_or_state.movement_type == "flying" or vehicle_or_state.movement_type == "spider" then
        return true
      end
      if vehicle_or_state.entity then
        vehicle = vehicle_or_state.entity
      end
    end
    if not (vehicle and vehicle.valid) then return false end
    if vehicle.type == "spider-vehicle" then return true end
    if common_vehicle.is_flying_vehicle(vehicle) or common_vehicle.is_spider_vehicle(vehicle) then
      return true
    end
    local mtype = common_vehicle.master_get_vehicle_movement_type(vehicle)
    return (mtype == "flying" or mtype == "spider")
  end

  
  common_vehicle.is_autodrive_vehicle = function(vehicle)
    AD.entered_function({vehicle})
    AD.assert(vehicle, {"LuaEntity", "nil"}, "vehicle, or nil")

    local v = vehicle
    if not (v and v.valid) then return false end

    if common_vehicle.is_excluded_vehicle(v) then
      return false
    end

    local map = (mod and mod.prototypes and mod.prototypes.vehicles and mod.prototypes.vehicles.map) or
                (storage and storage.prototypes and storage.prototypes.vehicles and storage.prototypes.vehicles.map)
    if not map then
      return (v.type == "car" or v.type == "spider-vehicle")
    end
    local ret = (map[v.type] and map[v.type][v.name]) or false

    AD.show("Vehicle is of a valid prototype", ret and true)
    return ret
  end

  
  common_vehicle.is_GCKI_vehicle = function(vehicle)
    AD.entered_function({vehicle})
    AD.assert(vehicle, {"LuaEntity", "nil"}, "entity or nil")
    local ret = vehicle and vehicle.valid and mod.GCKI_prototypes and mod.GCKI_prototypes[vehicle.name]
    AD.show("Vehicle is supported by GCKI", ret or false)
    return ret
  end

  
  common_vehicle.is_car = function(state)
    AD.entered_function({state})
    local vehicle = state and state.entity
    local is_car = vehicle and vehicle.valid and (vehicle.type == "car")
    AD.entered_function("leave")
    return is_car
  end

end
