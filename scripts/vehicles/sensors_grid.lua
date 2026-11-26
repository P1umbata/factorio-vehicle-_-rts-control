AD.entered_file()

return function(common_vehicle)
  
  require("scripts.vehicles.grid.cache")(common_vehicle)
  require("scripts.vehicles.grid.fuel")(common_vehicle)
  require("scripts.vehicles.grid.speed")(common_vehicle)

  AD.entered_file("leave")
end
