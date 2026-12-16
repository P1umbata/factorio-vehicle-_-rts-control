
local common_path = {}


require("scripts.pathing.masters.master_pathfind_flags")(common_path)
require("scripts.pathing.masters.master_collision_masks")(common_path)
require("scripts.pathing.masters.master_obstacle_classifier")(common_path)
require("scripts.pathing.masters.master_point_validator")(common_path)
require("scripts.pathing.masters.master_raycast")(common_path)
require("scripts.pathing.masters.master_spatial")(common_path)
require("scripts.pathing.masters.master_render_line")(common_path)
require("scripts.pathing.masters.master_waypoint_network")(common_path)


require("scripts.pathing.route_smoothing")(common_path)
require("scripts.pathing.dubins")(common_path)
require("scripts.pathing.helpers")(common_path)
require("scripts.pathing.radial_access")(common_path)
require("scripts.pathing.chunks")(common_path)
require("scripts.pathing.rendering")(common_path)
require("scripts.pathing.raycast")(common_path)
require("scripts.pathing.rescue")(common_path)
require("scripts.pathing.queue")(common_path)
require("scripts.pathing.engine_queue")(common_path)
require("scripts.pathing.wait_waypoints")(common_path)
require("scripts.pathing.patrol")(common_path)
require("scripts.pathing.airplane_takeoff")(common_path)
require("scripts.pathing.request")(common_path)
require("scripts.pathing.request_completion_handler")(common_path)
require("scripts.pathing.remove")(common_path)

return common_path
