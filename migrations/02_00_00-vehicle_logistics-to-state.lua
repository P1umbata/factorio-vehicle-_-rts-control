

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end


AD.entered_file()





AD.writeDebugNewBlock("Checking whether vehicles we control have native logistics!")
local vehicle, log_point
local logistic_member_index = defines.logistic_member_index.vehicle_storage

for s, state in pairs(storage.vehicles or AD.EMPTY_TAB) do
  vehicle = state.entity
  AD.writeDebugNewBlock("Add 'vehicle_logistics' to stored properties of %s?",
                        {AD.argprint(vehicle)})
  if vehicle and vehicle.valid then
    log_point = vehicle.get_logistic_point(logistic_member_index)
    if log_point and log_point.valid then
      AD.writeDebug("Adding 'logistic_point' to state of %s!",
                    {AD.argprint(vehicle)})
      state.logistic_point = log_point
    else
      AD.writeDebug("Ignoring %s: no logistic point!", {AD.argprint(vehicle)})
    end
  end
end



AD.entered_file("leave")
