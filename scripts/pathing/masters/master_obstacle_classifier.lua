



local Collision = require("scripts.pathing.collision_helpers")

return function(common_path)

  common_path.master_is_obstacle = function(ent, vehicle_or_context, options)
    return Collision.master_is_obstacle(ent, vehicle_or_context, options)
  end

end
