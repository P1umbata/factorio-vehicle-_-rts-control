return function(common_vehicle)
  
  require("scripts.vehicles.events.damage_handler")(common_vehicle)
  require("scripts.vehicles.events.creation_handler")(common_vehicle)
  require("scripts.vehicles.events.wagon_handler")(common_vehicle)
  require("scripts.vehicles.events.settings_transfer")(common_vehicle)
end
