return function(M)
  local player_vehicles = M.player_vehicles
  local gui_names = M.gui_names or AD_gui_names.vehicles
  local col_names = M.col_names
  local tooltips = M.tooltips
  local get_gui = M.get_gui

  local set_elements_enabled_state, adjust_enabled_states

  local function get_surface_planet_sprite(surface)
    if not (surface and surface.valid) then return nil, nil end
    if surface.planet and surface.planet.valid then
      local p_name = surface.planet.name
      local sprite_path = "space-location/" .. p_name
      if helpers.is_valid_sprite_path(sprite_path) then
        local loc_name = surface.planet.prototype and surface.planet.prototype.localised_name or p_name
        return sprite_path, loc_name
      end
    end
    if helpers.is_valid_sprite_path("space-location/" .. surface.name) then
      return "space-location/" .. surface.name, surface.name
    end
    if surface.platform and surface.platform.valid then
      if helpers.is_valid_sprite_path("entity/space-platform-hub") then
        return "entity/space-platform-hub", surface.name
      end
    end
    return nil, nil
  end

  local function get_surface_planet_key(surface)
    if not (surface and surface.valid) then return nil end
    if surface.planet and surface.planet.valid then
      return "planet:" .. surface.planet.name
    end
    if surface.platform and surface.platform.valid then
      return "platform:" .. surface.name
    end
    return "surface:" .. surface.name
  end

  local function has_vehicles_on_multiple_planets(player, vehicles_hint)
    local force = player and player.valid and player.force
    if not (force and force.valid) then return false end

    local first_key = nil

    local function check_entity(v)
      if v and v.valid and v.surface and v.surface.valid then
        local key = get_surface_planet_key(v.surface)
        if key then
          if not first_key then
            first_key = key
          elseif first_key ~= key then
            return true
          end
        end
      end
      return false
    end

    if vehicles_hint and type(vehicles_hint) == "table" then
      for _, item in pairs(vehicles_hint) do
        local v = (item and item.object_name == "LuaEntity" and item) or (item and item.entity and item.entity.valid and item.entity)
        if check_entity(v) then
          return true
        end
      end
      if first_key and table_size(vehicles_hint) > 1 then
        return false
      end
    end

    local f_vehs = mod.force_data and mod.force_data[force.name] and mod.force_data[force.name].vehicles
    if f_vehs then
      for _, v in pairs(f_vehs) do
        if check_entity(v) then
          return true
        end
      end
      if first_key then
        return false
      end
    end

    if mod.vehicles then
      for _, st in pairs(mod.vehicles) do
        if st and st.entity and st.entity.valid and st.entity.force.name == force.name then
          if check_entity(st.entity) then
            return true
          end
        end
      end
    end

    return false
  end
  player_vehicles.has_vehicles_on_multiple_planets = has_vehicles_on_multiple_planets

  
  
  
  set_elements_enabled_state = function(tab, v_data)
    local player = AD.ascertain_player(tab.player_index)

    local id      = v_data.id
    local msg     = v_data.msg
    local enabled = v_data.enabled

    local element, tags

    
    local sel_cell = tab[col_names.select..id]
    element = sel_cell and (sel_cell.type == "flow" and sel_cell[AD.gui_vehicles_prefix.."sel_btn_"..id] or sel_cell)
    if element and element.valid then
      element.enabled = enabled
      local base_tt = msg
      if base_tt then
        if v_data.quality_loc then
          element.tooltip = {"", base_tt, " (", v_data.quality_loc, ")"}
        else
          element.tooltip = base_tt
        end
      else
        element.tooltip = ""
      end
      if v_data.quality then
        element.quality = v_data.quality
      else
        element.quality = nil
      end
      if v_data.select_state then
        element.style = 'autodrive_button_'..v_data.select_state
      end
    end

    
    if sel_cell and sel_cell.valid and sel_cell.type == "flow" then
      local planet_el = sel_cell[AD.gui_vehicles_prefix.."planet_icon_"..id]
      if planet_el and planet_el.valid then
        if v_data.show_planet then
          planet_el.sprite = v_data.planet_sprite or ""
          planet_el.tooltip = v_data.planet_tooltip or v_data.surface_name
          planet_el.visible = true
        else
          planet_el.visible = false
        end
      end
    end

    
    element = tab[col_names.id..id]
    if element and element.valid then
      element.caption = "#" .. tostring(id)
      element.tooltip = msg or ""
    end

    
    element = tab[col_names.locate..id]
    if element and element.valid then
      element.enabled = true
      element.tooltip = msg or {"AD-GUI.locate-vehicle-tt"}
    end

    
    element = tab[col_names.stop..id]
    if element and element.valid then
      element.enabled = enabled
      element.tooltip = msg or {tooltips..'stop'}
      element.style = v_data.has_activity and "autodrive_button_red" or "autodrive_button_off"
      element.style.size = 28
    end

    
    element = tab[col_names.follow..id]
    if element and element.valid then
      if v_data.follow ~= nil then
        element.enabled = v_data.follow
      else
        element.enabled = enabled
      end
      element.switch_state = v_data.follow_switch_state or 'left'
      element.allow_none_state = false
      element.style.width = 32
      element.tooltip = msg or v_data.follow_tooltip
    end

    
    element = tab[col_names.owner..id]
    if element and element.valid then
      element.caption = v_data.owner_caption or ''
      element.tooltip = v_data.owner_tooltip or ''
    end

    
    element = tab[col_names.locked..id]
    if element and element.valid then
      element.sprite = v_data.vehicle_is_active and '' or v_data.locked_icon
      element.tooltip = v_data.vehicle_is_active and '' or msg
    end

  end
  M.set_elements_enabled_state = set_elements_enabled_state

  
  
  
  adjust_enabled_states = function(player, gui_table, state)

    player = AD.ascertain_player(player)
    local p_data = mod.player_data[player.index]

    local vehicle, v_id
    if state and state.object_name == "LuaEntity" then
      vehicle = state
      v_id = vehicle.unit_number
      state = mod.vehicles and mod.vehicles[v_id]
    else
      vehicle = state and state.entity
      v_id = state and state.id
    end

    if not state then
      state = {
        id = v_id,
        entity = vehicle,
        grid_id = vehicle.grid and vehicle.grid.unique_id,
        custom_name = mod.named_vehicles and mod.named_vehicles.by_id and mod.named_vehicles.by_id[v_id] and mod.named_vehicles.by_id[v_id].name,
        owner = nil,
        follow = nil,
      }
    end

    local args = {}
    args.id = state.id or v_id

    local v_quality = vehicle.quality
    local q_name = v_quality and v_quality.name
    if q_name and q_name ~= "normal" then
      args.quality = q_name
      args.quality_loc = v_quality.localised_name
    else
      args.quality = false
      args.quality_loc = nil
    end

    local c_name = state.custom_name
    args.custom_name = c_name and AD.enquote(c_name) or tostring(state.id)
    args.can_rename_vehicle = AD_vehicle.can_rename_vehicle({
      vehicle = vehicle,
      player = player,
      new_name = c_name or ""
    }, script.mod_name)

    args.surface_name = vehicle.surface.name
    local p_sprite, p_loc = get_surface_planet_sprite(vehicle.surface)
    local multi_planets = (p_data and p_data.has_multi_planets ~= nil) and p_data.has_multi_planets or has_vehicles_on_multiple_planets(player)
    args.show_planet = multi_planets
    args.planet_sprite = p_sprite
    args.planet_tooltip = p_loc
    args.on_camera    = p_data.show_on_camera and
                          (p_data.show_on_camera.id == state.id)
    args.on_map       = p_data.show_on_map and
                          (p_data.show_on_map.id == state.id)

    local vehicle_belongs_to = AD_vehicle.vehicle_owner(state) or {name = ''}
    local owned_by_player = (state.owner == player.index)
    local follows_player = (state.follow == player.index)

    if vehicle.active then
      args.vehicle_is_active = true

      local followed_player = AD.ascertain_player(state.follow)
      followed_player = (followed_player and followed_player.valid) and
                          followed_player.name or ''

      if state.owner and not owned_by_player then
        args.enabled = false
        args.msg = {
          tooltips..'controlled_by_other',
          AD.loc_name(vehicle),
          vehicle_belongs_to.name,
        }
        args.follow_switch_state = 'left'
        args.owner_caption = vehicle_belongs_to.name
        args.can_unpublish =  not (state.owner or state.follow or state.follow_vehicle_id) or
                              owned_by_player or follows_player
        args.unpublish_tooltip = args.can_unpublish and
                                  {tooltips..'unpublish', AD.loc_name(vehicle)} or
                                  {
                                    tooltips..'unpublish_forbidden',
                                    AD.loc_name(vehicle),
                                    (state.follow and game.players[state.follow].name) or
                                    (state.owner and game.players[state.owner].name)
                                  }
      else
        args.enabled = true
        args.select_state = (state.selected and owned_by_player) and 'on' or 'off'
        local p_veh = player.vehicle or (player.character and player.character.vehicle)
        local is_current_veh = (p_veh and vehicle == p_veh)
        args.follow = not is_current_veh and ((follows_player or not state.follow) or false)
        args.follow_tooltip = is_current_veh and {tooltips..'follow_in_vehicle'} or
                                ((follows_player or not state.follow) and
                                  {tooltips..'follow'} or
                                  {tooltips..'follow_busy', followed_player})

        args.follow_switch_state = (args.follow and follows_player) and
                                    'right' or 'left'

        args.owner_caption = {
          '',
          (state.follow and followed_player) or
          (state.follow_vehicle_id and ("[Свита #" .. tostring(state.follow_vehicle_id) .. "]")) or
          (vehicle_belongs_to and vehicle_belongs_to.name) or
          ''
        }
        args.owner_tooltip =  (vehicle_belongs_to and {tooltips..'owner'}) or
                              (state.follow and
                                {tooltips..'follow_player', followed_player}) or
                              ''

        args.can_unpublish =  owned_by_player or follows_player or
                              not (state.owner or state.follow or state.follow_vehicle_id)

        args.unpublish_tooltip = args.can_unpublish and
                              {tooltips..'unpublish', AD.loc_name(vehicle)} or
                              {tooltips..'unpublish_forbidden',
                                AD.loc_name(vehicle),
                                (state.follow and game.players[state.follow].name) or
                                (state.owner and game.players[state.owner].name)
                              }
      end

    else
      args.enabled = false
      args.follow_switch_state = (state.follow == player.index) and 'right' or 'left'

      if GCKI and state.GCKI_locked_by then
        local locked_by_player = (state.GCKI_locked_by == player.index)
        args.locked_icon = 'item/'..GCKI_KEY_NAME

        if locked_by_player then
          args.msg = {"AUTODRIVE-gui.locked", AD.loc_name(vehicle)}
          args.unpublish_tooltip = locked_by_player and {
            tooltips..'unpublish',
            AD.loc_name(vehicle)
          }
        else
          local locker = AD.ascertain_player(state.GCKI_locked_by)
          locker = locker and locker.valid and locker.name or ''
          args.msg = {"AUTODRIVE-gui.locked_by_other", AD.loc_name(vehicle), locker}
          args.unpublish_tooltip = {
            tooltips..'unpublish_forbidden',
            AD.loc_name(vehicle),
            locker
          }
        end
        args.can_unpublish = locked_by_player
      else
        args.msg = {"AUTODRIVE-gui.inactive", AD.loc_name(vehicle)}
        args.locked_icon = 'autodrive-inactive'
        args.can_unpublish =  not (state.owner or state.follow or state.follow_vehicle_id) or
                              owned_by_player or follows_player
        args.unpublish_tooltip = args.can_unpublish and
                                  {tooltips..'unpublish', AD.loc_name(vehicle)} or
                                  {
                                    tooltips..'unpublish_forbidden',
                                    AD.loc_name(vehicle),
                                    (state.follow and game.players[state.follow].name) or
                                    (state.owner and game.players[state.owner].name)
                                  }
      end
    end

    args.has_activity = AD_vehicle.master_has_activity and AD_vehicle.master_has_activity(state or vehicle)
    set_elements_enabled_state(gui_table, args)

  end
  M.adjust_enabled_states = adjust_enabled_states

  
  
  
  local function create_table_header(vehicle_list, player, has_multi_planets)
    if not (vehicle_list and vehicle_list.valid) then return end
    player = AD.ascertain_player(player or vehicle_list.player_index)
    local prefix = AD.gui_vehicles_prefix

    if has_multi_planets == nil then
      local p_data = mod.player_data and mod.player_data[player.index]
      has_multi_planets = (p_data and p_data.has_multi_planets ~= nil) and p_data.has_multi_planets or has_vehicles_on_multiple_planets(player)
    end

    
    local hdr_cell = vehicle_list[prefix .. "hdr_select_flow"] or vehicle_list[prefix .. "master_select_button"]
    if not hdr_cell then
      local hdr_flow = vehicle_list.add({
        type = "flow",
        name = prefix .. "hdr_select_flow",
        direction = "horizontal",
      })
      hdr_flow.style.vertical_align = "center"
      hdr_flow.style.horizontal_spacing = 4

      local spacer = hdr_flow.add({
        type = "empty-widget",
        name = prefix .. "hdr_planet_spacer",
      })
      spacer.style.width = 20
      spacer.style.height = 28
      spacer.visible = (has_multi_planets == true)

      local el = hdr_flow.add({
        type = "sprite-button",
        name = prefix .. "master_select_button",
        sprite = "autodrive-control",
        style = "autodrive_button_off",
        tooltip = {"AD-GUI.master-select-tt"},
      })
      el.style.size = 28
    else
      if hdr_cell.type == "flow" then
        local spacer = hdr_cell[prefix .. "hdr_planet_spacer"]
        if spacer and spacer.valid then
          spacer.visible = (has_multi_planets == true)
        end
      end
    end

    
    local hdr_2 = vehicle_list[prefix .. "hdr_empty_2"]
    if not hdr_2 then
      hdr_2 = vehicle_list.add({
        type = "empty-widget",
        name = prefix .. "hdr_empty_2",
      })
    end
    hdr_2.style.minimal_width = 140
    hdr_2.style.maximal_width = 180
    hdr_2.style.height = 28

    
    local hdr_3 = vehicle_list[prefix .. "hdr_empty_3"]
    if not hdr_3 then
      hdr_3 = vehicle_list.add({
        type = "empty-widget",
        name = prefix .. "hdr_empty_3",
      })
    end
    hdr_3.style.minimal_width = 100
    hdr_3.style.height = 28

    
    local hdr_locate = vehicle_list[prefix .. "hdr_empty_locate"]
    if not hdr_locate then
      hdr_locate = vehicle_list.add({
        type = "empty-widget",
        name = prefix .. "hdr_empty_locate",
      })
    end
    hdr_locate.style.size = 28

    
    if not vehicle_list[prefix .. "master_follow_switch"] then
      local el = vehicle_list.add({
        type = "switch",
        name = prefix .. "master_follow_switch",
        switch_state = "left",
        allow_none_state = false,
        tooltip = {"AD-GUI.master-follow-tt"},
      })
      el.style.width = 32
    end

    
    local hdr_7 = vehicle_list[prefix .. "hdr_empty_7"]
    if not hdr_7 then
      hdr_7 = vehicle_list.add({
        type = "empty-widget",
        name = prefix .. "hdr_empty_7",
      })
    end
    hdr_7.style.minimal_width = 80
    hdr_7.style.height = 28

    
    if not vehicle_list[prefix .. "hdr_empty_8"] then
      local el = vehicle_list.add({
        type = "empty-widget",
        name = prefix .. "hdr_empty_8",
      })
      el.style.size = 20
    end

    
    if not vehicle_list[prefix .. "master_stop_button"] then
      local el = vehicle_list.add({
        type = "sprite-button",
        name = prefix .. "master_stop_button",
        sprite = "utility/stop",
        style = "autodrive_button_off",
        tooltip = {"AD-GUI.master-stop-tt"},
      })
      el.style.size = 28
    end

  end
  M.create_table_header = create_table_header

  
  
  
  player_vehicles.add_to_gui = function(player, vehicles_or_state)

    player = AD.ascertain_player(player)

    local main_frame = player.gui.screen[gui_names.frames.main]
    if not (main_frame and main_frame.valid and main_frame.visible) then
      return
    end

    local force = player.force
    local p_data = mod.player_data[player.index]

    local state, have_state, vehicles

    if vehicles_or_state.object_name == "LuaEntity" then
      vehicles = {vehicles_or_state}
    elseif vehicles_or_state.entity then
      vehicles = {vehicles_or_state.entity}
      state = vehicles_or_state
      have_state = true
    else
      local cnt = table_size(vehicles_or_state)
      vehicles = vehicles_or_state
    end

    local vehicle_list = player_vehicles.get_gui_table(player)

    local has_multi_planets = has_vehicles_on_multiple_planets(player, vehicles)
    if p_data then
      p_data.has_multi_planets = has_multi_planets
    end

    
    create_table_header(vehicle_list, player, has_multi_planets)

    local element, custom_name, v_id, v_locker, v_owner,
          player_is_owner_or_locker, player_named_vehicle, named_by,
          show_toggle_button, show_on_map, show_on_camera

    for v, vehicle in pairs(vehicles) do
      v_id = (have_state and state.id) or
              (vehicle and vehicle.valid and vehicle.unit_number)
      state = (have_state and state) or (v_id and mod.vehicles and mod.vehicles[v_id])
      local actual_vehicle = (vehicle and vehicle.valid and vehicle) or (state and state.entity and state.entity.valid and state.entity)

      local passes_filter = true
      if player_vehicles.is_vehicle_matching_filters then
        passes_filter = player_vehicles.is_vehicle_matching_filters(actual_vehicle or state, p_data)
      end

      if actual_vehicle and actual_vehicle.valid and passes_filter then
        show_toggle_button = true
        v_locker = state and state.GCKI_locked_by
        v_owner = state and state.owner
        named_by = mod.named_vehicles and mod.named_vehicles.by_id and mod.named_vehicles.by_id[v_id] and
                    mod.named_vehicles.by_id[v_id].named_by
        local custom_name = (state and state.custom_name) or
                            (mod.named_vehicles and mod.named_vehicles.by_id and mod.named_vehicles.by_id[v_id] and
                              mod.named_vehicles.by_id[v_id].name)
        player_is_owner_or_locker = (v_owner == player.index) or
                                    (v_locker == player.index) or
                                    (v_owner == nil)
        player_named_vehicle      = (named_by == player.index)

        show_on_map     = (p_data.show_on_map and p_data.show_on_map.entity and
                            p_data.show_on_map.entity.valid and
                            p_data.show_on_map.entity.unit_number == v_id) or
                          false

        show_on_camera  = (p_data.show_on_camera and p_data.show_on_camera.entity and
                            p_data.show_on_camera.entity.valid and
                            p_data.show_on_camera.entity.unit_number == v_id) or
                          false

        local actual_vehicle = (vehicle and vehicle.valid and vehicle) or (state and state.entity and state.entity.valid and state.entity)
        local v_quality = actual_vehicle and actual_vehicle.quality
        local q_name = v_quality and v_quality.name
        local has_quality = q_name and q_name ~= "normal"

        
        if not vehicle_list[col_names.select..v_id] then
          local sel_flow = vehicle_list.add({
            type = "flow",
            name = col_names.select..v_id,
            direction = "horizontal",
          })
          sel_flow.style.vertical_align = "center"
          sel_flow.style.horizontal_spacing = 4

          local p_sprite, p_loc = get_surface_planet_sprite(actual_vehicle.surface)
          local planet_icon = sel_flow.add({
            type = "sprite",
            name = AD.gui_vehicles_prefix .. "planet_icon_" .. v_id,
            sprite = (has_multi_planets and p_sprite) or "",
            tooltip = p_loc or actual_vehicle.surface.name,
          })
          planet_icon.style.size = 20
          planet_icon.style.top_margin = 4
          planet_icon.style.bottom_margin = 4
          planet_icon.visible = (has_multi_planets == true)

          local sel_btn = sel_flow.add({
            type = 'sprite-button',
            name = AD.gui_vehicles_prefix .. "sel_btn_" .. v_id,
            sprite = "entity/"..vehicle.name,
            quality = has_quality and q_name or nil,
            style = 'autodrive_button_off',
          })
          sel_btn.style.size = 28
        end

        
        if not vehicle_list[col_names.proto_name..v_id] then
          local pass_on_flags = {ignore_custom_name = true, ignore_unit_number = true}
          element = vehicle_list.add({
            type = "label",
            name = col_names.proto_name..v_id,
            caption = AD.loc_name(vehicle, pass_on_flags),
          })
          element.style.single_line = false
          element.style.minimal_width = 140
          element.style.maximal_width = 180
          element.style.vertical_align = "center"
        end

        
        if not vehicle_list[col_names.id..v_id] then
          element = vehicle_list.add({
            type = "label",
            name = col_names.id..v_id,
            caption = "#" .. tostring(v_id),
            style = "caption_label",
          })
          element.style.minimal_width = 80
          element.style.vertical_align = "center"
        end

        
        if not vehicle_list[col_names.locate..v_id] then
          local loc_sprite = (helpers.is_valid_sprite_path("virtual-signal/signal-map-marker") and "virtual-signal/signal-map-marker") or
                             (helpers.is_valid_sprite_path("utility/map") and "utility/map") or
                             (helpers.is_valid_sprite_path("utility/center") and "utility/center") or
                             "utility/search_icon"
          element = vehicle_list.add({
            type = 'sprite-button',
            name = col_names.locate..v_id,
            sprite = loc_sprite,
            style = 'autodrive_button_off',
            tooltip = {"AD-GUI.locate-vehicle-tt"},
          })
          element.style.size = 28
        end

        
        if not vehicle_list[col_names.follow..v_id] then
          element = vehicle_list.add({
            type = 'switch',
            name = col_names.follow..v_id,
            switch_state = 'left',
            allow_none_state = false,
            tooltip = {tooltips.."follow"},
          })
          element.style.width = 32
        end

        
        if not vehicle_list[col_names.owner..v_id] then
          element = vehicle_list.add({
            type = 'label',
            name = col_names.owner..v_id,
            caption = {'', ''},
            tooltip = {tooltips.."owner"},
          })
          element.style.single_line = true
          element.style.minimal_width = 80
        end

        
        if not vehicle_list[col_names.locked..v_id] then
          element = vehicle_list.add({
            type = 'sprite',
            name = col_names.locked..v_id,
            sprite = '',
            caption = {'', ''},
          })
          element.style.size = 20
        end

        
        if not vehicle_list[col_names.stop..v_id] then
          local has_act = AD_vehicle.master_has_activity and AD_vehicle.master_has_activity(state or actual_vehicle)
          element = vehicle_list.add({
            type = 'sprite-button',
            name = col_names.stop.. v_id,
            sprite = 'utility/stop',
            style = has_act and 'autodrive_button_red' or 'autodrive_button_off',
            tooltip = {tooltips.."stop"},
          })
          element.style.size = 28
        end

