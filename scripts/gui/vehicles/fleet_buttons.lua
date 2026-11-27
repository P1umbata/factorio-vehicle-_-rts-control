AD.entered_file()

return function(M)
  local player_vehicles = M.player_vehicles

  local TYPE_ORDER = {"spider", "ground", "water", "flying", "amphibious"}
  local TYPE_NAMES = {
    spider = {"AD-GUI.filter-spider"}, ground = {"AD-GUI.filter-ground"},
    water = {"AD-GUI.filter-water"}, flying = {"AD-GUI.filter-flying"},
    amphibious = {"AD-GUI.filter-amphibious"},
  }
  local TYPE_LETTERS = {
    spider = {"AD-GUI.filter-letter-spider"}, ground = {"AD-GUI.filter-letter-ground"},
    water = {"AD-GUI.filter-letter-water"}, flying = {"AD-GUI.filter-letter-flying"},
    amphibious = {"AD-GUI.filter-letter-amphibious"},
  }

  local function get_entity(obj)
    return (obj and obj.object_name ~= "LuaEntity" and obj.entity) or obj
  end

  local function add_btn(flow, mode, val, is_active, opts, tag_action, extra_tags)
    local tags = {
      action = tag_action or "switch_fleet_filter",
      filter_mode = mode,
      filter_value = val,
      is_global_tab = true,
    }
    if extra_tags then
      for k, v in pairs(extra_tags) do
        tags[k] = v
      end
    end

    local btn_name = AD.gui_vehicles_prefix .. (tag_action or "fleet_filter") .. "_" .. tostring(mode) .. "_" .. tostring(val)
    local btn_style = is_active and "yellow_slot_button" or "slot_button"
    if opts.sprite then
      flow.add{
        type = "sprite-button",
        name = btn_name,
        sprite = opts.sprite,
        tooltip = opts.tooltip,
        style = btn_style,
        toggled = is_active,
        tags = tags,
      }
    else
      local b = flow.add{
        type = "button",
        name = btn_name,
        caption = opts.caption,
        tooltip = opts.tooltip,
        style = btn_style,
        toggled = is_active,
        tags = tags,
      }
      b.style.font = "default-bold"
      local tc = is_active and {1, 0.9, 0.3} or {1, 1, 1}
      b.style.font_color = tc
      b.style.hovered_font_color = tc
      b.style.clicked_font_color = tc
      b.style.selected_font_color = tc
      b.style.selected_hovered_font_color = tc
      b.style.selected_clicked_font_color = tc
    end
  end

  
  
  
  local function get_force_placed_vehicles(force)
    local result = {}
    if not (force and force.valid) then return result end
    for _, surface in pairs(game.surfaces) do
      local cars = surface.find_entities_filtered{force = force, type = "car"}
      for _, c in ipairs(cars) do
        if c.valid and not (AD_vehicle and AD_vehicle.is_excluded_vehicle and AD_vehicle.is_excluded_vehicle(c)) then
          result[c.unit_number] = c
        end
      end
      local spiders = surface.find_entities_filtered{force = force, type = "spider-vehicle"}
      for _, s in ipairs(spiders) do
        if s.valid and not (AD_vehicle and AD_vehicle.is_excluded_vehicle and AD_vehicle.is_excluded_vehicle(s)) then
          result[s.unit_number] = s
        end
      end
    end
    return result
  end

  player_vehicles.get_force_placed_vehicles = get_force_placed_vehicles
  M.get_force_placed_vehicles = get_force_placed_vehicles
  
  
  
  local function render_vehicle_group_buttons(frame, opts)
    if not (frame and frame.valid) then return end
    opts = opts or {}
    local player = opts.player
    if not (player and player.valid) then return end

    local mode = opts.mode or "all"
    local val = opts.val or "all"
    local tag_action = opts.action or "switch_fleet_filter"
    local extra_tags = opts.extra_tags or (opts.is_global_tab and { is_global_tab = true } or nil)
    local show_all = (opts.show_all_btn ~= false)

    local type_models = {}
    for _, tid in ipairs(TYPE_ORDER) do
      type_models[tid] = {}
    end

    local vehicles = opts.vehicles
    if not vehicles or not next(vehicles) then
      vehicles = (player.force and get_force_placed_vehicles(player.force))
                 or (mod.force_data[player.force.name] and mod.force_data[player.force.name].vehicles)
                 or {}
    end

    local model_counts, model_protos, total = {}, {}, 0
    for _, v_obj in pairs(vehicles) do
      local v = get_entity(v_obj)
      if v and v.valid and not (AD_vehicle and AD_vehicle.is_excluded_vehicle and AD_vehicle.is_excluded_vehicle(v)) then
        local mtype = AD_vehicle.master_get_vehicle_movement_type(v) or "ground"
        if not type_models[mtype] then type_models[mtype] = {} end
        if not model_counts[v.name] then
          model_counts[v.name] = 0
          table.insert(type_models[mtype], v.name)
        end
        model_counts[v.name] = model_counts[v.name] + 1
        model_protos[v.name] = v.prototype
        total = total + 1
      end
    end

    local type_counts = {}
    for tid, mlist in pairs(type_models) do
      local cnt = 0
      for _, m in ipairs(mlist) do cnt = cnt + (model_counts[m] or 0) end
      type_counts[tid] = cnt
    end

    if (mode == "type" and (type_counts[val] or 0) == 0) or (mode == "model" and (model_counts[val] or 0) == 0) then
      if show_all then
        mode, val = "all", "all"
      else
        mode, val = "type", "ground"
        for _, tid in ipairs(TYPE_ORDER) do
          if (type_counts[tid] or 0) > 0 then
            mode, val = "type", tid
            break
          end
        end
      end
      if opts.on_reset_fallback then
        opts.on_reset_fallback(mode, val, mode == "type" and val or nil)
      end
    end

    
    if tag_action == "switch_follow_fleet_filter" then
      local p_data = mod.player_data and mod.player_data[player.index]
      if not (p_data and p_data.follow_cfg_manual_select) then
        local escort_model_counts = {}
        local p_veh = player.vehicle
        local p_veh_id = p_veh and p_veh.valid and p_veh.unit_number

        if mod.vehicles then
          for _, v_state in pairs(mod.vehicles) do
            if v_state.follow == player.index or (p_veh_id and v_state.follow_vehicle_id == p_veh_id) then
              local v_ent = v_state.entity
              if v_ent and v_ent.valid then
                local mname = v_ent.name
                escort_model_counts[mname] = (escort_model_counts[mname] or 0) + 1
              end
            end
          end
        end

        local best_escort_model = nil
        local best_count = 0
        for mname, count in pairs(escort_model_counts) do
          if count > best_count and (model_counts[mname] or 0) > 0 then
            best_count = count
            best_escort_model = mname
          end
        end

        if best_escort_model then
          local v_ent_proto = model_protos[best_escort_model]
          local mtype = (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(v_ent_proto or best_escort_model)) or "ground"
          mode = "model"
          val = best_escort_model
          if p_data then
            p_data.follow_cfg_mode = "model"
            p_data.follow_cfg_val = best_escort_model
            p_data.follow_cfg_group_type = mtype
          end
          if opts.on_reset_fallback then
            opts.on_reset_fallback("model", best_escort_model, mtype)
          end
        end
      end
    end

    frame.clear()
    local flow = frame.add{
      type = "table",
      name = opts.name or "AD_filter_flat_row",
      column_count = opts.column_count or 20,
    }
    flow.style.horizontal_spacing = 6
    flow.style.vertical_spacing = 4

    
    if show_all then
      add_btn(flow, "all", "all", mode == "all", { caption = {"AD-GUI.filter-letter-all"} }, tag_action, extra_tags)
    end

    
    local first_group = true
    for _, tid in ipairs(TYPE_ORDER) do
      local group_models = type_models[tid] or {}
      if #group_models > 0 then
        table.sort(group_models)

        
        if show_all or not first_group then
          flow.add{
            type = "sprite-button",
            style = "slot_button",
            ignored_by_interaction = true,
          }
        end
        first_group = false

        
        add_btn(flow, "type", tid, mode == "type" and val == tid, { caption = TYPE_LETTERS[tid], tooltip = TYPE_NAMES[tid] }, tag_action, extra_tags)

        
        for _, m in ipairs(group_models) do
          local sp = (helpers.is_valid_sprite_path("entity/" .. m) and ("entity/" .. m)) or (helpers.is_valid_sprite_path("item/" .. m) and ("item/" .. m))
          local loc = (model_protos[m] and model_protos[m].localised_name) or m
          local tt = {"AD-GUI.filter-model-tt", loc, tostring(model_counts[m])}
          local is_model_active = (mode == "model" and val == m)
          local model_extra = { group_type = tid }
          if extra_tags then
            for ek, ev in pairs(extra_tags) do model_extra[ek] = ev end
          end
          if sp then
            add_btn(flow, "model", m, is_model_active, { sprite = sp, tooltip = tt }, tag_action, model_extra)
          else
            add_btn(flow, "model", m, is_model_active, { caption = loc, tooltip = tt }, tag_action, model_extra)
          end
        end
      end
    end
  end

  player_vehicles.render_vehicle_group_buttons = render_vehicle_group_buttons
  M.render_vehicle_group_buttons = render_vehicle_group_buttons

  AD.entered_file("leave")
end

