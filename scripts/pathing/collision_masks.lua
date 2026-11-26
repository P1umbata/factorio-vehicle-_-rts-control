


local CollisionMasks = {}


function CollisionMasks.get_ground_mask(proto_mask, avoid_rocks, avoid_trees, options)
  local layers = {}

  if proto_mask and (proto_mask.layers or type(proto_mask) == "table") then
    local src_layers = proto_mask.layers or proto_mask
    for k, v in pairs(src_layers) do
      if v then
        layers[k] = true
      end
    end
  end

  
  if not next(layers) then
    layers.player = true
    layers.train = true
    layers.car = true
    layers.is_object = true
  end

  if avoid_rocks == nil then avoid_rocks = true end
  if avoid_trees == nil then avoid_trees = true end

  if avoid_rocks or avoid_trees then
    layers.is_object = true
  end

  layers.cliff = true

  
  
  
  
  
  layers.water_tile = nil
  layers.object = nil
  layers.is_lower_object = nil
  layers.item = nil
  layers.floor = nil

  if options and options.ignore_vehicles then
    layers.car = nil
  end

  return { layers = layers }
end


function CollisionMasks.get_water_mask(proto_mask, avoid_rocks, avoid_trees)
  local layers = {}

  if proto_mask and (proto_mask.layers or type(proto_mask) == "table") then
    local src_layers = proto_mask.layers or proto_mask
    for k, v in pairs(src_layers) do
      if v and k ~= "player" then
        layers[k] = true
      end
    end
  end

  
  if not next(layers) then
    layers.ground_tile = true
    layers.cliff = true
  else
    layers.player = nil
  end

  if avoid_rocks == nil then avoid_rocks = false end
  if avoid_trees == nil then avoid_trees = false end

  if avoid_rocks or avoid_trees then
    layers.is_object = true
  end

  return { layers = layers }
end


function CollisionMasks.get_amphibious_mask(proto_mask, avoid_rocks, avoid_trees, options)
  local layers = {}

  if proto_mask and (proto_mask.layers or type(proto_mask) == "table") then
    local src_layers = proto_mask.layers or proto_mask
    for k, v in pairs(src_layers) do
      if v and k ~= "player" then
        layers[k] = true
      end
    end
  end

  
  if not next(layers) then
    layers.cliff = true
  else
    layers.player = nil
  end

  if avoid_rocks == nil then avoid_rocks = true end
  if avoid_trees == nil then avoid_trees = true end

  if avoid_rocks or avoid_trees then
    layers.is_object = true
  end

  layers.water_tile = nil
  layers.object = nil
  layers.is_lower_object = nil
  layers.item = nil
  layers.floor = nil

  if options and options.ignore_vehicles then
    layers.car = nil
  end

  return { layers = layers }
end


function CollisionMasks.get_spider_mask(proto_mask, avoid_rocks, avoid_trees)
  return {
    layers = {
      water_tile = true,
    },
    colliding_with_tiles_only = true,
  }
end

return CollisionMasks