end
    end

    player_vehicles.update_master_header_controls(player, vehicle_list)

  end

  
  
  
  player_vehicles.update_master_header_controls = function(player, vehicle_list)
    vehicle_list = vehicle_list or (player and player.valid and player_vehicles.get_gui_table(player, {dont_create = true}))
    if not (vehicle_list and vehicle_list.valid) then return end

    local p_veh = player.vehicle or (player.character and player.character.vehicle)
    local p_data = mod.player_data and mod.player_data[player.index]
    local f_func = player_vehicles.is_vehicle_matching_filters

    
    local master_sw = vehicle_list[AD.gui_vehicles_prefix .. "master_follow_switch"]
    if master_sw and master_sw.valid then
      local all_following = true
      local follow_count = 0
      local follow_prefix = col_names.follow
      for _, child in ipairs(vehicle_list.children) do
        if AD.prefixed(child.name, follow_prefix) then
          local v_id = AD.number_from_string(child.name, AD_gui.vehicles_id_pattern)
          if v_id then
            local v = (mod.vehicles and mod.vehicles[v_id] and mod.vehicles[v_id].entity) or game.get_entity_by_unit_number(v_id)
            if v and v.valid and v ~= p_veh and v.surface == player.surface and v.force.name == player.force.name then
              follow_count = follow_count + 1
              local v_state = mod.vehicles and mod.vehicles[v_id]
              if not (v_state and v_state.follow == player.index) then
                all_following = false
              end
            end
          end
        end
      end
      if follow_count > 0 and all_following then
        master_sw.switch_state = "right"
      else
        master_sw.switch_state = "left"
      end
      master_sw.allow_none_state = false
      master_sw.style.width = 32
    end

    
    local prefix = AD.gui_vehicles_prefix
    local hdr_cell = vehicle_list[prefix .. "hdr_select_flow"] or vehicle_list[prefix .. "master_select_button"]
    local master_select_btn = (hdr_cell and hdr_cell.type == "flow" and hdr_cell[prefix .. "master_select_button"]) or hdr_cell
    if master_select_btn and master_select_btn.valid then
      local any_sel = false
      for _, v_state in pairs(mod.vehicles or {}) do
        if v_state.selected and (v_state.owner == player.index or v_state.GCKI_owned_by == player.index or AD_vehicle.vehicle_owner(v_state) == player) then
          any_sel = true
          break
        end
      end
      master_select_btn.style = any_sel and "autodrive_button_on" or "autodrive_button_off"
    end

    
    local master_stop_btn = vehicle_list[prefix .. "master_stop_button"]
    if master_stop_btn and master_stop_btn.valid then
      local any_active = false
      for _, v_state in pairs(mod.vehicles or {}) do
        local v = v_state.entity
        if v and v.valid and v.force.name == player.force.name and v.surface == player.surface then
          if not f_func or f_func(v_state, p_data) then
            if AD_vehicle.master_has_activity and AD_vehicle.master_has_activity(v_state) then
              any_active = true
              break
            end
          end
        end
      end
      master_stop_btn.style = any_active and "autodrive_button_red" or "autodrive_button_off"
      master_stop_btn.style.size = 28
    end
    if hdr_cell and hdr_cell.valid and hdr_cell.type == "flow" then
      local spacer = hdr_cell[prefix .. "hdr_planet_spacer"]
      if spacer and spacer.valid then
        local multi = (p_data and p_data.has_multi_planets ~= nil) and p_data.has_multi_planets or has_vehicles_on_multiple_planets(player)
        spacer.visible = (multi == true)
      end
    end
  end

  
  
  
  player_vehicles.remove_from_gui = function(player, vehicles, flags)

    player = AD.ascertain_player(player)

    local keep_gui_visible = flags and flags.keep_gui_visible
    local gui = get_gui(player)
    local pass_on = {dont_create = true}
    local vehicle_list = player_vehicles.get_gui_table(player, gui, pass_on)

    if not vehicle_list then
      return
    end

    local id, col_name
    for v, vehicle in pairs(vehicles) do
      id = vehicle.unit_number

      for c, column in pairs(col_names) do
        col_name = column..id
        if vehicle_list[col_name] and vehicle_list[col_name].valid then
          vehicle_list[col_name].destroy()
        end
      end

      if not (#vehicle_list.children > 14 or keep_gui_visible) then
        gui.visible = false
        
      end
    end

  end

  
  
  
  player_vehicles.update_vehicle_entry = function(player, state)

    player = AD.ascertain_player(player)

    if player.connected then
      local vehicle_list = player_vehicles.get_gui_table(player)

      adjust_enabled_states(player, vehicle_list, state)
end

  end

  
  
  
  player_vehicles.refresh_activity_states = function(player, vehicle_list)
    if not (player and player.valid and player.connected) then return end
    local main_frame = player.gui.screen[gui_names.frames.main]
    if not (main_frame and main_frame.valid and main_frame.visible) then return end

    vehicle_list = vehicle_list or player_vehicles.get_gui_table(player, {dont_create = true})
    if not (vehicle_list and vehicle_list.valid) then return end

    local any_active = false
    local f_func = player_vehicles.is_vehicle_matching_filters
    local p_data = mod.player_data and mod.player_data[player.index]
    local prefix = col_names.stop
    local prefix_len = string.len(prefix)

    for _, child in pairs(vehicle_list.children) do
      if child.valid and child.type == "sprite-button" and string.sub(child.name, 1, prefix_len) == prefix then
        local v_id = tonumber(string.sub(child.name, prefix_len + 1))
        if v_id then
          local v_state = mod.vehicles and mod.vehicles[v_id]
          local act = AD_vehicle.master_has_activity and AD_vehicle.master_has_activity(v_state or (v_id and game.get_entity_by_unit_number(v_id)))
          local target_style = act and "autodrive_button_red" or "autodrive_button_off"
          if child.style.name ~= target_style then
            child.style = target_style
            child.style.size = 28
          end
          if act then
            local v = (v_state and v_state.entity) or (v_id and game.get_entity_by_unit_number(v_id))
            if v and v.valid and v.force.name == player.force.name and v.surface == player.surface then
              if not f_func or f_func(v_state or v, p_data) then
                any_active = true
              end
            end
          end
        end
      end
    end

    local master_stop_btn = vehicle_list[AD.gui_vehicles_prefix .. "master_stop_button"]
    if master_stop_btn and master_stop_btn.valid then
      local target_style = any_active and "autodrive_button_red" or "autodrive_button_off"
      if master_stop_btn.style.name ~= target_style then
        master_stop_btn.style = target_style
        master_stop_btn.style.size = 28
      end
    end
  end
  M.refresh_activity_states = player_vehicles.refresh_activity_states

end
