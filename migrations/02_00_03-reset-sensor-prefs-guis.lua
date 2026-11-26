

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end


AD.entered_file()

local gui, player
local gui_names = AD_gui_names.vehicles_sensors

mod = storage
AD.show("mod.player_data", mod.player_data)
AD.show("gui_names", gui_names)

AD.writeDebugNewBlock("Trying to destroy GUIs for sensor preferences!")
for p, p_data in pairs(mod.player_data or AD.EMPTY_TAB) do
  AD.writeDebugNewBlock("Does player %s have a valid GUI?", {p})
  player = AD.ascertain_player(p)
  gui = player.gui.screen
AD.show("gui[gui_names.frames.main]", gui[gui_names.frames.main])
  if gui[gui_names.frames.main] and gui[gui_names.frames.main].valid then
    AD.writeDebug("Yes: destroying it!")
    gui[gui_names.frames.main].destroy()
  else
    AD.writeDebug("No!")
  end
end


AD.entered_file("leave")
