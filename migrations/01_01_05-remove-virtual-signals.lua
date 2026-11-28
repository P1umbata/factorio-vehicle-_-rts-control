

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end





if storage.prototypes and storage.prototypes.virtual_signals then
  storage.prototypes.virtual_signals = nil
end


