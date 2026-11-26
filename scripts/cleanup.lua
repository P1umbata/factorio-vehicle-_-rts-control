AD.entered_file()

local cleanup = {}


require("scripts.cleanup.vehicles")(cleanup)
require("scripts.cleanup.gui")(cleanup)
require("scripts.cleanup.player_force")(cleanup)




cleanup.cleanup_all_vehicle_lists = function(flags)
  AD.entered_function({flags})

  AD.assert(flags, {"table", "nil"}, "nil or table of flags")
  local ignore_GCKI = flags and flags.ignore_GCKI
  local keep_gui = flags and flags.keep_gui

  local pass_on_flags = {
    keep_gui = true,
    skip_event_check = true,
    ignore_GCKI = ignore_GCKI,
  }

  local change_cnt, gui_forces = 0, {}
  local c, f

  local update = function()
    change_cnt = change_cnt + c
    for f_name, f_state in pairs(f) do
      gui_forces[f_name] = true
    end
  end

  
  c, f = cleanup.AD_vehicles(pass_on_flags)
  update()

  
  c, f = cleanup.player_data(pass_on_flags)
  update()

  
  c, f = cleanup.invalid_players()
  update()

  
  c, f = cleanup.named_vehicles(pass_on_flags)
  update()

  
  c, f = cleanup.GCKI_data(pass_on_flags)
  update()

  
  cleanup.force_data()

  
  cleanup.vehicles_orig_color()

  
  cleanup.invalid_chunk_requests()

  if not keep_gui and change_cnt > 0 then
    for f_name, f_state in pairs(gui_forces) do
      AD_gui.initialize_guis(f_name)
    end
  end

  AD.entered_function("leave")
end

AD.entered_file("leave")
return cleanup
