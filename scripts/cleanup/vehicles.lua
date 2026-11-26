return function(cleanup)
  
  
  
  cleanup.AD_vehicles = function(flags)
    AD.entered_function({flags})

    AD.assert(flags, {"table", "nil"}, "table of flags or nil")

    local ignore_GCKI = flags and flags.ignore_GCKI
    local keep_gui = flags and flags.keep_gui

    local cnt = 0
    local affected_forces = {}
    local keep = {}
    local vehicle

    for v_id, state in pairs(mod.vehicles or AD.EMPTY_TAB) do
      vehicle = state.entity

      if AD_vehicle.is_autodrive_vehicle(vehicle) then
        if SHORTWAVE then
          
        elseif not state.circuit then
          
        else
          AD_vehicle.reset_vehicle(state, {keep_gui = true})
          local f_name = (state.force and state.force.valid and state.force.name) or (state.entity and state.entity.valid and state.entity.force and state.entity.force.name)
          if f_name then affected_forces[f_name] = true end
        end
        keep[v_id] = util.table.deepcopy(state)
      else
        local f_name = (state.force and state.force.valid and state.force.name) or (state.entity and state.entity.valid and state.entity.force and state.entity.force.name)
        if f_name then affected_forces[f_name] = true end

        AD_vehicle.remove_vehicle(state, {
          keep_color = true,
          keep_gui = true,
          removed_prototype = true,
          ignore_GCKI = ignore_GCKI,
        })
        cnt = cnt + 1
      end
    end
    mod.vehicles = util.table.deepcopy(keep)

    if not keep_gui and cnt > 0 then
      AD_gui.initialize_guis()
    end

    AD.entered_function("leave")
    return cnt, affected_forces
  end

  
  
  
  cleanup.vehicle_groups = function(flags)
    AD.entered_function({flags})

    AD.assert(flags, {"table", "nil"}, "table of flags or nil")

    local cnt = 0
    local state, v, vehicle, target
    local render_objects = rendering.get_all_objects(script.mod_name)

    for mode, m_data in pairs(mod.vehicle_groups or AD.EMPTY_TAB) do
      for f_id, f_data in pairs(m_data) do
        for s_id, s_data in pairs(f_data) do
          for g_id, g_data in pairs(s_data) do
            v = 0
            while next(g_data, (v > 0) and v or nil) do
              v = v + 1
              vehicle = g_data[v]

              if AD_vehicle.is_autodrive_vehicle(vehicle) then
                state = mod.vehicles[vehicle.unit_number]
                if state then
                  state.group = (mode == "manual") and g_id or nil
                  if state.circuit then
                    state.circuit.channel = (mode == "radio") and g_id or nil
                  end
                  state.leader = (v == 1) and g_id or nil
                end
              else
                table.remove(g_data, v)
                v = v - 1
                cnt = cnt + 1

                if vehicle.valid then
                  for r, render_object in pairs(render_objects) do
                    target = render_object.valid and render_object.type == "text" and render_object.target
                    if target.entity == vehicle and
                        (not target.offset or util.table.compare(target.offset, AD.selected_offset)) then
                      render_object.destroy()
                    end
                  end
                end
              end
            end
          end
        end
      end
    end

    AD.entered_function("leave")
    return cnt
  end

  
  
  
  cleanup.grid_list = function(flags)
    return 0
  end

  
  
  
  cleanup.vehicle_inventories_map = function(flags)
    return 0
  end

  
  
  
  cleanup.named_vehicles = function(flags)
    AD.entered_function({flags})

    AD.assert(flags, {"table", "nil"}, "table of flags or nil")
    local keep_gui = flags and flags.keep_gui

    local cnt = 0
    local affected_forces = {}
    local keep, vehicle
    local named = mod.named_vehicles and mod.named_vehicles.by_id
    local passon_flags = {keep_gui = true}

    for v_id, v_data in pairs(named or AD.EMPTY_TAB) do
      keep = nil
      vehicle = v_data.entity

      if vehicle and vehicle.valid then
        if AD_vehicle.is_autodrive_vehicle(vehicle) then
          keep = true
        elseif GCKI and mod.GCKI_prototypes and mod.GCKI_prototypes[vehicle.name] then
          keep = AD.remote_call(GCKI_NAME, "get_custom_name", vehicle, script.mod_name)
        end
      elseif v_data.not_available then
        keep = true
      end

      if keep then
        cleanup.customname_renderings(v_id)
      else
        AD_vehicle.remove_vehicle_name(v_id, passon_flags, script.mod_name)
        cnt = cnt + 1
        if vehicle and vehicle.valid and vehicle.force then
          affected_forces[vehicle.force.name] = true
        end
      end
    end

    if not keep_gui and cnt > 0 then
      AD_gui.initialize_guis()
    end

    AD.entered_function("leave")
    return cnt, affected_forces
  end

  
  
  
  cleanup.vehicles_orig_color = function()
    AD.entered_function({})

    local cnt = 0
    local vehicle

    for v_id, v_data in pairs(mod.vehicles_orig_color or AD.EMPTY_TAB) do
      vehicle = v_data.entity

      if not AD_vehicle.is_autodrive_vehicle(vehicle) then
        cnt = cnt + 1
        if vehicle and vehicle.valid then
          AD_vehicle.reset_color(vehicle)
        end
        mod.vehicles_orig_color[v_id] = nil
      end
    end

    AD.entered_function("leave")
    return cnt
  end

  
  
  
  cleanup.GCKI_data = function()
    AD.entered_function()

    local proto_list = mod.GCKI_prototypes
    local cnt = 0
    local affected_forces = {}
    local removed

    if GCKI then
      if proto_list then
        local vehicle
        for s, state in pairs(mod.vehicles) do
          vehicle = state.entity
          removed = false

          if vehicle and vehicle.valid and not proto_list[vehicle.name] then
            if state.GCKI_owned_by then
              state.GCKI_owned_by = nil
              removed = true
            end
            if state.GCKI_locked_by then
              state.GCKI_locked_by = nil
              removed = true
            end
            if removed then
              cnt = cnt + 1
              local f_name = (state.force and state.force.valid and state.force.name) or (state.entity and state.entity.valid and state.entity.force and state.entity.force.name)
              if f_name then affected_forces[f_name] = true end
            end
          end
        end
      end
    else
      for s, state in pairs(mod.vehicles) do
        removed = false
        if state.GCKI_owned_by then
          state.GCKI_owned_by = nil
          removed = true
        end
        if state.GCKI_locked_by then
          state.GCKI_locked_by = nil
          removed = true
        end
        if removed then
          cnt = cnt + 1
          local f_name = (state.force and state.force.valid and state.force.name) or (state.entity and state.entity.valid and state.entity.force and state.entity.force.name)
          if f_name then affected_forces[f_name] = true end
        end
      end
      if proto_list then
        mod.GCKI_prototypes = nil
      end
    end

    AD.entered_function("leave")
    return cnt, affected_forces
  end
end
