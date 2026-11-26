AD.entered_file()





local inputs = {}


inputs.give_remote_control = {
    type = "custom-input",
    name = AD.custominput_name_remote_to_cursor,
    localised_name = {"controls.AD-give-remote-control"},
    localised_description = {"controls-description.AD-give-remote-control"},
    order = "a",
    key_sequence = "Q",
    consuming = "none",
    action = "lua",
}


inputs.cancel_path = {
    type = "custom-input",
    name = AD.custominput_name_cancel_path,
    localised_name = {"controls.AD-player-cancelled-path"},
    localised_description = {"controls-description.AD-player-cancelled-path"},
    order = "b",
    key_sequence = "",
    
    consuming = "none",
    action = "lua",
}


inputs.emergency_stop = {
    type = "custom-input",
    name = AD.custominput_name_emergency_stop,
    localised_name = {"controls.AD-emergency-stop"},
    localised_description = {"controls-description.AD-emergency-stop"},
    order = "c",
    key_sequence = "",
    consuming = "none",
    action = "lua",
}



inputs.loop_patrol_order = {
    type = "custom-input",
    name = "autodrive-loop-patrol-order",
    localised_name = {"controls.AD-loop-patrol-order"},
    localised_description = {"controls-description.AD-loop-patrol-order"},
    order = "f",
    key_sequence = "CONTROL + SHIFT + mouse-button-2",
    consuming = "game-only",
    action = "lua",
}



inputs.copy_vehicle_settings = {
    type = "custom-input",
    name = "autodrive-copy-vehicle-settings",
    localised_name = {"controls.autodrive-copy-vehicle-settings"},
    order = "i",
    key_sequence = "",
    linked_game_control = "copy-entity-settings",
    consuming = "none",
    action = "lua",
}


inputs.paste_vehicle_settings = {
    type = "custom-input",
    name = "autodrive-paste-vehicle-settings",
    localised_name = {"controls.autodrive-paste-vehicle-settings"},
    order = "j",
    key_sequence = "",
    linked_game_control = "paste-entity-settings",
    consuming = "none",
    action = "lua",
}


inputs.waypoint_decrement = {
    type = "custom-input",
    name = "autodrive-waypoint-decrement",
    localised_name = {"controls.autodrive-waypoint-decrement"},
    order = "k",
    key_sequence = "mouse-button-2",
    consuming = "none",
    action = "lua",
}


for i, input in pairs(inputs) do
  data:extend({input})
  AD.created_msg(input)
end




AD.entered_file("leave")
