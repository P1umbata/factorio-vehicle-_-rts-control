


AD.entered_file()

local player_vehicles = {}
local gui_names = AD_gui_names.vehicles

local M = {
  player_vehicles = player_vehicles,
  gui_names = gui_names,
  col_names = gui_names.table_columns,
  tooltips = "AD-gui_vehicle-list-tooltips.",
}


require("scripts.gui.vehicles.fleet_buttons")(M)
require("scripts.gui.vehicles.filters")(M)
require("scripts.gui.vehicles.frames")(M)
require("scripts.gui.vehicles.rows")(M)
require("scripts.gui.vehicles.buttons")(M)
require("scripts.gui.vehicles.follow_tab")(M)
require("scripts.gui.vehicles.formation_tab")(M)
require("scripts.gui.vehicles.formation_preview")(M)
require("scripts.gui.vehicles.lifecycle")(M)
require("scripts.gui.vehicles.events")(M)

AD.entered_file("leave")
return player_vehicles
