
return function(common_events)
  local function invalidate_vehicle_speed_cache(event)
    local grid = event and event.grid
    if not (grid and grid.valid) then return end

    local vehicle = grid.entity_owner
    if not (vehicle and vehicle.valid and vehicle.unit_number) then return end

    local state = mod.vehicles and mod.vehicles[vehicle.unit_number]
    if state then
      state.fixed_lookahead_dirty = true
      state.fuel_speed_dirty = true
    end
  end

  common_events.on_equipment_inserted = function(event)
    invalidate_vehicle_speed_cache(event)
  end

  common_events.on_equipment_removed = function(event)
    invalidate_vehicle_speed_cache(event)
  end
end
