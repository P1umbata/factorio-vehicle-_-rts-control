


AD.entered_file()

return function(M)
  local follow_tab = {}

  
  
  
  local function populate_follow_tab(player, pane, vehicles)
    if not (pane and pane.valid) then return end
    pane.clear()

    local p_data = mod.player_data[player.index]
    p_data.follow_settings = p_data.follow_settings or { min_dist = 1, mid_dist = 10, max_dist = 16, vehicle_spacing = 7, layout_mode = "arc", wing_angle_from = 45, wing_angle_to = 150 }
    p_data.follow_settings.layout_mode = "arc"
    p_data.follow_settings.arc_side = p_data.follow_settings.arc_side or "behind"
    if p_data.follow_settings.wing_angle_from == nil then
      p_data.follow_settings.wing_angle_from = 45
    end
    if p_data.follow_settings.wing_angle_to == nil then
      p_data.follow_settings.wing_angle_to = 150
    end

    if not p_data.follow_cfg_mode or p_data.follow_cfg_mode == "all" then
      p_data.follow_cfg_mode = "type"
      p_data.follow_cfg_val = "ground"
    end
    local mode = p_data.follow_cfg_mode
    local val = p_data.follow_cfg_val
    local g_type = p_data.follow_cfg_group_type
    if mode == "model" and not g_type then
      g_type = (AD_sensors and AD_sensors.follow and AD_sensors.follow.get_model_movement_type and AD_sensors.follow.get_model_movement_type(val, player)) or "ground"
      p_data.follow_cfg_group_type = g_type
    end

    
    local filter_card = pane.add({
      type = "frame",
      name = "follow_filter_frame",
      direction = "vertical",
      style = "inside_shallow_frame_with_padding",
    })
    filter_card.style.horizontally_stretchable = true
    filter_card.style.padding = 10
    filter_card.style.bottom_margin = 8

    local filter_hdr = filter_card.add({
      type = "flow",
      name = "filter_hdr_flow",
      direction = "horizontal",
    })
    filter_hdr.style.horizontally_stretchable = true
    filter_hdr.style.vertical_align = "center"
    filter_hdr.style.bottom_margin = 4

    filter_hdr.add({
      type = "label",
      caption = {"AD-GUI.follow-filter-title"},
      style = "bold_label",
    })

    if M.render_vehicle_group_buttons then
      M.render_vehicle_group_buttons(filter_card, {
        player = player,
        mode = mode,
        val = val,
        action = "switch_follow_fleet_filter",
        name = "AD_follow_filter_flat_row",
        always_show_group_buttons = true,
        show_all_btn = false,
        is_global_tab = true,
        vehicles = vehicles,
        on_reset_fallback = function(new_m, new_v, new_g)
          if new_m == "all" then
            new_m, new_v = "type", "ground"
          end
          p_data.follow_cfg_mode = new_m
          p_data.follow_cfg_val = new_v
          p_data.follow_cfg_group_type = new_g or (new_m == "type" and new_v) or "ground"
        end,
      })
    end

    mode = p_data.follow_cfg_mode or "type"
    val = p_data.follow_cfg_val or "ground"
    g_type = p_data.follow_cfg_group_type

    
    local is_overridden = false
    local status_caption
    local models_tbl = (p_data.in_follow_config and p_data.follow_settings_models_draft) or p_data.follow_settings_models
    local types_tbl = (p_data.in_follow_config and p_data.follow_settings_types_draft) or p_data.follow_settings_types

    if mode == "model" then
      local mtype = g_type or (AD_sensors and AD_sensors.follow and AD_sensors.follow.get_model_movement_type and AD_sensors.follow.get_model_movement_type(val, player)) or "ground"
      if models_tbl and models_tbl[val] ~= nil then
        is_overridden = true
        status_caption = {"AD-GUI.follow-status-custom"}
      else
        status_caption = {"AD-GUI.follow-status-inherited-type", {"AD-GUI.filter-" .. mtype}}
      end
    elseif mode == "type" then
      if types_tbl and types_tbl[val] ~= nil then
        is_overridden = true
        status_caption = {"AD-GUI.follow-status-custom"}
      else
        status_caption = {"AD-GUI.follow-status-inherited-type", {"AD-GUI.filter-" .. val}}
      end
    else
      mode = "type"
      val = "ground"
      status_caption = {"AD-GUI.follow-status-inherited-type", {"AD-GUI.filter-ground"}}
    end

    local status_flow = filter_card.add({
      type = "flow",
      name = "follow_status_row",
      direction = "horizontal",
    })
    status_flow.style.horizontally_stretchable = true
    status_flow.style.vertical_align = "center"
    status_flow.style.top_margin = 6

    local status_lbl = status_flow.add({
      type = "label",
      name = "follow_status_lbl",
      caption = status_caption,
      style = is_overridden and "bold_label" or "caption_label",
    })
    status_lbl.style.horizontally_stretchable = true

    if is_overridden then
      status_flow.add({
        type = "button",
        name = AD.gui_vehicles_prefix .. "follow_reset_override",
        caption = {"AD-GUI.follow-reset-override"},
        tooltip = {"AD-GUI.follow-reset-override-tt"},
        style = "tool_button",
        tags = { action = "reset_follow_override", is_global_tab = true },
      })
    end

    local f_set
    if AD_sensors and AD_sensors.follow and AD_sensors.follow.get_effective_settings then
      local view_data = p_data
      if p_data.in_follow_config then
        view_data = {
          follow_settings = p_data.follow_settings_draft or p_data.follow_settings,
          follow_settings_types = p_data.follow_settings_types_draft or p_data.follow_settings_types,
          follow_settings_models = p_data.follow_settings_models_draft or p_data.follow_settings_models,
        }
      end
      f_set = AD_sensors.follow.get_effective_settings(view_data, mode == "model" and val or nil, mode == "type" and val or g_type)
    else
      f_set = (p_data.in_follow_config and p_data.follow_settings_draft) or p_data.follow_settings
    end

    
    local form_card = pane.add({
      type = "frame",
      name = "formation_frame",
      direction = "vertical",
      style = "inside_shallow_frame_with_padding",
    })
    form_card.style.horizontally_stretchable = true
    form_card.style.padding = 12
    form_card.style.bottom_margin = 8

    form_card.add({
      type = "label",
      caption = {"AD-GUI.wing-angles-title"},
      style = "bold_label",
    })

    local w_from = f_set.wing_angle_from or 45
    local row_from = form_card.add({
      type = "flow",
      name = "row_wing_from",
      direction = "horizontal",
    })
    row_from.style.horizontally_stretchable = true
    row_from.style.vertical_align = "center"
    row_from.style.top_margin = 6

    local lbl_from = row_from.add({
      type = "label",
      caption = {"", {"AD-GUI.wing-angle-from-name"}, ":"},
      tooltip = {"AD-GUI.wing-angle-from-tt"},
      style = "caption_label",
    })
    lbl_from.style.width = 100

    local btn_from_dec = row_from.add({
      type = "button",
      name = AD.gui_vehicles_prefix .. "follow_wing_from_dec",
      caption = "-",
      style = "tool_button",
      tooltip = {"AD-GUI.stepper-dec-tt"},
    })
    btn_from_dec.style.width = 24
    btn_from_dec.style.height = 24

    local slider_from = row_from.add({
      type = "slider",
      name = AD.gui_vehicles_prefix .. "follow_wing_from_slider",
      minimum_value = 0,
      maximum_value = 180,
      value = w_from,
      value_step = 5,
      tooltip = {"AD-GUI.wing-angle-from-tt"},
    })
    slider_from.style.horizontally_stretchable = true
    slider_from.style.maximal_width = 135

    local btn_from_inc = row_from.add({
      type = "button",
      name = AD.gui_vehicles_prefix .. "follow_wing_from_inc",
      caption = "+",
      style = "tool_button",
      tooltip = {"AD-GUI.stepper-inc-tt"},
    })
    btn_from_inc.style.width = 24
    btn_from_inc.style.height = 24

    local val_from_lbl = row_from.add({
      type = "label",
      name = AD.gui_vehicles_prefix .. "follow_wing_from_lbl",
      caption = {"", tostring(w_from), {"AD-GUI.unit-degrees"}},
      style = "bold_label",
    })
    val_from_lbl.style.width = 50
    val_from_lbl.style.horizontal_align = "right"

    local spacer_from = row_from.add({
      type = "empty-widget",
    })
    spacer_from.style.width = 61

    
    local w_to = f_set.wing_angle_to or 150
    local row_to = form_card.add({
      type = "flow",
      name = "row_wing_to",
      direction = "horizontal",
    })
    row_to.style.horizontally_stretchable = true
    row_to.style.vertical_align = "center"
    row_to.style.top_margin = 4

    local lbl_to = row_to.add({
      type = "label",
      caption = {"", {"AD-GUI.wing-angle-to-name"}, ":"},
      tooltip = {"AD-GUI.wing-angle-to-tt"},
      style = "caption_label",
    })
    lbl_to.style.width = 100

    local btn_to_dec = row_to.add({
      type = "button",
      name = AD.gui_vehicles_prefix .. "follow_wing_to_dec",
      caption = "-",
      style = "tool_button",
      tooltip = {"AD-GUI.stepper-dec-tt"},
    })
    btn_to_dec.style.width = 24
    btn_to_dec.style.height = 24

    local slider_to = row_to.add({
      type = "slider",
      name = AD.gui_vehicles_prefix .. "follow_wing_to_slider",
      minimum_value = 0,
      maximum_value = 180,
      value = w_to,
      value_step = 5,
      tooltip = {"AD-GUI.wing-angle-to-tt"},
    })
    slider_to.style.horizontally_stretchable = true
    slider_to.style.maximal_width = 135

    local btn_to_inc = row_to.add({
      type = "button",
      name = AD.gui_vehicles_prefix .. "follow_wing_to_inc",
      caption = "+",
      style = "tool_button",
      tooltip = {"AD-GUI.stepper-inc-tt"},
    })
    btn_to_inc.style.width = 24
    btn_to_inc.style.height = 24

    local val_to_lbl = row_to.add({
      type = "label",
      name = AD.gui_vehicles_prefix .. "follow_wing_to_lbl",
      caption = {"", tostring(w_to), {"AD-GUI.unit-degrees"}},
      style = "bold_label",
    })
    val_to_lbl.style.width = 50
    val_to_lbl.style.horizontal_align = "right"

    local spacer_to = row_to.add({
      type = "empty-widget",
    })
    spacer_to.style.width = 61

    
    local card = pane.add({
      type = "frame",
      name = "dist_frame",
      direction = "vertical",
      style = "inside_shallow_frame_with_padding",
    })
    card.style.horizontally_stretchable = true
    card.style.padding = 12

    card.add({
      type = "label",
      caption = {"AD-GUI.escort-distances-title"},
      style = "bold_label",
    })

    local is_mid_auto = (f_set.mid_auto ~= false)
    if is_mid_auto then
      local min_comm = (AD_sensors and AD_sensors.follow and AD_sensors.follow.get_commander_min_distance and AD_sensors.follow.get_commander_min_distance(2.5, f_set.vehicle_spacing or 7)) or math.max(4.0, (f_set.vehicle_spacing or 7) * 0.6 + 1.25)
      f_set.mid_dist = math.floor((min_comm + (f_set.max_dist or 16)) / 2 + 0.5)
    end

    local function add_slider_row(parent_frame, prefix_key, label_title, current_val, min_val, max_val, tooltip_text, is_disabled, has_auto_btn)
      local row = parent_frame.add({
        type = "flow",
        name = "row_" .. prefix_key,
        direction = "horizontal",
      })
      row.style.horizontally_stretchable = true
      row.style.vertical_align = "center"
      row.style.top_margin = 6

      local lbl = row.add({
        type = "label",
        caption = {"", label_title, ":"},
        tooltip = tooltip_text,
        style = "caption_label",
      })
      lbl.style.width = 100

      local btn_dec = row.add({
        type = "button",
        name = AD.gui_vehicles_prefix .. prefix_key .. "_dec",
        caption = "-",
        style = "tool_button",
        tooltip = {"AD-GUI.stepper-dec-tt"},
      })
      btn_dec.style.width = 24
      btn_dec.style.height = 24
      btn_dec.enabled = not is_disabled

      local slider = row.add({
        type = "slider",
        name = AD.gui_vehicles_prefix .. prefix_key .. "_dist_slider",
        minimum_value = min_val,
        maximum_value = max_val,
        value = current_val,
        value_step = 1,
        tooltip = tooltip_text,
      })
      slider.style.horizontally_stretchable = true
      slider.style.maximal_width = 135
      slider.enabled = not is_disabled

      local btn_inc = row.add({
        type = "button",
        name = AD.gui_vehicles_prefix .. prefix_key .. "_inc",
        caption = "+",
        style = "tool_button",
        tooltip = {"AD-GUI.stepper-inc-tt"},
      })
      btn_inc.style.width = 24
      btn_inc.style.height = 24
      btn_inc.enabled = not is_disabled

      local val_lbl = row.add({
        type = "label",
        name = AD.gui_vehicles_prefix .. prefix_key .. "_dist_lbl",
        caption = {"", tostring(current_val), {"AD-GUI.unit-tiles"}},
        style = "bold_label",
      })
      val_lbl.style.width = 50
      val_lbl.style.horizontal_align = "right"

      if has_auto_btn then
        local btn_auto = row.add({
          type = "button",
          name = AD.gui_vehicles_prefix .. "follow_mid_auto",
          caption = {"AD-GUI.btn-auto"},
          tooltip = {"AD-GUI.btn-auto-tt"},
          style = is_mid_auto and "green_button" or "button",
        })
        btn_auto.style.font = "default-semibold"
        btn_auto.style.horizontal_align = "center"
        btn_auto.style.vertical_align = "center"
        btn_auto.style.padding = 0
        btn_auto.style.height = 24
        btn_auto.style.width = 55
        btn_auto.style.left_margin = 6
      else
        local spacer = row.add({
          type = "empty-widget",
        })
        spacer.style.width = 61
      end
    end

    add_slider_row(card, "follow_mid", {"AD-GUI.dist-mid-name"}, f_set.mid_dist or 10, 2, 50, {"AD-GUI.dist-mid-tt"}, is_mid_auto, true)
    add_slider_row(card, "follow_max", {"AD-GUI.dist-max-name"}, f_set.max_dist or 16, 3, 50, {"AD-GUI.dist-max-tt"}, false, false)
    add_slider_row(card, "follow_spacing", {"AD-GUI.dist-spacing-name"}, f_set.vehicle_spacing or 7, 3, 30, {"AD-GUI.dist-spacing-tt"}, false, false)
  end
  follow_tab.populate_follow_tab = populate_follow_tab

  
  
  
  local function clear_preview(player)
    if not (player and player.valid) then return end
    local p_data = mod.player_data and mod.player_data[player.index]
    if p_data and p_data.follow_preview_ids then
      for _, rid in pairs(p_data.follow_preview_ids) do
        if rid and rid.valid then rid.destroy() end
      end
      p_data.follow_preview_ids = nil
    end
  end
  follow_tab.clear_preview = clear_preview

  
  
  
  local function update_preview(player)
    if not (player and player.valid) then return end
    clear_preview(player)

    local surface = player.surface
    if not (surface and surface.valid) then return end

    local is_entity = (player.character and player.character.valid)
    local target = is_entity and player.character or player.position
    local base_pos = player.position

    local p_data = mod.player_data and mod.player_data[player.index]
    local mode = p_data and p_data.follow_cfg_mode or "type"
    local val = p_data and p_data.follow_cfg_val or "ground"
    if mode == "all" then
      mode = "type"
      val = "ground"
    end
    local g_type = p_data and p_data.follow_cfg_group_type
    if mode == "model" and not g_type then
      g_type = (AD_sensors and AD_sensors.follow and AD_sensors.follow.get_model_movement_type and AD_sensors.follow.get_model_movement_type(val, player)) or "ground"
      if p_data then p_data.follow_cfg_group_type = g_type end
    end

    local f_set
    if AD_sensors and AD_sensors.follow and AD_sensors.follow.get_effective_settings then
      local view_data = p_data
      if p_data and p_data.in_follow_config then
        view_data = {
          follow_settings = p_data.follow_settings_draft or p_data.follow_settings,
          follow_settings_types = p_data.follow_settings_types_draft or p_data.follow_settings_types,
          follow_settings_models = p_data.follow_settings_models_draft or p_data.follow_settings_models,
        }
      end
      f_set = AD_sensors.follow.get_effective_settings(view_data, mode == "model" and val or nil, mode == "type" and val or g_type)
    else
      f_set = p_data and ((p_data.in_follow_config and p_data.follow_settings_draft) or p_data.follow_settings) or { mid_dist = 10, max_dist = 16, vehicle_spacing = 7 }
    end
    local max_d = f_set.max_dist or 16

    local ids = {}

    
    local preview_count = 20
    if mod.vehicles then
      local count = 0
      for _, vs in pairs(mod.vehicles) do
        if vs.follow == player.index and vs.entity and vs.entity.valid then
          local match = true
          if mode == "model" then
            match = (vs.entity.name == val)
          elseif mode == "type" then
            local mtype = (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vs.entity)) or "ground"
            match = (mtype == val)
          end
          if match then
            count = count + 1
          end
        end
      end
      if count > 0 then
        preview_count = count
      end
    end

    local char = player.character
    
    local preview_heading = 0

    
    local slot_v_size = 2.5
    local slot_radius = 1.25
    if mode == "model" and val ~= "all" then
      local proto = (prototypes and prototypes.entity and prototypes.entity[val])
        or (game and game.entity_prototypes and game.entity_prototypes[val])
      if proto and proto.collision_box then
        local cbox = proto.collision_box
        local w = math.abs(cbox.right_bottom.x - cbox.left_top.x)
        local h = math.abs(cbox.right_bottom.y - cbox.left_top.y)
        local v_size = math.max(w, h)
        if v_size > 0.5 then
          slot_v_size = math.min(10.0, v_size)
          slot_radius = slot_v_size * 0.5
        end
      end
    end

    local min_comm = (AD_sensors and AD_sensors.follow and AD_sensors.follow.get_commander_min_distance and AD_sensors.follow.get_commander_min_distance(slot_v_size, f_set.vehicle_spacing or 7)) or math.max(4.0, (f_set.vehicle_spacing or 7) * 0.6 + slot_radius)
    local min_d = min_comm
    local mid_d = f_set.mid_dist or math.floor((min_d + max_d) / 2 + 0.5)

    local slot_points = {}
    if AD_sensors and AD_sensors.follow and AD_sensors.follow.generate_escort_slots then
      local is_ground_or_amphibious = true
      if mode == "type" and (val == "flying" or val == "spider") then
        is_ground_or_amphibious = false
      end
      slot_points = AD_sensors.follow.generate_escort_slots(
        base_pos,
        preview_count,
        mid_d,
        f_set.wing_angle_from or 45,
        f_set.wing_angle_to or 150,
        preview_heading,
        slot_v_size,
        min_d,
        max_d,
        f_set.vehicle_spacing or 7,
        is_ground_or_amphibious
      )
    end

    
    local max_rows = 1
    local max_slot_r = mid_d
    for _, spt in ipairs(slot_points) do
      if spt.row and spt.row > max_rows then
        max_rows = spt.row
      end
      if spt.radius and spt.radius > max_slot_r then
        max_slot_r = spt.radius
      end
    end
    local delta_max = math.max(2.0, max_d - mid_d)
    local max_d_eff = max_slot_r + delta_max

    local function make_point(dx, dy)
      if is_entity then
        return {entity = target, offset = {dx, dy}}
      else
        return {x = base_pos.x + dx, y = base_pos.y + dy}
      end
    end

    
    local w_from = math.max(0, math.min(180, tonumber(f_set.wing_angle_from) or 45))
    local w_to = math.max(0, math.min(180, tonumber(f_set.wing_angle_to) or 150))
    if w_from > w_to then
      w_from, w_to = w_to, w_from
    end

    local span_rad = math.rad(w_to - w_from)
    local angle_color = {r = 0.05, g = 0.10, b = 0.18, a = 0.45}
    local ray_color = {r = 0.20, g = 0.65, b = 0.35, a = 0.60}

    if span_rad > 0.01 then
      
      ids[#ids + 1] = rendering.draw_arc{
        color = angle_color,
        max_radius = max_d_eff,
        min_radius = min_d,
        start_angle = preview_heading + math.rad(w_from),
        angle = span_rad,
        target = target,
        surface = surface,
        players = {player},
        draw_on_ground = false,
        render_layer = "higher-object-above",
      }

      
      ids[#ids + 1] = rendering.draw_arc{
        color = angle_color,
        max_radius = max_d_eff,
        min_radius = min_d,
        start_angle = preview_heading - math.rad(w_to),
        angle = span_rad,
        target = target,
        surface = surface,
        players = {player},
        draw_on_ground = false,
        render_layer = "higher-object-above",
      }
    end

    
    local drawn_angles = {}
    local function add_ray(ang)
      local normalized = math.floor((ang % (2 * math.pi)) * 1000 + 0.5)
      if not drawn_angles[normalized] then
        drawn_angles[normalized] = true
        local cos_a = math.cos(ang)
        local sin_a = math.sin(ang)
        ids[#ids + 1] = rendering.draw_line{
          from = make_point(cos_a * min_d, sin_a * min_d),
          to = make_point(cos_a * max_d_eff, sin_a * max_d_eff),
          surface = surface,
          color = ray_color,
          width = 1.5,
          players = {player},
          draw_on_ground = false,
          render_layer = "higher-object-above",
        }
      end
    end

    add_ray(preview_heading + math.rad(w_from))
    add_ray(preview_heading + math.rad(w_to))
    add_ray(preview_heading - math.rad(w_from))
    add_ray(preview_heading - math.rad(w_to))

    
    local arrow_color = {r = 0.20, g = 0.90, b = 0.40, a = 0.85}
    local arrow_R = max_d_eff + 0.6
    local arrow_len = 1.1
    local arrow_width = 0.9

    local function draw_right_pointing_arrow(cx, cy)
      local tip_x = cx + arrow_len * 0.5
      local tip_y = cy
      local left_x = cx - arrow_len * 0.5
      local left_y = cy - arrow_width * 0.5
      local right_x = cx - arrow_len * 0.5
      local right_y = cy + arrow_width * 0.5

      ids[#ids + 1] = rendering.draw_polygon{
        vertices = {
          make_point(tip_x, tip_y),
          make_point(left_x, left_y),
          make_point(right_x, right_y),
        },
        color = arrow_color,
        surface = surface,
        players = {player},
        draw_on_ground = false,
        render_layer = "higher-object-above",
      }
    end

    
    for _, deg in ipairs({-36, -18, 0, 18, 36}) do
      local ang = math.rad(deg)
      draw_right_pointing_arrow(math.cos(ang) * arrow_R, math.sin(ang) * arrow_R)
    end

    
    for _, deg in ipairs({144, 162, 180, 198, 216}) do
      local ang = math.rad(deg)
      draw_right_pointing_arrow(math.cos(ang) * arrow_R, math.sin(ang) * arrow_R)
    end

    
    ids[#ids + 1] = rendering.draw_circle{
      radius = min_d,
      target = target,
      surface = surface,
      color = {r = 1.0, g = 0.25, b = 0.2, a = 0.65},
      width = 2,
      filled = false,
      players = {player},
      draw_on_ground = false,
      render_layer = "higher-object-above",
    }

    
    local is_mid_auto = (f_set.mid_auto ~= false)
    if not is_mid_auto then
      ids[#ids + 1] = rendering.draw_circle{
        radius = mid_d,
        target = target,
        surface = surface,
        color = {r = 0.2, g = 0.9, b = 0.3, a = 0.65},
        width = 2,
        filled = false,
        players = {player},
        draw_on_ground = false,
        render_layer = "higher-object-above",
      }
    end

    
    ids[#ids + 1] = rendering.draw_circle{
      radius = max_d_eff,
      target = target,
      surface = surface,
      color = {r = 0.2, g = 0.6, b = 1.0, a = 0.65},
      width = 2,
      filled = false,
      players = {player},
      draw_on_ground = false,
      render_layer = "higher-object-above",
    }

    for _, spt in ipairs(slot_points) do
      local p_target = make_point(spt.dx, spt.dy)

      
      ids[#ids + 1] = rendering.draw_circle{
        radius = slot_radius,
        target = p_target,
        surface = surface,
        color = {r = 1.0, g = 0.85, b = 0.2, a = 0.55},
        width = 2,
        filled = false,
        players = {player},
        draw_on_ground = false,
        render_layer = "higher-object-above",
      }

      
      ids[#ids + 1] = rendering.draw_circle{
        radius = math.min(0.35, slot_radius * 0.3),
        target = p_target,
        surface = surface,
        color = {r = 1.0, g = 0.85, b = 0.2, a = 0.85},
        width = 1,
        filled = true,
        players = {player},
        draw_on_ground = false,
        render_layer = "higher-object-above",
      }
    end

    if p_data then
      p_data.follow_preview_ids = ids
    end
  end
  follow_tab.update_preview = update_preview

  
  
  
  local function deep_copy_table(t)
    if type(t) ~= "table" then return t end
    local res = {}
    for k, v in pairs(t) do
      res[k] = type(v) == "table" and deep_copy_table(v) or v
    end
    return res
  end

  local function enter_config_mode(player)
    if not (player and player.valid) then return end
    local p_data = mod.player_data and mod.player_data[player.index]
    if p_data then
      p_data.in_follow_config = true
      p_data.follow_cfg_manual_select = nil
      p_data.follow_settings_draft = deep_copy_table(p_data.follow_settings or { min_dist = 1, mid_dist = 10, max_dist = 16, vehicle_spacing = 7, layout_mode = "arc", wing_angle_from = 45, wing_angle_to = 150 })
      p_data.follow_settings_types_draft = deep_copy_table(p_data.follow_settings_types or {})
      p_data.follow_settings_models_draft = deep_copy_table(p_data.follow_settings_models or {})
    end
    update_preview(player)
  end
  follow_tab.enter_config_mode = enter_config_mode

  local function exit_config_mode(player)
    if not (player and player.valid) then return end
    clear_preview(player)

    local p_data = mod.player_data and mod.player_data[player.index]
    if p_data then
      p_data.follow_cfg_manual_select = nil
    end
    if p_data and p_data.in_follow_config then
      p_data.in_follow_config = nil

      
      if p_data.follow_settings_draft then
        p_data.follow_settings = p_data.follow_settings_draft
        p_data.follow_settings_draft = nil
      end
      if p_data.follow_settings_types_draft then
        p_data.follow_settings_types = p_data.follow_settings_types_draft
        p_data.follow_settings_types_draft = nil
      end
      if p_data.follow_settings_models_draft then
        p_data.follow_settings_models = p_data.follow_settings_models_draft
        p_data.follow_settings_models_draft = nil
      end

      p_data._escort_cache = nil
      p_data.escort_group_moving = true
      p_data.escort_force_reposition = true

      if player.character and player.character.valid then
        local char_orientation = player.character.orientation or 0
        p_data.last_arc_heading = (char_orientation * 2 * math.pi) - (math.pi / 2)
        p_data.escort_anchor_pos = { x = player.character.position.x, y = player.character.position.y }
      end

      
      if mod.vehicles then
        for _, v_state in pairs(mod.vehicles) do
          if v_state.follow == player.index or (v_state.follow_vehicle_id and player.vehicle and v_state.follow_vehicle_id == player.vehicle.unit_number) then
            v_state.escort_active_move = true
            v_state.goal = nil
            if v_state.path and AD_path and AD_path.remove_path_rendering then
              AD_path.remove_path_rendering(v_state)
            end
            v_state.path = nil
          end
        end
      end
    end
  end
  follow_tab.exit_config_mode = exit_config_mode

  
  
  
  follow_tab.update_all_settings_tabs = function(player, gui)
    if not (gui and gui.valid) then return end
    local inner = gui["inner-frame"]
    local tabbed_pane = inner and inner.valid and inner["AD_vehicles_tabbed_pane"]
    if not (tabbed_pane and tabbed_pane.valid) then return end

    local pane_follow = tabbed_pane["AD_follow_tab_pane"]
    if pane_follow and pane_follow.valid then
      populate_follow_tab(player, pane_follow)
    end
  end

  M.follow_tab = follow_tab
  M.settings_tabs = follow_tab 
end
