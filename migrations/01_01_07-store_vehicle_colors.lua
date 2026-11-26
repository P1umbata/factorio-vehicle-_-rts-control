

if script.mod_name ~= "autodrive" then
  AD.entered_file("leave", "Nothing to do for mod \""..script.mod_name.."\"!")
  return
end


AD.entered_file()





local v_colors = storage.vehicles_orig_color

if not v_colors then
  storage.vehicles_orig_color = {}
  AD.writeDebug("Initialized storage.vehicles_orig_color!")

  v_colors = storage.vehicles_orig_color

  
  
  local vehicles
  
  for s, surface in pairs(game.surfaces) do
    AD.writeDebugNewBlock("Looking for vehicles on %s", {AD.argprint(surface)})

    
    
    vehicles = surface.find_entities_filtered({type = AD.vehicle_types})
    for v, vehicle in pairs(vehicles) do
      v_colors[vehicle.unit_number] = {
        entity = vehicle,
        color = util.table.deepcopy(vehicle.color)
      }
      AD.writeDebug("Stored color of %s: %s",
                    {AD.argprint(vehicle), vehicle.color}, "line")
    end
  end

else
  AD.writeDebug("Table storage.vehicles_orig_color already exists!")
end



AD.writeDebugNewBlock("Trying to move vehicle colors to new table!")
storage.vehicles_orig_color = storage.vehicles_orig_color or {}
for v, v_data in pairs(storage.vehicles or AD.EMPTY_TAB) do
  AD.show(v, v_data)
  
  if v_data.orig_color then
    storage.vehicles_orig_color[v].color = table.deepcopy(v_data.orig_color)
    AD.writeDebug("Transferred storage.AD_vehicles[%s].orig_color!", {v})

    v_data.orig_color = nil
    AD.writeDebug("Removed storage.vehicles[%s].orig_color!", {v})
  end
end


AD.entered_file("leave")
