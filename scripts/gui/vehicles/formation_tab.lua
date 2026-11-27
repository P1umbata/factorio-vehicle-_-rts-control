

AD.entered_file()

local settings_data = require("scripts.gui.vehicles.settings_data")
local Layout = require("scripts.vehicle_groups.layout")

return function(M)
  local formation_tab = {}
  local gui_names = M.gui_names
  local prefix = AD.gui_vehicles_prefix

  
  
  
  local function add_slider_control(parent, opts)
    if opts.caption then
      local lbl = parent.add({
        type = "label",
        caption = {"", opts.caption, ":"},
        tooltip = opts.tooltip,
        style = "caption_label",
      })
      if opts.label_width then
        lbl.style.width = opts.label_width
      end
    end

    local row_tags = opts.tags

    local btn_dec = parent.add({
      type = "button",
      name = opts.name .. "_dec",
      caption = "-",
      tooltip = opts.tooltip,
      style = "tool_button",
      tags = row_tags,
    })
    btn_dec.style.width = 24
    btn_dec.style.height = 24

    local slider = parent.add({
      type = "slider",
      name = opts.name .. "_slider",
      minimum_value = opts.min,
      maximum_value = opts.max,
      value = opts.value,
      value_step = opts.step or 1,
      tooltip = opts.tooltip,
      tags = row_tags,
    })
    slider.style.horizontally_stretchable = true
    if opts.slider_min_width then
      slider.style.minimal_width = opts.slider_min_width
    end
    slider.style.maximal_width = opts.slider_max_width or 160

    local btn_inc = parent.add({
      type = "button",
      name = opts.name .. "_inc",
      caption = "+",
      tooltip = opts.tooltip,
      style = "tool_button",
      tags = row_tags,
    })
    btn_inc.style.width = 24
    btn_inc.style.height = 24

    local num_str = opts.format_decimals and string.format("%." .. tostring(opts.format_decimals) .. "f", opts.value) or tostring(opts.value)
    local val_caption
    if opts.unit_key then
      val_caption = {"", num_str, {opts.unit_key}}
    elseif opts.unit and opts.unit ~= "" then
      val_caption = num_str .. " " .. opts.unit
    else
      val_caption = num_str
    end

    local val_lbl = parent.add({
      type = "label",
      name = opts.name .. "_lbl",
      caption = val_caption,
      tooltip = opts.tooltip,
      style = "bold_label",
    })
    val_lbl.style.width = opts.val_width or 70
    val_lbl.style.horizontal_align = "right"
  end

  
  
  
  local function populate_formation_tab(player, pane, vehicles)
    if not (pane and pane.valid) then return end
    pane.style.maximal_height = 820
    pane.clear()

    local p_data = mod.player_data and mod.player_data[player.index]
    if p_data then
      p_data.formation_settings_models = p_data.formation_settings_models or {}
      p_data.formation_settings_types = p_data.formation_settings_types or {}
    end

    if p_data and (not p_data.formation_cfg_mode or p_data.formation_cfg_mode == "all") then
      p_data.formation_cfg_mode = "type"
      p_data.formation_cfg_val = "ground"
      p_data.formation_cfg_group_type = "ground"
    end

    local mode = (p_data and p_data.formation_cfg_mode) or "type"
    local val = (p_data and p_data.formation_cfg_val) or "ground"
    if mode == "all" then
      mode = "type"
      val = "ground"
    end
    local g_type = (p_data and p_data.formation_cfg_group_type) or (mode == "type" and val) or nil

    
    local filter_card = pane.add({
      type = "frame",
      name = "formation_filter_frame",
      direction = "vertical",
      style = "inside_shallow_frame_with_padding",
    })
    filter_card.style.horizontally_stretchable = true
    filter_card.style.padding = 10
    filter_card.style.bottom_margin = 8

    local filter_hdr = filter_card.add({
      type = "flow",
      name = "formation_filter_hdr_flow",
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
        action = "switch_formation_fleet_filter",
        name = "AD_formation_filter_flat_row",
        show_all_btn = false,
        is_global_tab = true,
        vehicles = vehicles,
        on_reset_fallback = function(new_m, new_v, new_g)
          if new_m == "all" then
            new_m, new_v = "type", "ground"
          end
          if p_data then
            p_data.formation_cfg_mode = new_m
            p_data.formation_cfg_val = new_v
            p_data.formation_cfg_group_type = new_g or (new_m == "type" and new_v) or "ground"
          end
        end,
      })
    end

    if p_data then
      mode = p_data.formation_cfg_mode or "type"
      val = p_data.formation_cfg_val or "ground"
      g_type = p_data.formation_cfg_group_type
    end

    
    local is_overridden = false
    local status_caption
    local models_tbl = p_data and p_data.formation_settings_models
    local types_tbl = p_data and p_data.formation_settings_types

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
      name = "formation_status_row",
      direction = "horizontal",
    })
    status_flow.style.horizontally_stretchable = true
    status_flow.style.vertical_align = "center"
    status_flow.style.top_margin = 6

    local status_lbl = status_flow.add({
      type = "label",
      name = "formation_status_lbl",
      caption = status_caption,
      style = is_overridden and "bold_label" or "caption_label",
    })
    status_lbl.style.horizontally_stretchable = true

    if is_overridden then
      status_flow.add({
        type = "button",
        name = prefix .. "formation_reset_override",
        caption = {"AD-GUI.follow-reset-override"},
        tooltip = {"AD-GUI.follow-reset-override-tt"},
        style = "tool_button",
        tags = { action = "reset_formation_override", is_global_tab = true },
      })
    end

    
    local eff_model = (mode == "model" and val ~= "all" and val) or nil
    local eff_type = (mode == "type" and val ~= "all" and val) or g_type or nil
    local active_form_set = settings_data.get_effective_formation_settings(player, eff_model, eff_type)

    local form_card = pane.add({
      type = "frame",
      name = "formation_parameters_frame",
      direction = "vertical",
      style = "inside_shallow_frame_with_padding",
    })
    form_card.style.horizontally_stretchable = true
    form_card.style.padding = 8
    form_card.style.bottom_margin = 6

    local slider_tags = {
      filter_mode = mode,
      filter_value = val,
      group_type = g_type,
      is_global_tab = true,
    }

    local controls_row = form_card.add({
      type = "flow",
      name = "row_formation_controls",
      direction = "horizontal",
    })
    controls_row.style.horizontally_stretchable = true
    controls_row.style.vertical_align = "center"
    controls_row.style.horizontal_spacing = 12

    
    local active_shape = (active_form_set and active_form_set.shape) or "circle"
    local shapes_flow = controls_row.add({
      type = "flow",
      name = "formation_shapes_flow",
      direction = "horizontal",
    })
    shapes_flow.style.vertical_align = "center"
    shapes_flow.style.horizontal_spacing = 4

    local available_shapes = (Layout and Layout.get_available_shapes and Layout.get_available_shapes()) or {}
    for _, shape_info in ipairs(available_shapes) do
      local is_active = (active_shape == shape_info.id)
      local shape_tags = {
        action = "set_formation_shape",
        shape = shape_info.id,
        filter_mode = mode,
        filter_value = val,
        group_type = g_type,
        is_global_tab = true,
      }
      local btn = shapes_flow.add({
        type = "button",
        name = prefix .. "set_formation_shape_" .. shape_info.id,
        caption = {shape_info.locale_key},
        tooltip = {shape_info.tooltip_key},
        style = "tool_button",
        toggled = is_active,
        tags = shape_tags,
      })
      btn.style.height = 26
      btn.style.minimal_width = 60
      btn.style.left_padding = 6
      btn.style.right_padding = 6
      btn.style.font = "default-semibold"
    end

    if mode == "model" and eff_model then
      local v_size = settings_data.get_vehicle_size(eff_model, player)
      local min_tiles = math.ceil((v_size + 0.4) * 10 - 1e-6) / 10
      local max_tiles = math.max(40, math.ceil(v_size * 4 + 20))
      local computed_tiles = settings_data.compute_spacing(v_size, active_form_set)
      local cur_tiles = tonumber(string.format("%.1f", math.max(min_tiles, math.min(max_tiles, computed_tiles))))
      local tile_tags = {
        filter_mode = mode,
        filter_value = val,
        group_type = g_type,
        is_global_tab = true,
        slider_min = min_tiles,
        slider_max = max_tiles,
      }
      local tile_cell = controls_row.add({
        type = "flow",
        name = "cell_spacing_tiles",
        direction = "horizontal",
      })
      tile_cell.style.horizontally_stretchable = true
      tile_cell.style.vertical_align = "center"
      add_slider_control(tile_cell, {
        name = prefix .. "set_spacing_tiles",
        tooltip = {"AD-GUI.settings-spacing-tiles"},
        min = min_tiles,
        max = max_tiles,
        step = 0.1,
        value = cur_tiles,
        format_decimals = 1,
        unit_key = "AD-GUI.unit-tiles",
        slider_min_width = 180,
        slider_max_width = 320,
        val_width = 76,
        tags = tile_tags,
      })
    else
      local left_cell = controls_row.add({
        type = "flow",
        name = "cell_spacing_mult",
        direction = "horizontal",
      })
      left_cell.style.horizontally_stretchable = true
      left_cell.style.vertical_align = "center"
      add_slider_control(left_cell, {
        name = prefix .. "set_spacing_mult",
        tooltip = {"AD-GUI.settings-spacing-mult"},
        min = 0.2,
        max = 3.0,
        step = 0.1,
        value = active_form_set.spacing_mult,
        format_decimals = 1,
        unit = "x",
        slider_min_width = 90,
        slider_max_width = 160,
        val_width = 42,
        tags = slider_tags,
      })

      local right_cell = controls_row.add({
        type = "flow",
        name = "cell_spacing_padding",
        direction = "horizontal",
      })
      right_cell.style.horizontally_stretchable = true
      right_cell.style.vertical_align = "center"
      add_slider_control(right_cell, {
        name = prefix .. "set_spacing_padding",
        tooltip = {"AD-GUI.settings-spacing-pad"},
        min = 0,
        max = 20,
        step = 1,
        value = active_form_set.spacing_padding,
        unit_key = "AD-GUI.unit-tiles",
        slider_min_width = 90,
        slider_max_width = 160,
        val_width = 56,
        tags = slider_tags,
      })
    end

    
    local preview_card = pane.add({
      type = "frame",
      name = "formation_preview_card",
      direction = "vertical",
      style = "inside_shallow_frame_with_padding",
    })
    preview_card.style.horizontally_stretchable = true
    preview_card.style.padding = 8
    preview_card.style.bottom_margin = 4

    local preview_hdr = preview_card.add({
      type = "flow",
      name = "formation_preview_hdr",
      direction = "horizontal",
    })
    preview_hdr.style.horizontally_stretchable = true
    preview_hdr.style.vertical_align = "center"
    preview_hdr.style.bottom_margin = 4

    preview_hdr.add({
      type = "label",
      caption = {"AD-GUI.formation-preview-title"},
      style = "bold_label",
    })

    local cam_frame = preview_card.add({
      type = "frame",
      name = "camera_inner_frame",
      style = "inside_deep_frame",
    })
    cam_frame.style.horizontally_stretchable = true
    cam_frame.style.padding = 0

    local surf = M.formation_preview and M.formation_preview.get_or_create_preview_surface and M.formation_preview.get_or_create_preview_surface()
    local cam = cam_frame.add({
      type = "camera",
      name = "AD_formation_preview_camera",
      position = { x = 0, y = 0 },
      surface_index = (surf and surf.valid) and surf.index or 1,
      zoom = 0.55,
    })
    cam.style.horizontally_stretchable = true
    cam.style.vertically_stretchable = false
    cam.style.minimal_width = 720
    cam.style.height = 360

    local main_gui = player.gui.screen[gui_names and gui_names.frames and gui_names.frames.main]
    local tabbed_pane = (pane and pane.valid and pane.parent)
                     or (main_gui and main_gui.valid and main_gui["inner-frame"] and main_gui["inner-frame"]["AD_vehicles_tabbed_pane"])
    local is_tab_3 = main_gui and main_gui.valid and main_gui.visible and tabbed_pane and tabbed_pane.valid and (tabbed_pane.selected_tab_index == 3)
    if is_tab_3 and M.formation_preview and M.formation_preview.update_preview_slots then
      M.formation_preview.update_preview_slots(player, mode, val, g_type)
    end
  end

  formation_tab.populate_formation_tab = populate_formation_tab
  M.formation_tab = formation_tab
end
