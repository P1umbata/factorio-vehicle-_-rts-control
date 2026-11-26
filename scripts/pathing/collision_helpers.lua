


local Collision = {}

function Collision.is_tree_entity(ent)
  return ent and ent.valid and (ent.type == "tree")
end

function Collision.is_rock_entity(ent)
  if not (ent and ent.valid) then return false end
  local t = ent.type
  if t == "resource" then return false end
  if t == "rock" then return true end
  if ent.prototype and ent.prototype.count_as_rock_for_filtered_deconstruction then
    return true
  end
  local name = ent.name or ""
  if string.find(name, "rock") or string.find(name, "boulder") or string.find(name, "rubble") then
    return true
  end
  return false
end

function Collision.is_rail_entity(ent)
  if not (ent and ent.valid) then return false end
  local t = ent.type
  if t == "rail-ramp" or t == "rail-support" then return false end
  return (string.find(t, "rail") ~= nil and string.find(t, "signal") == nil)
end

function Collision.is_depot_entity(ent)
  if not (ent and ent.valid) then return false end
  local name = ent.name or ""
  return name == "vehicle-depot" or name == "aai-vehicle-depot" or string.find(name, "vehicle%-depot") ~= nil
end

function Collision.is_train_entity(ent)
  if not (ent and ent.valid) then return false end
  local t = ent.type
  return (ent.train ~= nil or t == "locomotive" or t == "cargo-wagon" or t == "fluid-wagon" or t == "artillery-wagon")
end

function Collision.is_controlled_vehicle(ent)
  if not (ent and ent.valid) then return false end
  local t = ent.type
  if t == "car" or t == "spider-vehicle" then
    return (mod and mod.vehicles and mod.vehicles[ent.unit_number] ~= nil)
  end
  return false
end

function Collision.is_non_obstacle_entity(ent)
  if not (ent and ent.valid) then return true end
  local t = ent.type
  if t == "resource" then return true end
  if Collision.is_depot_entity(ent) then return true end
  if Collision.is_rail_entity(ent) then return true end

  return t == "unit" or t == "projectile" or 
         t == "smoke" or t == "speech-bubble" or t == "sticker" or 
         t == "highlight-box" or t == "flying-text" or t == "construction-robot" or 
         t == "logistic-robot" or t == "item-entity" or t == "corpse" or 
         t == "particle" or t == "fish" or 
         t == "item-request-proxy" or t == "fire" or
         t == "entity-ghost" or t == "tile-ghost" or t == "deconstructible-tile-proxy"
end







function Collision.master_is_obstacle(ent, vehicle_or_context, options)
  if not (ent and ent.valid) then return false, nil end

  local vehicle_ent = nil
  local vehicle_unit = nil
  local v_force = nil
  local mtype = options and options.mtype

  if vehicle_or_context then
    if type(vehicle_or_context) == "table" and vehicle_or_context.entity then
      vehicle_ent = vehicle_or_context.entity
    elseif type(vehicle_or_context) == "table" and vehicle_or_context.unit_number and not vehicle_or_context.object_name then
      vehicle_unit = vehicle_or_context.unit_number
      v_force = vehicle_or_context.force
    else
      vehicle_ent = vehicle_or_context
    end
    if vehicle_ent and vehicle_ent.valid then
      vehicle_unit = vehicle_ent.unit_number
      v_force = vehicle_ent.force
    end
  end

  
  if vehicle_unit and ent.unit_number == vehicle_unit then
    return false, nil
  end

  
  if AD and AD.is_dummy and AD.is_dummy(ent) then
    return false, nil
  end

  local t = ent.type

  
  if t == "resource" or t == "item-entity" or t == "fish" or t == "corpse" or
     t == "particle" or t == "smoke" or t == "speech-bubble" or t == "sticker" or
     t == "highlight-box" or t == "flying-text" or t == "unit" or t == "projectile" or
     t == "construction-robot" or t == "logistic-robot" or t == "item-request-proxy" or
     t == "fire" or t == "entity-ghost" or t == "tile-ghost" or t == "deconstructible-tile-proxy" then
    return false, nil
  end

  
  if Collision.is_depot_entity(ent) then
    return false, nil
  end

  
  if Collision.is_rail_entity(ent) and not Collision.is_train_entity(ent) then
    return false, nil
  end

  
  if t == "gate" then
    local is_friendly_or_neutral = not v_force or ent.force == v_force or ent.force.name == "neutral" or (v_force.is_friend and v_force.is_friend(ent.force))
    if is_friendly_or_neutral then
      return false, nil
    end
    return true, "wall"
  end

  
  if not mtype then
    if vehicle_ent and AD_vehicle and AD_vehicle.master_get_vehicle_movement_type then
      mtype = AD_vehicle.master_get_vehicle_movement_type(vehicle_ent)
    else
      mtype = "ground"
    end
  end

  
  if mtype == "flying" then
    return false, nil
  end

  
  if Collision.is_train_entity(ent) then
    return true, "train"
  end

  
  if t == "car" or t == "spider-vehicle" then
    if options and options.ignore_vehicles then
      return false, nil
    end
    if options and options.selected_ids and ent.unit_number and options.selected_ids[ent.unit_number] then
      return false, nil
    end
    return true, "vehicle"
  end

  
  if t == "character" then
    return true, "character"
  end

  
  if t == "cliff" then
    if mtype == "spider" then
      return false, nil
    end
    return true, "cliff"
  end

  
  if t == "wall" then
    if mtype == "spider" then
      return false, nil
    end
    return true, "wall"
  end

  
  if t == "rail-ramp" or t == "rail-support" then
    if mtype == "spider" then
      return false, nil
    end
    return true, "solid"
  end

  
  if Collision.is_tree_entity(ent) then
    if mtype == "spider" then
      return false, nil
    end
    local avoid_trees = (options == nil or options.avoid_trees == nil) and true or options.avoid_trees
    if avoid_trees then
      return true, "tree"
    else
      return false, nil
    end
  end

  
  if Collision.is_rock_entity(ent) then
    if mtype == "spider" then
      return false, nil
    end
    local avoid_rocks = (options == nil or options.avoid_rocks == nil) and true or options.avoid_rocks
    if avoid_rocks then
      return true, "rock"
    else
      return false, nil
    end
  end

  
  if mtype == "spider" then
    return false, nil
  end

  
  local v_mask_layers = options and options.v_mask_layers
  if not v_mask_layers and vehicle_ent then
    local v_proto = vehicle_ent.prototype
    local v_mask = v_proto and v_proto.collision_mask
    if v_mask then
      v_mask_layers = v_mask.layers or v_mask
    end
  end

  if Collision.entity_blocks_vehicle(ent, v_mask_layers) then
    local box = ent.prototype and ent.prototype.collision_box
    if box and box.left_top and (box.right_bottom.x - box.left_top.x > 0) then
      return true, "solid"
    end
  end

  return false, nil
