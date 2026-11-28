
stage = "data-final-fixes:"


AD.vehicle_prototypes_map = AD_prototypes.get_vehicle_prototypes_map()




require('prototypes.3-belt-immunity')


require('prototypes.3-grid')






require("prototypes.3-recreate-car-items")

require("prototypes.3-adjust-vehicles")


require("prototypes.3-add-filters-to-selection-tool")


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


