
local common_events = {}
common_events.helper = {}


require("scripts.events.init_and_load")(common_events)
require("scripts.events.tick")(common_events)
require("scripts.events.player_events")(common_events)
require("scripts.events.entity_lifecycle")(common_events)
require("scripts.events.entity_updates")(common_events)
require("scripts.events.equipment_events")(common_events)
require("scripts.events.force_events")(common_events)
require("scripts.events.gui_events")(common_events)

return common_events
