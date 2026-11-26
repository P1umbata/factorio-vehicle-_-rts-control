


return function(common_vehicle)
  
  require("scripts.vehicles.classification")(common_vehicle)
  require("scripts.vehicles.dimensions")(common_vehicle)
  require("scripts.vehicles.helicopter")(common_vehicle)
  require("scripts.vehicles.registration")(common_vehicle)
  require("scripts.vehicles.lifecycle")(common_vehicle)
end
