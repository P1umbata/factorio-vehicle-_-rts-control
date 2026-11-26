

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end


AD.entered_file()



local names_map = {
  
  crashed           = "crashed_until_tick",
  steamroll         = "steamroll_until_tick",
  retry             = "repath_after_tick",
}

for v_id, v_data in pairs(storage.vehicles or AD.EMPTY_TAB) do
  for old, new in pairs(names_map) do
    if v_data[old] then
      v_data[new] = table.deepcopy(v_data[old])
      v_data[old] = nil
      AD.writeDebug("Moved storage.vehicles[%s].%s to storage.vehicles[%s].%s.",
                    {v_id, AD.enquote(old), v_id, AD.enquote(new)})
    end
  end
end


AD.entered_file("leave")
