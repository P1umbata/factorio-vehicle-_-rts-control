log("Entered file control.lua!")

AD = require(string.format("__%s__/common", script.mod_name))



AUTODRIVE_NAME = AD.modName
GCKI_NAME = "GCKI"






GCKI            = script.active_mods[GCKI_NAME] and true or false
GCKI_KEY_NAME   = "GCKI_car-key"



                    
SHORTWAVE       = script.active_mods[AD.shortwave_name] and true or false
NULLIUS         = script.active_mods["nullius"] and true or false
SHORTCUTS       = script.active_mods["Shortcuts-ick"] and true or false

BP_SANDBOXES    = script.active_mods["blueprint-sandboxes"] and true or false
TANK_WOODCUTTING= script.active_mods["SchallTankWoodcutting-autodrive-fix"] and
                    true or false

HAVE_QUALITY = script.active_mods["quality"] and true or false



mod = storage









if script.active_mods["gvv"] then
  require("__gvv__.gvv")()
  log("Enabled support for gvv!")
end

local root = "__vehicle-_-rts-control__."


AD_calc                               = AD.math_functions or require(root..'libs.math_functions')

AD_string                             = AD.string_functions
AD_collision                          = require(root..'scripts.pathing.collision_helpers')



AD_prototypes                         = require(root..'vehicle_lists')


AD_events                             = require(root..'scripts.events')
AD_remote                             = require(root..'scripts.remote_interface')


AD_custom_input                       = require(root..'scripts.events.custom_inputs')


AD_player                             = require(root..'scripts.players')
AD_force                              = require(root..'scripts.forces')
AD_vehicle                            = require(root..'scripts.vehicles')
AD_vehiclegroup                       = require(root..'scripts.vehicle_groups')
AD_cleanup                            = require(root..'scripts.cleanup')



AD_driving                            = require(root..'scripts.driving')
AD_path                               = require(root..'scripts.pathing')
AD_sensors                            = require(root..'scripts.sensors')



AD_settings_data                      = require(root..'scripts.gui.vehicles.settings_data')
AD_gui                                = require(root..'scripts.gui')


AD_gui_names                          = require(root..'scripts.gui.element_names')



AD_gui_vehicles                       = require(root..'scripts.gui.vehicles.main')
AD_gui_vehicles_map                   = require(root..'scripts.gui.map')
AD_gui_vehicles_camera                = require(root..'scripts.gui.camera')







max     = math.max
min     = math.min
abs     = math.abs
ceil    = math.ceil
floor   = math.floor
sqrt    = math.sqrt
random  = math.random


TICKS = {}


TICKS.STEAMROLL                    = 30


TICKS.RETRY_PATHING               = 60



TICKS.RETRY_CIRCUIT_PATHING       = 600


TICKS.CLEANUP_VEHICLES_INTERVAL   = 60 * 60 * 60 + 666 



TICKS.CLEANUP_RENDERINGS_INTERVAL = 60 * 60 * 15




TICKS.WAIT_FOR_CHUNK_MSG_DELAY    = 600




SPEED_CAP                         = 150



local function registered_msg(event)
  AD.writeDebug("Registered event \"%s\".", {event})
end










AD_event_lists = {
  player_events = {
    "on_player_created",
    "on_player_joined_game",
    "on_pre_player_left_game",
    "on_pre_player_removed",
    "on_player_driving_changed_state",
    "on_player_changed_force",
    "on_selected_entity_changed",
    "on_pre_player_mined_item",
    "on_player_cursor_stack_changed",
    "on_player_set_quick_bar_slot",
    "on_entity_settings_pasted",
  },
  filterable_vehicle_events = {
    "script_raised_built",
    "script_raised_revive",
    "script_raised_teleported",
    "on_player_mined_entity",
    "on_robot_mined_entity",
    "on_entity_died",
    "script_raised_destroy",
    "on_built_entity",
    "on_entity_cloned",
  },
  unfilterable_vehicle_events = {
    
    
    not GCKI and "on_entity_color_changed" or nil,
    
    "on_entity_damaged",
    
    not GCKI and "on_entity_renamed" or nil,
    "on_object_destroyed",
    "on_spider_command_completed",
  },

  force_events = {
    "on_force_created",
    "on_forces_merging",
    "on_forces_merged",
    "on_force_reset",
  },

  tech_events = {
    "on_research_finished",
    "on_research_reversed",
    
  },



  
  gui_events = {
    
    "on_gui_click",

    
    "on_gui_confirmed",

    
    "on_gui_text_changed",

    
    "on_gui_checked_state_changed",

    
    "on_gui_switch_state_changed",

    
    "on_gui_elem_changed",

    
    "on_gui_value_changed",

    
    "on_gui_selected_tab_changed",

    
    "on_gui_opened",
    "on_gui_closed",
    "on_gui_location_changed",
  },

  selectiontool_events = {
    "on_player_selected_area",
    "on_player_alt_selected_area",
    "on_player_reverse_selected_area",
    "on_player_alt_reverse_selected_area",
    "on_player_start_selected_area",
    "on_player_cancel_selected_area",
    "on_lua_shortcut",
  },

  optional_events = {
    "on_script_path_request_finished",
    
    "on_tick",
  },

  misc_filterable_events = {
    
  },

  custom_events_other_mods = {
    
    GCKI and "on_vehicle_changed_force" or nil,
    
    script.active_mods["SpidertronWeaponSwitcher"] and
      "on_spidertron_switched" or nil,
    
    script.active_mods["CustomColor"] and
      table.unpack({
        "car_saved", "car_removed", "car_paint_player", "car_return_color",
      }) or nil,
  },
}






