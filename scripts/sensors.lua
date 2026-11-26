AD.entered_file()

local sensors = {}


require("scripts.sensors.core.lookup")(sensors)

AD.entered_file("leave")

return sensors
