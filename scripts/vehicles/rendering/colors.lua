return function(common_vehicle)
  
  
  
  local function is_recolor_enabled(player)
    if AD and AD.settings_data then
      return AD.settings_data.get_visual("vehicle_recolor", player, false) == true
    end
    if AD and AD.is_vehicle_recolor_enabled then
      return AD.is_vehicle_recolor_enabled(player)
    end
    return false
  end
  common_vehicle.is_recolor_enabled = is_recolor_enabled

  local function is_under_mod_control(state, v_id)
    v_id = v_id or (state and (state.unit_number or state.id))
    if mod.controlled_vehicles and v_id and mod.controlled_vehicles[v_id] then
      return true
    end
    if not state then return false end
    local is_ctrl = (state.selected ~= nil)
        or (state.follow_vehicle_id ~= nil)
        or (state.follow ~= nil)
        or (state.drive_mode ~= nil)
        or (state.goal ~= nil)
        or (state.path and #state.path > 0)
        or (state.is_driving == true)
        or (state.owner ~= nil)
    if is_ctrl and v_id and mod.controlled_vehicles then
      mod.controlled_vehicles[v_id] = true
    end
    return is_ctrl
  end
  common_vehicle.is_under_mod_control = is_under_mod_control

  
  
  
  common_vehicle.store_orig_color = function(vehicle, color, mod_name, flags)
    if not is_recolor_enabled() then return end
    AD.entered_function({vehicle, color, mod_name, flags})

    AD.assert(vehicle, "LuaEntity", "vehicle")
    AD.assert(color, {"table", "string", "nil"}, "table, string, or nil")
    AD.assert(mod_name, {"table", "string", "nil"}, "table, string, or nil")
    AD.assert(flags, {"table", "nil"}, "table or nil")

    local c = AD.ascertain_color(color)
    color, mod_name = AD.swap_args(color, mod_name, color and not c)
    mod_name, flags = AD.swap_args(mod_name, flags, mod_name and type(mod_name) ~= "string")

    if common_vehicle.is_autodrive_vehicle(vehicle) then
      local v_id = vehicle.unit_number
      local state = mod.vehicles and mod.vehicles[v_id]
      if is_under_mod_control(state, v_id) and not color then
        AD.entered_function("leave", "vehicle is under mod control, ignoring")
        return
      end
      if mod.vehicles_orig_color[v_id] and not color then
        AD.entered_function("leave", "already stored")
        return
      end
      AD.writeDebugNewBlock("Storing %s color as original!",
                            {color and "passed-on" or "current vehicle"})
      mod.vehicles_orig_color[vehicle.unit_number] = {
        entity = vehicle,
        color = color or vehicle.color,
      }
    else
      AD.writeDebug("%s is not an Autodrive vehicle!", {AD.argprint(vehicle)})
    end

    AD.entered_function("leave")
  end

  
  
  
  common_vehicle.mark_for_color_change = function(vehicle, new_color, mod_name)
    if not is_recolor_enabled() then return end
    AD.entered_function({vehicle, new_color, mod_name})

    AD.assert(vehicle, "LuaEntity", "vehicle")
    AD.assert(new_color, "table", "color")
    AD.assert(mod_name, {"string", "nil"}, "name of calling mod or nil")

    mod.expect_color_change = mod.expect_color_change or {}
    mod.expect_color_change[vehicle.unit_number] = new_color
    AD.writeDebug("Marked %s for color change!", {AD.argprint(vehicle)})

    AD.entered_function("leave")
  end

  common_vehicle.unmark_color_change = function(vehicle)
    AD.entered_function({vehicle})

    AD.assert(vehicle, "LuaEntity", "vehicle")

    if not mod.expect_color_change then
      AD.entered_function(AD.EMPTY_TAB, "leave", "not expecting color changes")
      return
    end

    if mod.expect_color_change[vehicle.unit_number] then
      mod.expect_color_change[vehicle.unit_number] = nil
      AD.writeDebug("Removed mark for color change of %s!", {AD.argprint(vehicle)})
    end
    if not next(mod.expect_color_change) then
      mod.expect_color_change = nil
      AD.writeDebug("Removed mod.expect_color_change!")
    end

    AD.entered_function("leave")
  end

  
  
  
  local function paint_vehicle(vehicle, state, occupants, color, color_msg)
    if not is_recolor_enabled() then return end
    if not color then return end
    if AD.compare_colors(color, vehicle.color) then
      AD.writeDebug("%s already has the correct color!", {AD.argprint(vehicle)})
      return
    end
    if color_msg then
      AD.writeDebug(color_msg)
    end
    common_vehicle.mark_for_color_change(vehicle, color)
    vehicle.color = color
    local dummy = (state and state.occupants and state.occupants.dummy) or (occupants and occupants.dummy)
    if dummy and dummy.valid then
      dummy.color = color
    end
  end

  common_vehicle.restore_all_orig_colors = function()
    if not (mod and mod.vehicles_orig_color) then return end
    for v_id, v_data in pairs(mod.vehicles_orig_color) do
      local vehicle = v_data.entity or (mod.vehicles and mod.vehicles[v_id] and mod.vehicles[v_id].entity)
      if vehicle and vehicle.valid and v_data.color then
        vehicle.color = v_data.color
      end
    end
    mod.vehicles_orig_color = {}
  end

  common_vehicle.reset_color = function(vehicle, occupants, flags)
    if not is_recolor_enabled() then return end
    AD.entered_function({vehicle, occupants, flags})

    if not (vehicle and vehicle.valid) then
      AD.arg_err(vehicle, "vehicle")
    end
    if common_vehicle.is_autodrive_vehicle and not common_vehicle.is_autodrive_vehicle(vehicle) then
      AD.entered_function({}, "leave", "not an autodrive vehicle")
      return
    end
    local v_id = vehicle.unit_number
    local state = mod.vehicles and mod.vehicles[v_id]

    
    if not is_under_mod_control(state, v_id) then
      AD.entered_function({}, "leave", "not under mod control, preserving default color")
      return
    end

    
    if occupants and not (occupants.driver or occupants.passenger or occupants.dummy) then
      occupants, flags = flags, occupants
    end

    
    occupants = occupants or (state and state.occupants) or (common_vehicle.get_occupants and common_vehicle.get_occupants(vehicle))
    local d = occupants and occupants.driver
    local p = occupants and occupants.passenger
    local is_real_driver = d and d.valid and not AD.is_dummy(d)
    local is_real_passenger = p and p.valid and not AD.is_dummy(p)
    if is_real_driver or is_real_passenger then
      AD.entered_function({}, "leave", "can't set vehicle color: occupied by player")
      return
    end

    local color_msg = "Vehicle color enforced: using black color!"
    paint_vehicle(vehicle, state, occupants, AD.colors.selected or {r = 0.05, g = 0.05, b = 0.05, a = 1.0}, color_msg)

    AD.entered_function("leave")
  end
end
