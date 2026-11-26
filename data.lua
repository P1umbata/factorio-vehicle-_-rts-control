log("Entered file __vehicle-_-rts-control__/data.lua!")
AD = require('common')


AD.patterns = {}






autodrive_global = autodrive_global or {}






autodrive_global.extend_grid_name_patterns = {
  
  
}


autodrive_global.blacklist_extend_grids = {
  
  
}



autodrive_global.blacklist_grid_sensors = {
  
  
}


























stage = "data"








mod_data = {
  type = "mod-data",
  name = AD.mod_data_name,
  data = {},
}
data:extend({mod_data})
AD.created_msg(mod_data)






AD.writeDebug("%s: Loading list of vehicle prototypes", {stage})
AD_prototypes = require("vehicle_lists")

for f, f_name in pairs({
  "add_blacklist_patterns", "add_whitelist_patterns",
  "remove_blacklist_patterns", "remove_whitelist_patterns",
}) do

  AD[f_name] = AD_prototypes[f_name]
end


AD.writeDebug("%s: Initializing black-/whitelist patterns for vehicle prototypes",
              {stage})
AD_prototypes.init_black_and_white_list()
AD.show("AD.patterns", AD.patterns)







AUTODRIVE_ICONPATH = AD.modRoot.."/graphics/"


AUTODRIVE_EQUIPMENT_CATEGORIES = {
  
  default = {
    name = AD.equipment_cat_names.default,
    short_name = "default",
    cnt = 0
  },
  
  
  
  no_ammo = {
    name = AD.equipment_cat_names.no_ammo,
    short_name = "no_ammo",
    cnt = 0
  },
  
  
  
  no_trunk = {
    name = AD.equipment_cat_names.no_trunk,
    short_name = "no_trunk",
    cnt = 0
  },
}


if mods["nullius"] then
  local subgroup_name = "autodrive-equipment"
  if not (data.raw["item-subgroup"] and data.raw["item-subgroup"][subgroup_name]) then
    local subgroup = {
      type = "item-subgroup",
      name = subgroup_name,
      group = "equipment",
      order = "autodrive"
    }
    data:extend({subgroup})
    AD.created_msg(subgroup)
    AD.show("data.raw["..subgroup.type.."]["..subgroup.name.."]",
            data.raw[subgroup.type][subgroup.name])
  end
  AUTODRIVE_CREATES_SUBGROUP = true
  AUTODRIVE_SUBGROUP = subgroup_name
else
  AUTODRIVE_SUBGROUP = "equipment"
end
AD.show("AUTODRIVE_SUBGROUP", AUTODRIVE_SUBGROUP)


AUTODRIVE_TECHS = AUTODRIVE_TECHS or {}               




  
  



require('prototypes.1-gui-stuff')
require('prototypes.1-dummy-character')
require('prototypes.1-remote-control')
require('prototypes.1-custom-inputs')
require('prototypes.1-custom-events')


local categories_to_create = {"autodrive", "autodrive-sensors", "vehicle"}
for _, cat_name in ipairs(categories_to_create) do
  if not (data.raw["equipment-category"] and data.raw["equipment-category"][cat_name]) then
    data:extend({
      {
        type = "equipment-category",
        name = cat_name,
      }
    })
  end
end


AD.entered_file("leave")
