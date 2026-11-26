

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end


AD.entered_file()




local mod = storage
mod.settings = mod.settings or {}
mod.player_settings = mod.player_settings or {}


AD.writeDebug("Adding global-runtime settings to global table.")

if settings and settings.global then
  
  
  
  
  
  mod.settings.tree_healing = AD.get_global_setting("autodrive-tree-collision-heals")
  
  mod.settings.friendly_entity_healing = AD.get_global_setting("autodrive-heal-friendly-on-collision")
end


local ps = mod.player_settings
for p, player in pairs(game.players) do
  AD.writeDebug("Adding player settings of %s to global table.",
                {AD.argprint(player)})
  ps[p] = ps[p] or {}
  ps[p].follow_proximity = player.mod_settings["autodrive-follow-proximity"].value
end



AD.entered_file("leave")
