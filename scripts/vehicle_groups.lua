AD.entered_file()

local vgroups = {}


require("scripts.vehicle_groups.groups_data")(vgroups)
require("scripts.vehicle_groups.groups_migration")(vgroups)


vgroups.dispatcher = require("scripts.vehicle_groups.dispatcher")
vgroups.formation  = require("scripts.vehicle_groups.formation")
vgroups.layout     = require("scripts.vehicle_groups.layout")
vgroups.matcher    = require("scripts.vehicle_groups.matcher")
vgroups.renderer   = require("scripts.vehicle_groups.renderer")
vgroups.validator  = require("scripts.vehicle_groups.validator")

AD.entered_file("leave")

return vgroups
