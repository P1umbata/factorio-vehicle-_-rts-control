return function(cleanup)
  
  
  
  cleanup.show_on_camera = function(player, flags)
    AD.entered_function({player, flags})

    AD.assert(player, {"LuaPlayer", "number", "table", "nil"}, "player specification or nil")
    AD.assert(flags, {"table", "nil"}, "nil or table of flags")

    local p_index = (type(player) == "number" and player) or
                    (player and player.object_name == "LuaPlayer" and
                      player.valid and player.index)

    player, flags = AD.swap_args(player, flags, player and not p_index)

    local keep_gui = flags and flags.keep_gui
    local skip_event_check = flags and flags.skip_event_check

    local cnt, affected_forces = 0, {}
    local on_cam, related_rendering

    local data = p_index and {[p_index] = mod.player_data[p_index]} or mod.player_data
    local p_force

    for p, p_data in pairs(data or AD.EMPTY_TAB) do
      on_cam = p_data.show_on_camera
      if on_cam then
        related_rendering = on_cam.related_rendering
        if on_cam.entity and AD_vehicle.is_autodrive_vehicle(on_cam.entity) then
          
        elseif related_rendering and related_rendering.valid then
          
        else
          AD_gui_vehicles_camera.close_gui(p, {
            keep_gui = keep_gui,
            skip_event_check = skip_event_check,
          })
          cnt = cnt + 1
          player = AD.ascertain_player(p)
          p_force = player and player.valid and player.force.name
          affected_forces[p_force] = true
        end
      end
    end

    AD.entered_function("leave")
    return cnt, affected_forces
  end

  
  
  
  cleanup.show_on_map = function(flags)
    AD.entered_function({flags})

    AD.assert(flags, {"table", "nil"}, "nil or table of flags")
    local keep_gui = flags and flags.keep_gui
    local skip_event_check = flags and flags.skip_event_check

    local cnt, affected_forces = 0, {}
    local on_map, player, p_force

    for p, p_data in pairs(mod.player_data or AD.EMPTY_TAB) do
      on_map = p_data.show_on_map
      if on_map then
        if AD_vehicle.is_autodrive_vehicle(on_map.entity) then
          
        else
          AD_gui_vehicles_map.close_gui(p, {
            keep_gui = keep_gui,
            skip_event_check = skip_event_check,
          })
          player = game.get_player(p)
          p_force = player and player.valid and player.force.name
          cnt = cnt + 1
          affected_forces[p_force] = true
        end
      end
    end

    AD.entered_function("leave")
    return cnt, affected_forces
  end

  
  
  
  cleanup.customname_renderings = function(vehicle_id)
    AD.entered_function({vehicle_id})

    AD.assert(vehicle_id, {"number", "nil"}, "vehicle unit_number or nil")

    local named = mod.named_vehicles
    if not named then
      AD.entered_function(AD.EMPTY_TAB, "leave", "no named vehicles")
      return
    end

    local check_names = (vehicle_id and named.by_id) and
                          { [vehicle_id] = named.by_id[vehicle_id] } or
                          named.by_id

    local vehicle, r_object, args
    local passon_flags = {keep_gui = true}

    for v, v_data in pairs(check_names or AD.EMPTY_TAB) do
      vehicle = v_data.entity

      if vehicle and vehicle.valid then
        r_object = AD.ascertain_rendering(v_data.render_text_id)

        if not (r_object and r_object.valid) then
          args = {
            player = v_data.named_by,
            vehicle = vehicle,
            new_name = v_data.name,
          }
          AD_vehicle.edit_vehicle_name(args, passon_flags, script.mod_name)
        end
      elseif v_data.not_available then
        
      else
        AD_vehicle.remove_vehicle_name(v, passon_flags, script.mod_name)
      end
    end

    AD.entered_function("leave")
  end
end
