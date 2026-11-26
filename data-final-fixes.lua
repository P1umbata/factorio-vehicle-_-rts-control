AD.entered_file()

stage = "data-final-fixes:"



AD.writeDebugNewBlock("%s Initializing list of AD vehicle prototypes", {stage})
AD.vehicle_prototypes_map = AD_prototypes.get_vehicle_prototypes_map()
AD.show("AD.vehicle_prototypes_map", AD.vehicle_prototypes_map)




AD.writeDebugNewBlock("%s Adding belt immunity to vehicles", {stage})
require('prototypes.3-belt-immunity')



AD.writeDebugNewBlock("%s Adding/adjusting vehicle grids", {stage})
require('prototypes.3-grid')






AD.writeDebugNewBlock("%s Recreate items for car prototypes?", {stage})
require("prototypes.3-recreate-car-items")


AD.writeDebugNewBlock("%s Make adjustments to vehicle prototypes", {stage})
require("prototypes.3-adjust-vehicles")



AD.writeDebugNewBlock("%s Adding filters to selection tool", {stage})
require("prototypes.3-add-filters-to-selection-tool")



AD.writeDebugNewBlock("%s Fixing technology costs", {stage})
require("prototypes.3-fix-tech-costs")


if data.raw["map-settings"] and data.raw["map-settings"]["map-settings"] and data.raw["map-settings"]["map-settings"].path_finder then
  data.raw["map-settings"]["map-settings"].path_finder.general_entity_subsequent_collision_penalty = 40
end












  
    
  




if data.raw["utility-constants"] then
  for _, uc in pairs(data.raw["utility-constants"]) do
    if type(uc) == "table" then
      for k, _ in pairs(uc) do
        if type(k) == "string" and string.find(k, "pathfinding") then
          if string.find(k, "gate") or string.find(k, "own") or string.find(k, "friendly") then
            uc[k] = 0
          end
        end
      end
    end
  end
end


AD.entered_file("leave")
