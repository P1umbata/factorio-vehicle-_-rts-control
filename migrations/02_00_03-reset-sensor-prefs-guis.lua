

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end



local gui, player
local gui_names = AD_gui_names.vehicles_sensors

mod = storage

for p, p_data in pairs(mod.player_data or AD.EMPTY_TAB) do
  player = AD.ascertain_player(p)
  gui = player.gui.screen
  if gui[gui_names.frames.main] and gui[gui_names.frames.main].valid then
    gui[gui_names.frames.main].destroy()
end
end


