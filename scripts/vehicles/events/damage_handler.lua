local steamroll_types = {
  ["unit"]          = true,
  ["unit-spawner"]  = true,
  ["turret"]        = true,
}

return function(common_vehicle)
  
  
  
  common_vehicle.on_entity_damaged = function(event)
    AD.entered_function({event})

    local cause = event.cause
    local damaged = event.entity
    AD.writeDebug("Crash cause:\t%s\tSpeed: %s",
      {AD.argprint(cause), cause and cause.speed and cause.speed * 216 or "nil"})
    AD.writeDebug("Damaged:\t%s\tSpeed: %s",
      {AD.argprint(damaged), damaged and damaged.speed and damaged.speed * 216 or "nil"})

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

    
    
    
    do
      local msg
      if (state_c and state_d and state_c ~= state_d) then
        AD.writeDebug("Controlling %s and %s", {AD.argprint(cause), AD.argprint(damaged)})
      elseif (state_c or state_d) then
        AD.writeDebug("Controlling %s: %s", {
          state_c and "cause" or "damaged",
          state_c and AD.argprint(cause) or AD.argprint(damaged)
        })
      elseif (cause_is_vehicle and damaged_is_vehicle) then
        AD.writeDebug("No, but %s and %s are based on one of our prototypes!", {AD.argprint(cause), AD.argprint(damaged)})
      elseif cause_is_vehicle then
        AD.writeDebug("No, but %s (cause) is based on one of our prototypes!", {AD.argprint(cause)})
      elseif damaged_is_vehicle then
        if not cause_is_valid then
          msg = string.format("%s cause!", {cause and "Invalid" or "No"})
        end
      else
        msg = string.format("Don't care about %s and %s!", AD.argprint(cause), AD.argprint(damaged))
      end
      if msg then
        AD.entered_function({event}, "leave", msg)
        return
      end
    end

    
    
    
    do
      local leave
      local tick = event.tick

      local function check_last_crash(vehicle)
        if not (vehicle and vehicle.valid) then
          AD.arg_err(vehicle, "valid vehicle")
        end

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
        AD.entered_function(AD.EMPTY_TAB, "leave", "already checked entities")
        return
      end
    end

    local pass_on_flags
    local will_die
    local is_tree = (damaged.type == "tree")

    if TANK_WOODCUTTING then
      will_die = mod.settings.Schall_TW_woodcutting_enable
      if is_tree then
        
      elseif mod.settings.Schall_TW_rockcrushing_enable then
        
      end
    end

    
    if is_tree then
      if state_c then
        if damaged.health == 0 or will_die then
          state_c.steamroll_until_tick = game.tick + TICKS.STEAMROLL
          state_c.steamroll_start = true
        end
      end

      AD.entered_function(AD.EMPTY_TAB, "leave", "damaged entity was a tree")
      return

    
    elseif state_c and damaged.force ~= cause.force and steamroll_types[damaged.type] then
      state_c.steamroll_until_tick = game.tick + TICKS.STEAMROLL
      state_c.steamroll_start = true
    end

    AD.entered_function("leave")
  end
end
