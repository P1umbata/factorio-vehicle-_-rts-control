



local CollisionMasks = require("scripts.pathing.collision_masks")

return function(common_path)

  common_path.master_get_collision_mask = function(vehicle_or_proto, mtype, avoid_rocks, avoid_trees, options)
    local proto_mask = nil
    if vehicle_or_proto then
      if vehicle_or_proto.prototype and vehicle_or_proto.prototype.collision_mask then
        proto_mask = vehicle_or_proto.prototype.collision_mask
      elseif vehicle_or_proto.collision_mask then
        proto_mask = vehicle_or_proto.collision_mask
      elseif type(vehicle_or_proto) == "table" and (vehicle_or_proto.layers or not vehicle_or_proto.valid) then
        proto_mask = vehicle_or_proto
      end
    end

    if not mtype and AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and type(vehicle_or_proto) == "table" and vehicle_or_proto.valid then
      mtype = AD_vehicle.master_get_vehicle_movement_type(vehicle_or_proto)
    end

    if mtype == "spider" or (vehicle_or_proto and type(vehicle_or_proto) == "table" and vehicle_or_proto.valid and vehicle_or_proto.type == "spider-vehicle") then
      return CollisionMasks.get_spider_mask(proto_mask, avoid_rocks, avoid_trees, options)
    elseif mtype == "water" then
      return CollisionMasks.get_water_mask(proto_mask, avoid_rocks, avoid_trees, options)
    elseif mtype == "amphibious" then
      return CollisionMasks.get_amphibious_mask(proto_mask, avoid_rocks, avoid_trees, options)
    else
      return CollisionMasks.get_ground_mask(proto_mask, avoid_rocks, avoid_trees, options)
    end
  end

end
