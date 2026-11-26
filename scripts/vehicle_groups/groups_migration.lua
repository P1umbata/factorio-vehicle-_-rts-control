


return function(vgroups)

  local sorted_group_names = "__sorted_names"

  
  vgroups.migrate_groups = function(old_name, new_name, old_vehicle_groups)
    AD.entered_function({old_name, new_name, old_vehicle_groups})

    AD.assert(old_name, "string", "name for old force")
    AD.assert(new_name, "string", "name for new force")
    AD.assert(old_vehicle_groups, "table", "list of old vehicle groups")
    if not next(old_vehicle_groups) then
      AD.entered_function(AD.EMPTY_TAB, "leave", "got no vehicle groups for force "..AD.enquote(old_name))
      return
    end

    local groups = mod.vehicle_groups
    local new_id, state, s_groups, tmp_index, tmp_vehicle

    
    if old_vehicle_groups.manual and next(old_vehicle_groups.manual) then
      groups.manual = groups.manual or {}
      local mgroups = groups.manual
      local have_leader

      if mgroups[new_name] then
        for s_name, s_data in pairs(old_vehicle_groups.manual) do
          mgroups[new_name][s_name] = mgroups[new_name][s_name] or {}
          s_groups = mgroups[new_name][s_name]

          if next(s_groups) then
            for g_id, g_data in pairs(s_data) do
              if next(g_data) then
                if s_groups[g_id] then
                  tmp_index, tmp_vehicle = next(g_data)
                  new_id = vgroups.find_group_for_vehicle(tmp_vehicle)
                  s_groups[new_id] = {}
                  have_leader = nil

                  for _, vehicle in pairs(g_data) do
                    state = vehicle.valid and mod.vehicles[vehicle.unit_number]
                    if state then
                      table.insert(s_groups[new_id], vehicle)
                      state.group = new_id
                      if not have_leader then
                        have_leader = true
                        state.leader = true
                      else
                        state.leader = nil
                      end
                    end
                  end

                  if not next(s_groups[new_id]) then
                    s_groups[new_id] = nil
                  end
                else
                  s_groups[g_id] = table.deepcopy(g_data)
                end
              end
            end
          else
            mgroups[new_name][s_name] = table.deepcopy(s_data)
          end
        end
      else
        mgroups[new_name] = table.deepcopy(old_vehicle_groups.manual)
      end

      mgroups[old_name] = nil
      if not next(mgroups) then
        groups.manual = nil
      end
    end

    
    if old_vehicle_groups.radio and next(old_vehicle_groups.radio) then
      groups.radio = groups.radio or {}
      local rgroups = groups.radio

      if rgroups[new_name] then
        for s_name, s_data in pairs(old_vehicle_groups.radio) do
          rgroups[new_name][s_name] = rgroups[new_name][s_name] or {}
          s_groups = rgroups[new_name][s_name]

          if next(s_groups) then
            for g_id, g_data in pairs(s_data) do
              if g_id ~= sorted_group_names and next(g_data) then
                if s_groups[g_id] then
                  for _, vehicle in pairs(g_data) do
                    vgroups.add_to_group(vehicle, g_id)
                  end
                else
                  s_groups[g_id] = table.deepcopy(g_data)
                end
              end
            end
            if vgroups.sort_groupnames then
              vgroups.sort_groupnames(new_name, s_name)
            end
          else
            rgroups[new_name][s_name] = table.deepcopy(s_data)
          end
        end
      else
        rgroups[new_name] = table.deepcopy(old_vehicle_groups.radio)
      end

      rgroups[old_name] = nil
      if not next(rgroups) then
        groups.radio = nil
      end
    end

    AD.entered_function("leave")
  end

end
