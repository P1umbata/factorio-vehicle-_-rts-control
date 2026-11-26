AD.entered_file()

local common_force = {}


require("scripts.forces.tech")(common_force)
require("scripts.forces.registry")(common_force)

AD.entered_file("leave")

return common_force
