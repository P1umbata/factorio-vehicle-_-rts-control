


local Collision = {}

local CANDIDATE_NON_OBSTACLE_TYPES = {
  "resource", "item-entity", "fish", "corpse",
  "particle", "smoke", "speech-bubble", "sticker",
  "highlight-box", "flying-text", "unit", "projectile",
  "construction-robot", "logistic-robot", "item-request-proxy",
  "fire", "entity-ghost", "tile-ghost", "deconstructible-tile-proxy",
  "straight-rail", "curved-rail-a", "curved-rail-b", "half-diagonal-rail",
  "elevated-straight-rail", "elevated-curved-rail-a", "elevated-curved-rail-b", "elevated-half-diagonal-rail",
}

local cached_non_obstacle_types = nil
local cached_non_obstacle_and_vehicle_types = nil

function Collision.get_non_obstacle_filter_types(include_vehicles)
  if include_vehicles then
    if cached_non_obstacle_and_vehicle_types ~= nil then
      return cached_non_obstacle_and_vehicle_types
    end
  else
    if cached_non_obstacle_types ~= nil then
      return cached_non_obstacle_types
    end
  end

  local present = {}
  if prototypes and prototypes.entity then
    for _, proto in pairs(prototypes.entity) do
      present[proto.type] = true
    end
  end

  local base_list = {}
  for i = 1, #CANDIDATE_NON_OBSTACLE_TYPES do
    local t = CANDIDATE_NON_OBSTACLE_TYPES[i]
    if present[t] then
      base_list[#base_list + 1] = t
    end
  end
  cached_non_obstacle_types = base_list

  local veh_list = {}
  for i = 1, #base_list do
    veh_list[i] = base_list[i]
  end
  if present["car"] then
    veh_list[#veh_list + 1] = "car"
  end
  if present["spider-vehicle"] then
    veh_list[#veh_list + 1] = "spider-vehicle"
  end
  cached_non_obstacle_and_vehicle_types = veh_list

  return include_vehicles and cached_non_obstacle_and_vehicle_types or cached_non_obstacle_types
end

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








local prototype_collision_cache = {}

local function get_prototype_obstacle_info(ent)
  if not (ent and ent.valid) then return nil end
  local pname = ent.name
  local cached = pname and prototype_collision_cache[pname]
  if cached ~= nil and cached.has_obs_meta then
    return cached
  end

  local t = ent.type
  local proto = ent.prototype
  local e_mask = proto and proto.valid and proto.collision_mask
  local e_layers = e_mask and (e_mask.layers or e_mask) or nil
  local p_box = proto and proto.valid and proto.collision_box

  local hw, hh = 0, 0
  local has_box = false
  local has_pos_box = false
  if p_box and p_box.left_top and p_box.right_bottom then
    local w = math.abs(p_box.right_bottom.x - p_box.left_top.x)
    local h = math.abs(p_box.right_bottom.y - p_box.left_top.y)
    hw = w * 0.5
    hh = h * 0.5
    has_box = true
    has_pos_box = (p_box.right_bottom.x - p_box.left_top.x > 0)
  end

  local is_depot = (pname == "vehicle-depot" or pname == "aai-vehicle-depot" or (pname and string.find(pname, "vehicle%-depot") ~= nil))
  local is_rail = (t ~= "rail-ramp" and t ~= "rail-support" and string.find(t, "rail") ~= nil and string.find(t, "signal") == nil)
  local is_train_type = (t == "locomotive" or t == "cargo-wagon" or t == "fluid-wagon" or t == "artillery-wagon")
  local is_rock = false
  if t ~= "resource" then
    if t == "rock" or (proto and proto.valid and proto.count_as_rock_for_filtered_deconstruction) then
      is_rock = true
    elseif pname and (string.find(pname, "rock") or string.find(pname, "boulder") or string.find(pname, "rubble")) then
      is_rock = true
    end
  end

  local is_uncond_non_obs = is_depot or (
    t == "resource" or t == "item-entity" or t == "fish" or t == "corpse" or
    t == "particle" or t == "smoke" or t == "speech-bubble" or t == "sticker" or
    t == "highlight-box" or t == "flying-text" or t == "unit" or t == "projectile" or
    t == "construction-robot" or t == "logistic-robot" or t == "item-request-proxy" or
    t == "fire" or t == "entity-ghost" or t == "tile-ghost" or t == "deconstructible-tile-proxy"
  )

  local info = {
    hw = hw,
    hh = hh,
    has_box = has_box,
    p_box = p_box,
    has_obs_meta = true,
    has_pos_box = has_pos_box,
    e_layers = e_layers,
    is_uncond_non_obs = is_uncond_non_obs,
    is_rail = is_rail,
    is_train_type = is_train_type,
    is_tree = (t == "tree"),
    is_rock = is_rock,
    is_vehicle = (t == "car" or t == "spider-vehicle"),
    is_character = (t == "character"),
    is_cliff = (t == "cliff"),
    is_wall = (t == "wall"),
    is_gate = (t == "gate"),
    is_rail_elevated = (t == "rail-ramp" or t == "rail-support"),
  }

  if pname then
    prototype_collision_cache[pname] = info
  end
  return info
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

  local pinfo = get_prototype_obstacle_info(ent)
  if not pinfo then return false, nil end

  
  if pinfo.is_uncond_non_obs then
    return false, nil
  end

  
  local is_train = pinfo.is_train_type or (not pinfo.is_rail and ent.train ~= nil) or (pinfo.is_rail and ent.train ~= nil)
  if pinfo.is_rail and not is_train then
    return false, nil
  end

  
  if pinfo.is_gate then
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

  
  if is_train then
    return true, "train"
  end

  
  if pinfo.is_vehicle then
    if options and options.ignore_vehicles then
      return false, nil
    end
    if options and options.selected_ids and ent.unit_number and options.selected_ids[ent.unit_number] then
      return false, nil
    end
    return true, "vehicle"
  end

  
  if pinfo.is_character then
    return true, "character"
  end

  
  if pinfo.is_cliff then
    if mtype == "spider" then
      return false, nil
    end
    return true, "cliff"
  end

  
  if pinfo.is_wall then
    if mtype == "spider" then
      return false, nil
    end
    return true, "wall"
  end

  
  if pinfo.is_rail_elevated then
    if mtype == "spider" then
      return false, nil
    end
    return true, "solid"
  end

  
  if pinfo.is_tree then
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

  
  if pinfo.is_rock then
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

  
  local e_layers = pinfo.e_layers
  if e_layers and pinfo.has_pos_box then
    local v_mask_layers = options and options.v_mask_layers
    if not v_mask_layers and vehicle_ent then
      local v_proto = vehicle_ent.prototype
      local v_mask = v_proto and v_proto.collision_mask
      if v_mask then
        v_mask_layers = v_mask.layers or v_mask
      end
    end

    local v_layers = v_mask_layers and (v_mask_layers.layers or v_mask_layers)
    if v_layers and next(v_layers) then
      for layer_name, enabled in pairs(v_layers) do
        if enabled and e_layers[layer_name] then
          return true, "solid"
        end
      end
      return false, nil
    end

    if e_layers["is_object"] or e_layers["player"] or e_layers["car"] or e_layers["train"] then
      return true, "solid"
    end
  end

  return false, nil
end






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

  if type(ent) ~= "string" and ent.valid and ent.object_name == "LuaEntity" then
    return get_prototype_obstacle_info(ent)
  end

  local proto = (type(ent) ~= "string" and ent.object_name == "LuaEntityPrototype" and ent)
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

function Collision.dist_to_bbox_coords(px, py, min_x, max_x, min_y, max_y)
  local dx = 0
  if px < min_x then dx = min_x - px elseif px > max_x then dx = px - max_x end
  local dy = 0
  if py < min_y then dy = min_y - py elseif py > max_y then dy = py - max_y end
  return math.sqrt(dx * dx + dy * dy)
end

function Collision.dist_to_bbox(pos, ent)
  local min_x, max_x, min_y, max_y = Collision.master_get_entity_world_bbox(ent)
  if not min_x then
    local p = (ent and ent.valid and ent.position) or pos
    local dx = p.x - pos.x
    local dy = p.y - pos.y
    return math.sqrt(dx * dx + dy * dy)
  end

  return Collision.dist_to_bbox_coords(pos.x, pos.y, min_x, max_x, min_y, max_y)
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
