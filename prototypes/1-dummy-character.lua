AD.entered_file()





local function make_dummy_prototype(name)
  local char = table.deepcopy(data.raw.character.character)
  char.name = name
  char.character_corpse = nil
  char.selectable_in_game = false
  char.crafting_categories = nil
  char.loot_pickup_distance = 0
  char.alert_when_damaged = true
  char.create_ghost_on_death = false
  char.prevent_jetpack = true
  char.minime_ignore_me = true
  return char
end

local dummy_legacy = make_dummy_prototype(AD.dummy_passenger_name)
local dummy_gate   = make_dummy_prototype(AD.dummy_gate_name)
local dummy_combat = make_dummy_prototype(AD.dummy_combat_name)

local char_proto = data.raw.character and data.raw.character.character
local base_box = (char_proto and char_proto.selection_box and table.deepcopy(char_proto.selection_box)) or {{-0.4, -1.4}, {0.4, 0.2}}
local pad = 0.25 
local char_sel_box = {
  {base_box[1][1] - pad, base_box[1][2] - pad},
  {base_box[2][1] + pad, base_box[2][2] + pad}
}

local proxy = {
  type = "simple-entity-with-owner",
  name = AD.player_proxy_name,
  localised_name = {"entity-name.character"},
  icon = "__core__/graphics/empty.png",
  icon_size = 1,
  flags = {
    "not-on-map",
    "placeable-off-grid",
    "not-blueprintable",
    "not-deconstructable",
    "no-automated-item-removal",
    "no-automated-item-insertion",
  },
  collision_mask = {layers = {}},
  selection_box = char_sel_box,
  selectable_in_game = true,
  picture = {
    filename = "__core__/graphics/empty.png",
    width = 1,
    height = 1,
    frame_count = 1,
  },
}

local waypoint_marker = {
  type = "container",
  name = AD.waypoint_marker_name,
  localised_name = {"entity-name.autodrive-waypoint-marker"},
  icon = "__core__/graphics/empty.png",
  icon_size = 1,
  flags = {
    "not-on-map",
    "placeable-off-grid",
    "not-repairable",
    "not-blueprintable",
    "not-deconstructable",
    "no-automated-item-removal",
    "no-automated-item-insertion",
    "not-rotatable",
  },
  collision_mask = {layers = {}},
  selection_box = {{-0.7, -0.7}, {0.7, 0.7}},
  selectable_in_game = true,
  inventory_size = 1,
  picture = {
    filename = "__core__/graphics/empty.png",
    width = 1,
    height = 1,
    frame_count = 1,
  },
  minable = {mining_time = 2.0, result = nil},
}

data:extend({dummy_legacy, dummy_gate, dummy_combat, proxy, waypoint_marker})
AD.created_msg(dummy_gate)
AD.created_msg(dummy_combat)
AD.created_msg(proxy)
AD.created_msg(waypoint_marker)


AD.entered_file("leave")
