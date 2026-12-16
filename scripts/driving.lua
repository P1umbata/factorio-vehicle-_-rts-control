
local driving = {}


require("scripts.driving.masters.master_cruise_speed")(driving)
require("scripts.driving.masters.master_braking")(driving)
require("scripts.driving.masters.master_steering")(driving)


require("scripts.driving.stuck_detection")(driving)
require("scripts.driving.player_override")(driving)
require("scripts.driving.convoy")(driving)
require("scripts.driving.separation")(driving)
require("scripts.driving.navigation")(driving)
require("scripts.driving.idle_guard")(driving)
require("scripts.driving.wait_conditions")(driving)
require("scripts.driving.aura_dispatch")(driving)
require("scripts.driving.pathless")(driving)
require("scripts.driving.shadow_timers")(driving)
require("scripts.driving.pending_stop")(driving)
require("scripts.driving.tick_vehicle")(driving)

return driving
