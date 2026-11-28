

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end







local vehicle, log_point
local logistic_member_index = defines.logistic_member_index.vehicle_storage

for s, state in pairs(storage.vehicles or AD.EMPTY_TAB) do
  vehicle = state.entity
  if vehicle and vehicle.valid then
    log_point = vehicle.get_logistic_point(logistic_member_index)
    if log_point and log_point.valid then
      state.logistic_point = log_point
end
  end
end


