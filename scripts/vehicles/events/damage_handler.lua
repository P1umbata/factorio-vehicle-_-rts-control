local steamroll_types = {
  ["unit"]          = true,
  ["unit-spawner"]  = true,
  ["turret"]        = true,
}

return function(common_vehicle)
  
  
  
  common_vehicle.on_entity_damaged = function(event)

    local cause = event.cause
    local damaged = event.entity

    local state_c = cause and cause.valid and mod.vehicles[cause.unit_number]
    local state_d = damaged and damaged.valid and mod.vehicles[damaged.unit_number]
    if state_d and event.tick then
      state_d.last_damage_tick = event.tick
    end

    local cause_is_valid = cause and cause.valid

    local cause_is_vehicle, damaged_is_vehicle
    do
      local function is_v(state, entity)
        return (state or common_vehicle.is_autodrive_vehicle(entity)) and true or false
      end
      cause_is_vehicle = is_v(state_c, cause)
      damaged_is_vehicle = is_v(state_d, damaged)
    end

    
    
    
    if (not state_c and not state_d) and ((damaged_is_vehicle and not cause_is_valid) or (not cause_is_vehicle and not damaged_is_vehicle)) then
      return
    end

    
    
    
    do
      local leave
      local tick = event.tick

      local function check_last_crash(vehicle)

        local function check(tab)
          if tab then
            if (not tab.last_crash_on_tick) or tab.last_crash_on_tick < tick then
              tab.last_crash_on_tick = tick
            else
              leave = true
            end
          end
        end

        if mod.vehicles[vehicle.unit_number] then
          check(mod.vehicles[vehicle.unit_number])
        elseif mod.bouncing_other then
          check(mod.bouncing_other[vehicle.unit_number])
        end
      end

      local check_these = {
        cause = (state_c or cause_is_vehicle) and cause or nil,
        damaged = (state_d or damaged_is_vehicle) and (cause ~= damaged) and damaged or nil,
      }
      for v, vehicle in pairs(check_these) do
        check_last_crash(vehicle)
      end

      if leave then
        return
      end
    end

    local pass_on_flags
    local is_tree = (damaged.type == "tree")

    
    if is_tree then
      if state_c then
        if damaged.health == 0 then
          state_c.steamroll_until_tick = game.tick + TICKS.STEAMROLL
          state_c.steamroll_start = true
        end
      end

      return

    
    elseif state_c and damaged.force ~= cause.force and steamroll_types[damaged.type] then
      state_c.steamroll_until_tick = game.tick + TICKS.STEAMROLL
      state_c.steamroll_start = true
    end

  end
end
