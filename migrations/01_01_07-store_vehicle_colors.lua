

if script.mod_name ~= "autodrive" then
  return
end







local v_colors = storage.vehicles_orig_color

if not v_colors then
  storage.vehicles_orig_color = {}

  v_colors = storage.vehicles_orig_color

  
  
  local vehicles
  
  for s, surface in pairs(game.surfaces) do

    
    
    vehicles = surface.find_entities_filtered({type = AD.vehicle_types})
    for v, vehicle in pairs(vehicles) do
      v_colors[vehicle.unit_number] = {
        entity = vehicle,
        color = util.table.deepcopy(vehicle.color)
      }
    end
  end

end


storage.vehicles_orig_color = storage.vehicles_orig_color or {}
for v, v_data in pairs(storage.vehicles or AD.EMPTY_TAB) do
  
  if v_data.orig_color then
    storage.vehicles_orig_color[v].color = table.deepcopy(v_data.orig_color)

    v_data.orig_color = nil
  end
end


