




return function(common_path)

  common_path.master_get_pathfind_flags = function(vehicle_or_mode, options)
    local is_spider = false
    if type(vehicle_or_mode) == "boolean" then
      is_spider = vehicle_or_mode
    elseif type(vehicle_or_mode) == "string" then
      is_spider = (vehicle_or_mode == "spider")
    elseif type(vehicle_or_mode) == "table" and vehicle_or_mode.valid then
      is_spider = (vehicle_or_mode.type == "spider-vehicle")
    end

    local allow_own = is_spider or (options and options.ignore_vehicles == true)

    return {
      allow_destroy_friendly_entities  = false,
      allow_paths_through_own_entities = allow_own,
      prefer_straight_paths            = false,
      cache                            = false,
      low_priority                     = false,
    }
  end

end
