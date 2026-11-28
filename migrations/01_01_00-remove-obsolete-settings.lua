

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end




storage.player_settings = storage.player_settings or {}

local remove_this = "autodrive-follow-proximity"


for player, settings in pairs(storage.player_settings) do
  for setting, s in pairs(settings) do
    if setting == remove_this then
      storage.player_settings[player][setting] = nil
    end
  end
end