AD_custom_input_lists = {
  
  regular = {
    ["autodrive-loop-patrol-order"] = "loop_patrol_order",
    ["autodrive-copy-vehicle-settings"] = "copy_vehicle_settings",
    ["autodrive-paste-vehicle-settings"] = "paste_vehicle_settings",
    ["autodrive-waypoint-decrement"] = "waypoint_decrement",
  },
  
  optional = {
    
    need_state = {
      [AD.custominput_name_cancel_path] = "player_cancelled_path",
    },
    
    need_vehicle = {
      [AD.custominput_name_emergency_stop] = "emergency_brake",
    },
    
    need_unlocktech = {
      [AD.custominput_name_remote_to_cursor] = "give_remote_control",
    },
  },
}



  
    
                  
    
  



  
                
  




  
    
                  
    
  







local tick_list = {
  
  TICKS.CLEANUP_VEHICLES_INTERVAL,
  
  
}

if next(tick_list) then
  script.on_nth_tick(tick_list, function(event)
    event.name = "on_nth_tick"
    AD_events.on_nth_tick(event)
  end)
  registered_msg("on_nth_tick")
end





script.on_init(function() AD_events.on_init({name = "on_init"}) end)
script.on_load(function() AD_events.on_load({name = "on_load"}) end)


script.on_configuration_changed(function(event)
  event.name = "on_configuration_changed"
  AD_events.on_configuration_changed(event)
end)

local events = defines.events

script.on_event(events.on_runtime_mod_setting_changed, AD_events.on_runtime_mod_setting_changed)
registered_msg("on_runtime_mod_setting_changed")




for p, player_event in pairs(AD_event_lists.player_events) do
  AD.show(p, player_event)
  if player_event then
    script.on_event(events[player_event], AD_events[player_event])
    registered_msg(player_event)
  end
end







for ve, vehicle_event in pairs(AD_event_lists.filterable_vehicle_events) do
  AD.show(ve, vehicle_event)
  if vehicle_event then
    script.on_event(events[vehicle_event], AD_events[vehicle_event])
    registered_msg(vehicle_event)
  end
end


  

    
      
      
    
  




for ve, vehicle_event in pairs(AD_event_lists.unfilterable_vehicle_events) do
AD.show(ve, vehicle_event)
  
  
  if vehicle_event then
    script.on_event(events[vehicle_event], AD_events[vehicle_event])
    registered_msg(vehicle_event)
  end
end





for fe, force_event in pairs(AD_event_lists.force_events) do
  AD.show(fe, force_event)
  if force_event then
    script.on_event(events[force_event], AD_events[force_event])
    registered_msg(force_event)
  end
end





for te, tech_event in pairs(AD_event_lists.tech_events) do
  AD.show(te, tech_event)
  if tech_event then
    script.on_event(events[tech_event], AD_events[tech_event])
    registered_msg(tech_event)
  end
end





for ge, gui_event in pairs(AD_event_lists.gui_events) do
  if events[gui_event] and AD_events[gui_event] then
    script.on_event(events[gui_event], AD_events[gui_event])
    registered_msg(gui_event)
  end
end






  
  






for event, event_filters in pairs(AD_event_lists.misc_filterable_events) do
  script.on_event(events[event], AD_events[event], event_filters)
  registered_msg(event)
end





for event_name, event_handler_name in pairs(AD_custom_input_lists.regular) do
  
  script.on_event(event_name, AD_custom_input[event_handler_name])
  registered_msg(event_name)
end






local log_event_data = function(event)
  AD.entered_event(event)
  AD.entered_event(event, "leave")
end

local log_events = {
  
  
  
  
  
}
for l, log_event in pairs(log_events) do
  if log_event then
    script.on_event(events[log_event], log_event_data)
    AD.show("Registered event ", log_event)
  end
end








do
  

    local allowed_vars = {
      data = true,
      game = true,
      mods = true,
      commands = true,
    }
  AD.show("allowed_vars", allowed_vars)
    setmetatable(_ENV, {
      __newindex  = function(self, key, value)    
        error('\n\n[ER Global Lock] Forbidden global *write*:\n' ..
              serpent.line({key = key or '<nil>', value = value or '<nil>'})..'\n')
      end,
      __index     = function(self, key)           
        if not allowed_vars[key] then
          error('\n\n[ER Global Lock] Forbidden global *read*:\n' ..
              serpent.line({key = key or '<nil>'})..'\n')
        end
      end
    })
end


AD.entered_file("leave")
return
