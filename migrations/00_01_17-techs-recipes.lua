


if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end


AD.entered_file()


local check = function(force, techname)
  if force.technologies[techname] ~= nil and force.technologies[techname].researched then
    force.reset_technologies()
  end
end

for i, force in pairs(game.forces) do
  force.reset_recipes()
  force.reset_technologies()
  check(force, 'autodriving')
  check(force, 'automobilism')
  check(force, 'circuit-network')
  check(force, 'gate')
  check(force, 'logistic-robotics')
  check(force, 'military')
  check(force, 'rail-signals')
end

local mod_gui = require("mod-gui")

local function gui_remove(player)
  if mod_gui and mod_gui.get_frame_flow(player).autodrive_gui then
    mod_gui.get_frame_flow(player).autodrive_gui.destroy()
  end
end

for p, player in pairs(game.players) do
  if player.valid then
    gui_remove(player)
  end
end



AD.entered_file("leave")
