return function(common_player)
  local settings_data = require("scripts.gui.vehicles.settings_data")

  
  common_player.nag = function(player)
    AD.entered_function({player})

    player = AD.ascertain_player(player)
    if not (player and player.valid) then
      AD.arg_err(player, "player_specification")
    end

    if GCKI then
      AD.entered_function(AD.EMPTY_TAB, "leave", "GCKI is active")
      return
    end

    if not player.connected then
      AD.entered_function(AD.EMPTY_TAB, "leave", "player is not connected")
      return
    end

    local p = player.index
    local p_data = mod.player_data[p]

    p_data.nag_count = p_data.nag_count or 0

    AD.writeDebug("Nagged %g times.", {p_data.nag_count})
    if p_data.nag_count < 3 then
      AD.writeDebug("Nagging player: %s", { {"", {"AUTODRIVE-misc.no_GCKI"}} })
      player.print({"AUTODRIVE-misc.no_GCKI"}, {r = 1, a=.1})
      p_data.nag_count = p_data.nag_count + 1
    else
      AD.writeDebug("Already nagged player %g times -- not printing message!",
                    {p_data.nag_count})
    end

    AD.entered_function("leave")
  end

  
  common_player.get_user_settings = function(player)
    AD.entered_function({player})

    player = AD.ascertain_player(player)
    if not (player and player.valid) then
      AD.arg_err(player, player and " valid player" or "player specification")
    end

    local p = player.index
    local s = player.mod_settings

    mod.player_data[p] = mod.player_data[p] or {}
    local ps = mod.player_data[p]

    ps.follow_proximity   = AD.get_setting_value(s["autodrive-follow-proximity"])
    ps.render_color_AD    = AD.get_setting_value(s["autodrive-render-color"])
    ps.render_color_GCKI  = GCKI and AD.get_setting_value(s["GCKI-render_color"]) or nil

    local color           = ps.render_color_GCKI or ps.render_color_AD
    ps.render_color       = color or AD.arg_err(color, "color")

    if GCKI and not AD.compare_colors(ps.render_color_AD, ps.render_color_GCKI) then
      player.mod_settings["autodrive-render-color"].value = ps.render_color_GCKI
    end

    AD.entered_function("leave")
  end

  
  common_player.player_control = function(player)
    AD.entered_function({player})

    player = AD.ascertain_player(player)
    do
      local reason
      if not (player and player.valid) then
        reason = string.format("%s player!", {player and "not a valid" or "no"})
      elseif not player.cursor_stack then
        reason = AD.argprint(player).." has no cursor_stack!"
      end
      if reason then
        AD.entered_function(AD.EMPTY_TAB, "leave", reason)
        return
      end
    end

    local ret
    local force = player.force
    local f_data = mod.force_data and mod.force_data[player.force.name]
    local is_unlocked = (f_data and f_data.enable_selectiontool)
    if not is_unlocked then
      local tech = force.technologies["autodriving"] or force.technologies["nullius-autodriving"]
      if tech and tech.researched then
        if f_data then f_data.enable_selectiontool = true end
        is_unlocked = true
      end
    end

    if is_unlocked then
      if player.clear_cursor() then
        
      else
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

    AD.entered_function("leave")
    return ret
  end

  
  common_player.init_player = function(player)
    AD.entered_function({player})

    player = AD.ascertain_player(player)
    if not (player and player.valid) then
      AD.arg_err(player, "player specification")
    end

    local force = player.force
    if table_size(force.players) == 1 then
      AD.writeDebug("%s is the first player on %s. Initializing force data!",
                    {AD.argprint(player), AD.argprint(force)})
      AD_force.init_force_data(force)
    end

    local f_data = mod.force_data and mod.force_data[force.name]

    common_player.get_user_settings(player)
    settings_data.migrate_player_settings(player)
    common_player.nag(player)
    AD_gui.initialize_guis(player)

    local state
    local passon_flags = {ignore_player = player.index}
    for v_id, vehicle in pairs(f_data and f_data.vehicles or AD.EMPTY_TAB) do
      state = mod.vehicles[v_id]
      if state then
        AD_gui.gui_vehicle_publish(state, passon_flags)
      end
    end

    AD.entered_function("leave")
  end

  
  common_player.remove_player = function(player)
    AD.entered_function({player})

    player = AD.ascertain_player(player)
    if not (player and player.valid) then
      AD.entered_function({player}, "leave", "argument doesn't specify a valid player")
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
      for k, key in pairs({ "follow", "owner", "GCKI_owned_by", "GCKI_locked_by" }) do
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

    AD.entered_function("leave")
  end
end
