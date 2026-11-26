AD.entered_file()

local common_vehicle = {}


require("scripts.vehicles.movement")(common_vehicle)
require("scripts.vehicles.state")(common_vehicle)
require("scripts.vehicles.sensors_grid")(common_vehicle)
require("scripts.vehicles.rendering_ui")(common_vehicle)
require("scripts.vehicles.events")(common_vehicle)

return common_vehicle
