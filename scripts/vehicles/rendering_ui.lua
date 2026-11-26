return function(common_vehicle)
  
  require("scripts.vehicles.rendering.colors")(common_vehicle)
  require("scripts.vehicles.rendering.overlays")(common_vehicle)
  require("scripts.vehicles.rendering.names")(common_vehicle)
  require("scripts.vehicles.rendering.escort_lines")(common_vehicle)
end
