
local common_player = {}


require("scripts.players.helpers")(common_player)
require("scripts.players.selection")(common_player)
require("scripts.vehicle_groups.formation")(common_player)
require("scripts.players.on_selected_area")(common_player)
require("scripts.players.on_alt_selected_area")(common_player)
require("scripts.players.cursor_icons")(common_player)
require("scripts.players.cursor_selection_frames")(common_player)
require("scripts.players.cursor")(common_player)
require("scripts.players.quickbar")(common_player)

return common_player
