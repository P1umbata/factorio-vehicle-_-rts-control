

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end


AD.entered_file()

mod_gui = mod_gui or require("mod-gui")




local buttons, frames

for p, player in pairs(game.players) do
  buttons = mod_gui.get_button_flow(player)

  if (buttons and buttons.autodrive_toggle and buttons.autodrive_toggle.valid) then
    buttons.autodrive_toggle.destroy()
    AD.writeDebug("Removed toggle button of %s!", AD.argprint(player))
  end

  frames = mod_gui.get_frame_flow(player)
  if frames and frames.autodrive_gui and frames.autodrive_gui.valid then
    frames.autodrive_gui.destroy()
    AD.writeDebug("Removed GUI of %s!", AD.argprint(player))
  end
end


AD.entered_file("leave")
