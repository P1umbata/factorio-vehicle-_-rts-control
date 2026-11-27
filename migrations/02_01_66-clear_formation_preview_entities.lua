if script.mod_name ~= "vehicle-_-rts-control" then
  return
end

if AD_gui_vehicles and AD_gui_vehicles.formation_preview and AD_gui_vehicles.formation_preview.hide_preview_frame then
  AD_gui_vehicles.formation_preview.hide_preview_frame(nil)
elseif AD and AD.clear_formation_preview_entities then
  AD.clear_formation_preview_entities()
end
