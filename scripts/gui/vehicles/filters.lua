AD.entered_file()

return function(M)
  local player_vehicles, gui_names = M.player_vehicles, M.gui_names

  local function get_entity(obj)
    return (obj and obj.object_name ~= "LuaEntity" and obj.entity) or obj
  end

  player_vehicles.is_vehicle_matching_filters = function(vehicle_or_state, p_data)
    local v = get_entity(vehicle_or_state)
    if not (v and v.valid) then return false end
    local mode, val = p_data and p_data.fleet_filter_mode or "all", p_data and p_data.fleet_filter_value or "all"
    if mode == "all" or val == "all" then return true end
    if mode == "type" then return (AD_vehicle.master_get_vehicle_movement_type(v) or "ground") == val end
    return v.name == val
  end

  player_vehicles.update_fleet_filters = function(player, gui, vehicles)
    if not (player and player.valid) then return end
    local frame = (gui or player.gui.screen[gui_names.frames.main])
    frame = frame and frame.valid and frame["inner-frame"] and frame["inner-frame"]["AD_vehicles_tabbed_pane"]
    frame = frame and frame["AD_tab_pane_vehicles"] and frame["AD_tab_pane_vehicles"]["AD_fleet_filters_frame"]
    if not (frame and frame.valid) then return end

    local p_data = mod.player_data and mod.player_data[player.index]
    local mode = p_data and p_data.fleet_filter_mode or "all"
    local val = p_data and p_data.fleet_filter_value or "all"

    if player_vehicles.render_vehicle_group_buttons then
      player_vehicles.render_vehicle_group_buttons(frame, {
        player = player,
        mode = mode,
        val = val,
        action = "switch_fleet_filter",
        is_global_tab = true,
        show_all_btn = true,
        always_show_group_buttons = true,
        vehicles = vehicles,
        on_reset_fallback = function(new_mode, new_val)
          if p_data then
            p_data.fleet_filter_mode = new_mode
            p_data.fleet_filter_value = new_val
          end
        end,
      })
    end
  end

  AD.entered_file("leave")
end
