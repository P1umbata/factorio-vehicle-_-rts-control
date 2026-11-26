

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end


AD.entered_file()



storage.player_settings = storage.player_settings or {}

local remove_this = "autodrive-follow-proximity"


for player, settings in pairs(storage.player_settings) do
  for setting, s in pairs(settings) do
    if setting == remove_this then
      storage.player_settings[player][setting] = nil
      AD.writeDebug("Removed setting \"%s\" from settings of player %s!", {remove_this, player})
    end
  end
end



AD.entered_file("leave")
