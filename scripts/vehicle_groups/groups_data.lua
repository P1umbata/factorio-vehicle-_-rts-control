


return function(vgroups)

  local sorted_group_names = "__sorted_names"

  
  local function assert_force_groups(force, channel)
    AD.entered_function({force, channel})

    force = AD.ascertain_force(force)
    AD.assert(channel, {"string", "nil"}, "channel name or nil")

    if not (force and force.valid) then
      AD.arg_err(force, "force specification")
    end

    mod.vehicle_groups = mod.vehicle_groups or {}
    local groups = mod.vehicle_groups

    if channel then
      groups.radio = groups.radio or {}
      groups = groups.radio
    else
      groups.manual = groups.manual or {}
      groups = groups.manual
    end

    groups[force.name] = groups[force.name] or {}

    AD.entered_function("leave")
    return groups[force.name]
  end
  vgroups.assert_force_groups = assert_force_groups

  
  local function assert_surface_groups(force, surface, channel)
    AD.entered_function({force, surface, channel})

    force = AD.ascertain_force(force)
    surface = AD.ascertain_surface(surface)
    AD.assert(channel, {"string", "number", "nil"}, "channel name, a number, or nil")
    if type(channel) == "number" then
      channel = nil
    end

    if not (force and force.valid) then
      AD.arg_err(force, "force specification")
    elseif not (surface and surface.valid) then
      AD.arg_err(surface, "surface specification")
    end

    local f_data = assert_force_groups(force, channel)
    f_data[surface.name] = f_data[surface.name] or {}

    AD.entered_function("leave")
    return f_data[surface.name]
  end
  vgroups.assert_surface_groups = assert_surface_groups

  
  local function sort_groupnames(force, surface)
    AD.entered_function({force, surface})

    force = AD.ascertain_force(force)
    if not (force and force.valid) then
      AD.arg_err(force, "force specification")
    end

    surface = AD.ascertain_surface(surface)
    if not (surface and surface.valid) then
      AD.arg_err(surface, "surface specification")
    end

    local groups = mod.vehicle_groups.radio and
                    mod.vehicle_groups.radio[force.name] and
                    mod.vehicle_groups.radio[force.name][surface.name]

    if not groups then
      AD.entered_function("leave")
      return
    end

    local tmp = {}
    for group_name, group_data in pairs(groups or AD.EMPTY_TAB) do
      if group_name ~= sorted_group_names then
        table.insert(tmp, {name = group_name, upper = group_name:upper()})
      end
    end

    if #tmp > 1 then
      table.sort(tmp, function(a, b) return a.upper < b.upper end)
    end

    if next(tmp) then
      groups[sorted_group_names] = {}
      for _, g_data in pairs(tmp) do
        table.insert(groups[sorted_group_names], g_data.name)
      end
    end

    AD.entered_function("leave")
  end
  vgroups.sort_groupnames = sort_groupnames

  
  vgroups.is_leader = function(state_or_vehicle)
    AD.entered_function({state_or_vehicle})
    AD.assert(state_or_vehicle, {"LuaEntity", "table"}, "vehicle or vehicle state")

    local vehicle, state
    if state_or_vehicle.object_name then
      vehicle = state_or_vehicle
      state = vehicle and vehicle.valid and mod.vehicles[vehicle.unit_number]
    else
      state = state_or_vehicle
      vehicle = state.entity
    end
    if not (vehicle and vehicle.valid) then
      AD.arg_err(vehicle, "vehicle")
    elseif not state then
      AD.arg_err(state, "vehicle state")
    end

    local ret = false
    local force = vehicle.force.name
    local surface = vehicle.surface.name
    local g_id = state.group or (state.circuit and state.circuit.channel)
    local s_groups = assert_surface_groups(force, surface, g_id)
    local group = s_groups[g_id]

    if group and group[1] == vehicle then
      ret = true
    end

    AD.entered_function("leave")
    return ret
  end

  
  vgroups.have_group_on_surface = function(force, surface, channel_or_id)
    AD.entered_function({force, surface, channel_or_id})
    AD.assert(channel_or_id, {"string", "number"}, "channel name or group ID")

    local f_name = (type(force) == "string") and force
    if not f_name then
      force = AD.ascertain_force(force)
      if force and force.valid then
        f_name = force.name
      else
        AD.arg_err(force, "force name or a valid force")
      end
    end

    local s_name = (type(surface) == "string") and surface
    if not s_name then
      surface = AD.ascertain_surface(surface)
      if surface and surface.valid then
        s_name = surface.name
      else
        AD.arg_err(surface, "surface name or a valid surface")
      end
    end

    local is_channel = (type(channel_or_id) == "string")
    local root = mod.vehicle_groups and mod.vehicle_groups[is_channel and "radio" or "manual"]
    local ret = root and root[f_name] and root[f_name][s_name] and root[f_name][s_name][channel_or_id]

    AD.entered_function("leave")
    return ret
  end

  local function get_signal_type(name)
    AD.entered_function({name})
    AD.assert(name, "string", "name")

    local ret
    local p = prototypes
    local types = {
      "item", "item_group", "entity", "recipe", "fluid", "technology", "virtual_signal",
    }

    for _, t_name in pairs(types) do
      if p[t_name][name] then
        ret = t_name:gsub("_", "-")
        break
      end
    end

    AD.entered_function("leave")
    return ret
  end

  
  vgroups.groupname_to_richtext = function(group_name)
    AD.entered_function({group_name})
    AD.assert(group_name, "string", "group name")

    local simple_name = group_name:match("^group%.(.+)")
    if simple_name then
      AD.entered_function(AD.EMPTY_TAB, "leave", "group name is derived from logistic section")
      return simple_name
    end

    local ret = ""
    group_name = group_name:gsub(",+", ",")

    local signals = {}
    local name, quality, count, add
    for signal in group_name:gmatch("([^,]+),*") do
      name, quality, count = signal:match("([^.]+).([^.]+).(.+)")
      if name and quality and count then
        add = string.format("[img=%s.%s][img=quality.%s]%s", get_signal_type(name), name, quality, count)
        table.insert(signals, add)
      end
    end

    local prefix = ", "
    for s, s_string in pairs(signals) do
      if s > 1 then
        ret = ret..prefix
      end
      ret = ret..s_string
    end

    AD.entered_function("leave")
    return ret
  end

  
  vgroups.find_group_for_vehicle = function(vehicle_or_state)
    AD.entered_function({vehicle_or_state})
    AD.assert(vehicle_or_state, {"LuaEntity", "table"}, "vehicle or vehicle state")

    local state, vehicle
    if vehicle_or_state.object_name == "LuaEntity" then
      vehicle = vehicle_or_state
      state = mod.vehicles[vehicle.unit_number]
    else
      state = vehicle_or_state
      vehicle = state.entity
    end

    if not (vehicle and vehicle.valid) then
      AD.arg_err(vehicle_or_state, "vehicle")
    elseif not state then
      AD.arg_err(vehicle_or_state, "vehicle state")
    end

    local ret
    local force = vehicle.force
    local channel = state and state.circuit and state.circuit.channel
    local groups = assert_surface_groups(force, vehicle.surface, channel)

    if channel then
      ret = channel
    else
      local i = 1
      while groups[i] and next(groups[i]) do
        if #groups[i] == 1 and groups[i][1] == vehicle then
          ret = i
          break
        end
        i = i + 1
      end
      ret = ret or i
    end

    AD.entered_function("leave")
    return ret
  end

  
  vgroups.add_to_group = function(vehicle_or_state, group_id)
    AD.entered_function({vehicle_or_state, group_id})
    AD.assert(vehicle_or_state, {"LuaEntity", "table"}, "vehicle or vehicle state")
    AD.assert(group_id, {"string", "number"}, "channel name or numeric group ID")

    local state, vehicle
    if vehicle_or_state.object_name == "LuaEntity" then
      vehicle = vehicle_or_state
      state = mod.vehicles[vehicle.unit_number]
    else
      state = vehicle_or_state
      vehicle = state.entity
    end

    if not (vehicle and vehicle.valid) then
      AD.arg_err(vehicle_or_state, "vehicle")
    elseif not state then
      AD.arg_err(vehicle_or_state, "vehicle state")
    end

    local force = vehicle.force
    local surface = vehicle.surface
    local is_channel = (type(group_id) == "string")
    local groups = assert_surface_groups(force, surface, is_channel and group_id or nil)

    groups[group_id] = groups[group_id] or {}
    local group = groups[group_id]

    local in_group = AD.table_contains(group, vehicle)
    if not in_group then
      table.insert(group, vehicle)
      if #group == 1 then
        state.leader = true
      end
      if is_channel then
        state.circuit = state.circuit or {}
        state.circuit.channel = group_id
        state.circuit.surface = surface.name
        sort_groupnames(force, surface)
      else
        state.group = group_id
        state.group_surface = surface.name
      end
    end

    AD.entered_function("leave")
  end

  
  vgroups.remove_group = function(force, surface, group_id)
    AD.entered_function({force, surface, group_id})
    force = AD.ascertain_force(force)
    surface = AD.ascertain_surface(surface)

    if not (force and force.valid and surface and surface.valid) then return end
    local is_channel = (type(group_id) == "string")
    local groups = assert_surface_groups(force, surface, is_channel and group_id or nil)
    groups[group_id] = nil

    if is_channel then
      sort_groupnames(force, surface)
    end
    AD.entered_function("leave")
  end

  
  vgroups.remove_from_group = function(vehicle_or_state, group_id)
    AD.entered_function({vehicle_or_state, group_id})
    local state, vehicle
    if vehicle_or_state.object_name == "LuaEntity" then
      vehicle = vehicle_or_state
      state = mod.vehicles[vehicle.unit_number]
    else
      state = vehicle_or_state
      vehicle = state.entity
    end

    if not (vehicle and vehicle.valid and state) then return end

    group_id = group_id or state.group or (state.circuit and state.circuit.channel)
    if not group_id then return end

    local force = vehicle.force
    local surface = vehicle.surface
    local is_channel = (type(group_id) == "string")
    local groups = assert_surface_groups(force, surface, is_channel and group_id or nil)
    local group = groups[group_id]

    if group then
      local in_group = AD.table_contains(group, vehicle)
      if in_group then
        table.remove(group, in_group)
        if not next(group) then
          vgroups.remove_group(force, surface, group_id)
        end
      end
    end

    if is_channel then
      if state.circuit then
        state.circuit.channel = nil
        state.circuit.surface = nil
      end
    else
      state.group = nil
      state.group_surface = nil
    end
    state.leader = nil

    AD.entered_function("leave")
  end

end
