AD.entered_file()







local names = {}
names.vehicles                          = {}
names.vehicles_mapview                  = {}
names.vehicles_camera                   = {}

local vehicles                          = names.vehicles
local vehicles_map                      = names.vehicles_mapview
local vehicles_camera                   = names.vehicles_camera

local vehicles_prefix                   = AD.gui_vehicles_prefix
local vehicles_map_prefix               = AD.gui_vehicles_map_prefix
local vehicles_camera_prefix            = AD.gui_vehicles_camera_prefix

local col_prefix




vehicles.buttons = {
  
  toggle_gui                            = vehicles_prefix.."toggle_button",
  
  main_frame_close                      = vehicles_prefix.."close_window_button",
  
}

vehicles.frames = {
  
  main                                  = vehicles_prefix.."main_frame",
}

vehicles.scroll_panes = {
  
  list_container                        = vehicles_prefix.."container",
}

vehicles.tables = {
  
  vehicle_list                          = vehicles_prefix.."list",
}
col_prefix = vehicles.tables.vehicle_list.."_"

vehicles.table_columns = {
  
  select                                = col_prefix.."select_",
  proto_name                            = col_prefix.."prototype_name_",
  id                                    = col_prefix.."id_",
  locate                                = col_prefix.."locate_",
  stop                                  = col_prefix.."stop_",
  follow                                = col_prefix.."follow_",
  owner                                 = col_prefix.."owner_",
  locked                                = col_prefix.."locked_",
}






vehicles_map.buttons = {
  
  main_frame_close                      = vehicles_map_prefix.."close_window_button",
}

vehicles_map.frames = {
  
  main                                  = vehicles_map_prefix.."main_frame",
}

vehicles_map.flows = {
  
  
  vehicle_name                          = vehicles_map_prefix.."vehicle_name",

  
  map_container                         = vehicles_map_prefix.."container",
}

vehicles_map.maps = {
  
  minimap                               = vehicles_map_prefix.."map",
}





vehicles_camera.buttons = {
  
  main_frame_close                      = vehicles_camera_prefix.."close_window_button",
}

vehicles_camera.frames = {
  
  main                                  = vehicles_camera_prefix.."main_frame",
}

vehicles_camera.flows = {
  
  
  vehicle_name                          = vehicles_camera_prefix.."vehicle_name",

  
  cam_container                         = vehicles_camera_prefix.."container",
}


vehicles_camera.cameras = {
  
  camera                                = vehicles_camera_prefix.."camera",
}




AD.show("Names of GUI elements", names)



AD.entered_file("leave")
return names