end


local prototype_collision_cache = {}






function Collision.master_get_prototype_collision(ent)
  if not ent then return nil end
  local name = (type(ent) == "string" and ent)
            or (ent.valid and ent.name)
            or (ent.name)
  if not name then return nil end

  local cached = prototype_collision_cache[name]
  if cached ~= nil then
    return cached
  end

  local proto = (type(ent) == "table" and ent.object_name == "LuaEntityPrototype" and ent)
             or (type(ent) == "table" and ent.valid and ent.object_name == "LuaEntity" and ent.prototype)
             or (prototypes.entity and prototypes.entity[name])

  local p_box = proto and proto.valid and proto.collision_box
  if p_box and p_box.left_top and p_box.right_bottom then
    local w = math.abs(p_box.right_bottom.x - p_box.left_top.x)
    local h = math.abs(p_box.right_bottom.y - p_box.left_top.y)
    cached = {
      hw = w * 0.5,
      hh = h * 0.5,
      has_box = true,
      p_box = p_box
    }
  else
    cached = {
      has_box = false
    }
  end

  prototype_collision_cache[name] = cached
  return cached
end







function Collision.master_get_entity_world_bbox(ent)
  if not (ent and ent.valid) then return nil end

  local p_data = Collision.master_get_prototype_collision(ent)
  if p_data and p_data.has_box then
    local pos = ent.position or { x = 0, y = 0 }
    local hw = p_data.hw
    local hh = p_data.hh

    local orient = ent.orientation
    local dir = ent.direction
    if orient and orient ~= 0 then
      local angle = orient * 2 * math.pi
      local ca = math.abs(math.cos(angle))
      local sa = math.abs(math.sin(angle))
      local eff_hw = hw * ca + hh * sa
      local eff_hh = hw * sa + hh * ca
      hw, hh = eff_hw, eff_hh
    elseif dir and (dir == defines.direction.east or dir == defines.direction.west) then
      hw, hh = hh, hw
    end

    return pos.x - hw, pos.x + hw, pos.y - hh, pos.y + hh
  end

  local bb = ent.bounding_box
  if bb and bb.left_top and bb.right_bottom then
    local lt = bb.left_top
    local rb = bb.right_bottom
    local min_x = (lt.x < rb.x) and lt.x or rb.x
    local max_x = (lt.x > rb.x) and lt.x or rb.x
    local min_y = (lt.y < rb.y) and lt.y or rb.y
    local max_y = (lt.y > rb.y) and lt.y or rb.y
    return min_x, max_x, min_y, max_y
  end

  local p = ent.position or { x = 0, y = 0 }
  return p.x, p.x, p.y, p.y
end




function Collision.get_entity_world_collision_box(ent)
  local min_x, max_x, min_y, max_y = Collision.master_get_entity_world_bbox(ent)
  if not min_x then return nil end
  return {
    left_top = { x = min_x, y = min_y },
    right_bottom = { x = max_x, y = max_y }
  }
end

