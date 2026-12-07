return function(common_player)
  local settings_data = require("scripts.gui.vehicles.settings_data")

  
  common_player.get_user_settings = function(player)

    player = AD.ascertain_player(player)

    local p = player.index
    local s = player.mod_settings

    mod.player_data[p] = mod.player_data[p] or {}
    local ps = mod.player_data[p]

    ps.follow_proximity   = AD.get_setting_value(s["autodrive-follow-proximity"])
    ps.render_color_AD    = AD.get_setting_value(s["autodrive-render-color"])
    ps.render_color       = ps.render_color_AD

  end

  
  common_player.player_control = function(player)

    player = AD.ascertain_player(player)
    if not (player and player.valid) or not player.cursor_stack then
      return
    end

    local ret
    local force = player.force
    local f_data = mod.force_data and mod.force_data[player.force.name]
    local is_unlocked = (f_data and f_data.enable_selectiontool)
    if not is_unlocked and AD_force and AD_force.is_remote_unlocked and AD_force.is_remote_unlocked(force, f_data) then
      if f_data then f_data.enable_selectiontool = true end
      is_unlocked = true
    end

    if is_unlocked then
      if not player.clear_cursor() then
        player.surface.spill_item_stack({
          position = player.position,
          stack = player.cursor_stack,
          enable_looted = true,
          force = force,
          allow_belts = false,
          max_radius = 3,
          use_start_position_on_failure = true,
          drop_full_stack = true
        })
      end

      ret = player.cursor_stack.set_stack({name = AD.remote_control_name, count = 1})
    else
      AD_force.set_shortcut_available(force)
    end

    return ret
  end

  
  common_player.init_player = function(player)

    player = AD.ascertain_player(player)

    local force = player.force
    if table_size(force.players) == 1 then
      AD_force.init_force_data(force)
    end
    AD_force.set_shortcut_available(player)
    if AD_custom_input and AD_custom_input.helper and AD_custom_input.helper.check_optional_events then
      AD_custom_input.helper.check_optional_events()
    end

    local f_data = mod.force_data and mod.force_data[force.name]

    common_player.get_user_settings(player)
    settings_data.migrate_player_settings(player)
    AD_gui.initialize_guis(player)

    local state
    local passon_flags = {ignore_player = player.index}
    for v_id, vehicle in pairs(f_data and f_data.vehicles or AD.EMPTY_TAB) do
      state = mod.vehicles[v_id]
      if state then
        AD_gui.gui_vehicle_publish(state, passon_flags)
      end
    end

  end

  
  common_player.remove_player = function(player)

    player = AD.ascertain_player(player)
    if not (player and player.valid) then
      return
    end

    local p = player.index
    local passon_flags = {ignore_player = player}
    local update

    for s, state in pairs(mod.vehicles) do
      if (state.owner == p) and state.selected then
        AD_vehicle.remove_vehicle_selected_rendering(state.entity)
      end

      update = false
      for k, key in pairs({ "follow", "owner" }) do
        if p == state[key] then
          state[key] = nil
          update = true
        end
      end

      if update then
        AD_gui.gui_vehicle_publish(state, passon_flags)
      end
    end

    if common_player.destroy_player_proxy then
      common_player.destroy_player_proxy(p)
    elseif common_player.clear_follow_highlight then
      common_player.clear_follow_highlight(p)
    end

    if mod.player_data and mod.player_data[p] then
      mod.player_data[p] = nil
    end

  end
end
