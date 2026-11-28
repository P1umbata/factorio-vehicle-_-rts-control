return function(common_vehicle)
  
  
  
  common_vehicle.add_vehicle_name_rendering = function(player, vehicle, custom_name)

    local named_by = AD.ascertain_player(player)

    local v_id = vehicle.unit_number
    local p_data = mod.player_data[named_by.index]
    local ret

    if v_id then
      local show_names = (named_by.mod_settings and named_by.mod_settings["autodrive-render-names"] and named_by.mod_settings["autodrive-render-names"].value == true)
      if show_names then
        ret = rendering.draw_text({
          text = custom_name,
          surface = vehicle.surface,
          target = {
            entity = vehicle,
            offset = {x = 0, y = .5},
          },
          color = p_data.render_color,
          alignment = "center",
          scale_with_zoom = false,
        })
      end
    end

    return ret
  end

  
  
  
  common_vehicle.can_rename_vehicle = function(args, mod_name)

    local vehicle, player, new_name = args.vehicle, args.player, args.new_name

    player = AD.ascertain_player(player)
    local p = player.index

    local ret
    local id = (type(vehicle) == "number" and vehicle) or
               (common_vehicle.is_autodrive_vehicle(vehicle) and vehicle.unit_number)

    local by_id = mod.named_vehicles.by_id
    local by_name = mod.named_vehicles.by_name
    local state = mod.vehicles[id]

    local locked_or_owned = state and (state.GCKI_locked_by or state.GCKI_owned_by) and true or false
    local player_is_owner = (locked_or_owned and state.GCKI_owned_by == p) or (state and state.owner == p)
    local player_is_locker = (locked_or_owned and state.GCKI_locked_by == p)
    local named_by = (by_id[id] and by_id[id].named_by) or
                      (new_name and by_name[new_name] and
                                    by_id[by_name[new_name]] and
                                    by_id[by_name[new_name]].named_by)
    local named_by_player = (named_by == p)
    local same_vehicle = (by_name[new_name] == id)

    if new_name and by_name[new_name] then
      ret = (same_vehicle and (player_is_owner or player_is_locker or named_by_player))
    elseif id and by_id[id] then
      ret = named_by_player
    elseif state then
      ret = not (locked_or_owned or state.owner) or player_is_owner or player_is_locker or named_by_player
    else
      ret = true
    end

    return ret
  end

  
  
  
  common_vehicle.edit_vehicle_name = function(args, flags, mod_name)

    flags, mod_name = AD.swap_args(flags, mod_name, type(flags) == "string")

    local player, vehicle = args.player, args.vehicle
    local new_name, render_text_id = args.new_name, args.render_text_id

    local restore = flags and flags.restore
    local keep_gui = flags and flags.keep_gui

    player = AD.ascertain_player(player)

    local new_text_rendering = AD.ascertain_rendering(render_text_id)
    local by_id, by_name = mod.named_vehicles.by_id, mod.named_vehicles.by_name

    if not (player and player.valid) or not (vehicle and vehicle.valid) then
      return
    end

    local p_data = mod.player_data[player.index]
    local v_id = vehicle.unit_number
    local state = mod.vehicles[v_id]
    local old_id = by_name[new_name]

    local changed_name, changed_rendering

    if by_id[v_id] then
      local old_name = by_id[v_id].name
      if old_name ~= new_name then
        by_id[v_id].name = new_name
        changed_name = true
        by_name[old_name] = nil
        by_name[new_name] = v_id
      end
    else
      local named_by = old_id and by_id[old_id] and by_id[old_id].named_by or player.index
      by_id[v_id] = {
        entity = vehicle,
        name = new_name,
        named_by = named_by,
        render_text_id = new_text_rendering
      }
      changed_name = true

      if old_id and old_id ~= v_id then
        by_id[old_id] = nil
      end
      by_name[new_name] = v_id
    end

    do
      local render_object = AD.ascertain_rendering(by_id[v_id].render_text_id)
      if render_object and render_object.valid then
        render_object.color = p_data.render_color
        if render_object.text ~= new_name then
          render_object.text = new_name
          changed_rendering = true
        end
      else
        local r = common_vehicle.add_vehicle_name_rendering(player, vehicle, new_name)
        by_id[v_id].render_text_id = r
        changed_rendering = true
      end
    end

    if state then
      state.custom_name = new_name
    end

    if (changed_name or changed_rendering) and GCKI and mod_name ~= GCKI_NAME then
      local pass_on = {
        vehicle = vehicle,
        player = player,
        new_name = new_name,
        render_text_id = by_id[v_id].render_text_id,
      }
      AD.remote_call(GCKI_NAME, "renamed_vehicle", pass_on, script.mod_name)
    end

    if vehicle.type == "spider-vehicle" then
      if vehicle.entity_label ~= new_name then
        new_name = (new_name ~= "") and new_name or nil
        vehicle.entity_label = new_name
      end
    end

    if not keep_gui and state then
      AD_gui.update_guis(state)
    end

  end

  
  
  
  common_vehicle.remove_vehicle_name = function(id, flags, mod_name)

    flags, mod_name = AD.swap_args(flags, mod_name, type(flags) == "string")

    local keep_gui = flags and flags.keep_gui
    local ignore_GCKI = flags and flags.ignore_GCKI
    local dying = flags and flags.dying

    local name, vehicle
    local by_id, by_name  = mod.named_vehicles.by_id, mod.named_vehicles.by_name

    if type(id) == "number" then
      name = by_id[id] and by_id[id].name
    else
      name = id
      id = by_name[name]
    end

    local state = mod.vehicles[id]
    local is_spider_vehicle

    if id and by_id[id] then
      vehicle = by_id[id].entity
      is_spider_vehicle = vehicle and vehicle.valid and (vehicle.type == "spider-vehicle")

      if GCKI and mod_name ~= GCKI_NAME and not ignore_GCKI then
        AD.remote_call(GCKI_NAME, "remove_custom_name", id, script.mod_name)
      end

      local render_text = AD.ascertain_rendering(by_id[id].render_text_id)
      if render_text and render_text.valid then
        render_text.destroy()
      end

      by_id[id] = nil
    end

    if name and by_name[name] then
      by_name[name] = nil
    end

    if state then
      state.custom_name = nil
    end

    if state and not keep_gui then
      AD_gui.update_guis(state)
    end

    if is_spider_vehicle and not dying and vehicle and vehicle.valid and vehicle.entity_label then
      vehicle.entity_label = nil
    end

  end

  
  
  
  common_vehicle.set_render_text_color = function(player_index)

    local player = AD.ascertain_player(player_index)
    local p_data = player and player.valid and mod.player_data[player_index]

    local new_color = p_data and p_data.render_color
    local old_color

    local named = mod.named_vehicles.by_id
    local r_id, r_data, state

    if not (player and player.valid and mod.force_data and mod.force_data[player.force.name]) then
      return
    end

    for v_id, vehicle in pairs(mod.force_data[player.force.name]) do
      state = mod.vehicles[v_id]
      r_data = named[v_id]
      r_id = r_data and r_data.render_text_id

      if r_data and state and state.owner == player_index then
        if not r_data.name then
          common_vehicle.remove_vehicle_name(v_id)
        else
          r_id = r_data and r_data.render_text_id
          local render_object = AD.ascertain_rendering(r_id)
          old_color = render_object and render_object.valid and render_object.color

          if old_color and not AD.compare_colors(old_color, new_color) then
            render_object.color = new_color
          elseif not old_color then
            common_vehicle.add_vehicle_name_rendering(player, vehicle, r_data.name)
          end
        end
      end
    end

  end
end