function Collision.dist_to_bbox(pos, ent)
  local box = Collision.get_entity_world_collision_box(ent)
  if not (box and box.left_top and box.right_bottom) then
    local p = ent.position or pos
    return math.sqrt((p.x - pos.x)^2 + (p.y - pos.y)^2)
  end

  local lt = box.left_top
  local rb = box.right_bottom
  local min_x = (lt.x < rb.x) and lt.x or rb.x
  local max_x = (lt.x > rb.x) and lt.x or rb.x
  local min_y = (lt.y < rb.y) and lt.y or rb.y
  local max_y = (lt.y > rb.y) and lt.y or rb.y

  local dx = 0
  if pos.x < min_x then dx = min_x - pos.x elseif pos.x > max_x then dx = pos.x - max_x end
  local dy = 0
  if pos.y < min_y then dy = min_y - pos.y elseif pos.y > max_y then dy = pos.y - max_y end

  return math.sqrt(dx * dx + dy * dy)
end


function Collision.entity_blocks_vehicle(ent, v_mask_layers)
  if not (ent and ent.valid) then return false end
  local proto = ent.prototype
  local e_mask = proto and proto.collision_mask
  if not e_mask then return false end
  local e_layers = e_mask.layers or e_mask
  if not e_layers then return false end

  local v_layers = v_mask_layers and (v_mask_layers.layers or v_mask_layers)
  if v_layers and next(v_layers) then
    for layer_name, enabled in pairs(v_layers) do
      if enabled and e_layers[layer_name] then
        return true
      end
    end
    return false
  end

  
  return (e_layers["is_object"] or e_layers["player"] or e_layers["car"] or e_layers["train"]) == true
end


local tile_prototype_cache = {}







function Collision.master_get_tile_info(tile)
  if not (tile and tile.valid) then return nil end
  local name = tile.name
  if not name then return nil end

  local cached = tile_prototype_cache[name]
  if cached ~= nil then
    return cached
  end

  local proto = tile.prototype
  local t_mask = proto and proto.collision_mask
  local t_layers = t_mask and (t_mask.layers or t_mask) or {}

  local is_water_layer = t_layers["water_tile"] or t_layers["water"] or t_layers["water_layer"] or false

  local tname = string.lower(name)
  local is_void = (tname == "out-of-map") or (string.find(tname, "void") ~= nil)
  local is_lava = (string.find(tname, "lava") ~= nil)

  local is_water = is_water_layer or is_lava or
    (string.find(tname, "water") ~= nil) or
    (string.find(tname, "ocean") ~= nil) or
    (string.find(tname, "river") ~= nil) or
    (string.find(tname, "lake") ~= nil) or
    (string.find(tname, "sea") ~= nil) or
    (string.find(tname, "pond") ~= nil) or
    (string.find(tname, "acid") ~= nil) or
    (string.find(tname, "submerged") ~= nil) or
    (string.find(tname, "wetland") ~= nil) or
    (string.find(tname, "slime") ~= nil) or
    (string.find(tname, "oil%-ocean") ~= nil) or
    (string.find(tname, "ammoniacal") ~= nil) or
    (string.find(tname, "deep") ~= nil) or
    is_void

  cached = {
    name = name,
    layers = t_layers,
    is_water = is_water,
    is_void = is_void,
    is_lava = is_lava,
  }

  tile_prototype_cache[name] = cached
  return cached
end




function Collision.tile_blocks_vehicle(tile, v_mask_layers)
  if not (tile and tile.valid) then return true end
  if not v_mask_layers then return false end

  local info = Collision.master_get_tile_info(tile)
  local t_layers = info and info.layers
  if not t_layers then return false end

  for layer_name, enabled in pairs(v_mask_layers) do
    if enabled and t_layers[layer_name] then
      return true
    end
  end
  return false
end






function Collision.master_is_tile_impassable(tile, mtype, v_mask_layers)
  if not (tile and tile.valid) then return true end

  
  if v_mask_layers and Collision.tile_blocks_vehicle(tile, v_mask_layers) then
    return true
  end

  local info = Collision.master_get_tile_info(tile)
  if not info then return true end

  
  if info.is_void then
    return true
  end

  
  if mtype == "water" then
    
    return not info.is_water
  elseif mtype == "amphibious" then
    
    return info.is_lava
  elseif mtype == "spider" then
    
    return info.is_water
  else 
    
    return info.is_water
  end
end

function Collision.is_water_tile(surface, pos, v_mask_layers)
  if not (surface and pos and pos.x and pos.y) then return true end
  local tile = surface.get_tile(math.floor(pos.x), math.floor(pos.y))
  if not (tile and tile.valid) then return true end

  if v_mask_layers and Collision.tile_blocks_vehicle(tile, v_mask_layers) then
    return true
  end

  local info = Collision.master_get_tile_info(tile)
  return info and info.is_water or false
end

function Collision.is_water_tile_near(surface, px, py, r, v_mask_layers)
  local r_int = math.ceil(r)
  local r_sq = r * r
  for dy = -r_int, r_int do
    for dx = -r_int, r_int do
      if (dx * dx + dy * dy) <= r_sq then
        local tile = surface.get_tile(px + dx, py + dy)
        if not tile or not tile.valid then return true end

        if v_mask_layers and Collision.tile_blocks_vehicle(tile, v_mask_layers) then
          return true
        end

        local info = Collision.master_get_tile_info(tile)
        if info and info.is_water then
          return true
        end
      end
    end
  end
  return false
end

return Collision
