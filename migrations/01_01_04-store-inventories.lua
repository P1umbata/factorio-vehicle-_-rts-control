

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end


AD.entered_file()



local vehicle, inventory_type

storage.vehicle_inventories_map = storage.vehicle_inventories_map or {}
local map = storage.vehicle_inventories_map

for v_id, v_data in pairs(storage.vehicles or AD.EMPTY_TAB) do
  vehicle = v_data.entity
  if vehicle and vehicle.valid then
    inventory_type = v_data.is_spider and "spider" or "car"
    map[v_id] = {
      fuel    = vehicle.get_fuel_inventory(),
      ammo    = vehicle.get_inventory(defines.inventory[inventory_type.."_ammo"]),
      trunk   = vehicle.get_inventory(defines.inventory[inventory_type.."_trunk"]),
    }
    AD.writeDebug("Stored inventories of %s.", {AD.argprint(vehicle)})
  end
end


AD.entered_file("leave")
