


return function(common_player)

  local MODES = {"game", "chart"}

  local function destroy_render_obj(obj)
    if obj and obj.valid then
      pcall(function() obj.destroy() end)
    end
  end

  
  local function is_cursor_render_object(obj)
    if not (obj and obj.valid) then return false end

    local ok_tgt, tgt = pcall(function() return obj.target end)
    if ok_tgt and tgt then
      if type(tgt) ~= "table" then
        
        return false
      end
      if tgt.type == "cursor" or tgt.player ~= nil then
        return true
      end
      if tgt.entity ~= nil or tgt.position ~= nil or tgt.x ~= nil then
        return false
      end
    end

    local ok_type, r_type = pcall(function() return obj.type end)
    if not ok_type then return false end

    if r_type == "sprite" then
      
      return true
    end

    if r_type == "text" then
      
      local ok_txt, is_cursor_txt = pcall(function()
        return obj.draw_on_ground == false and obj.alignment == "right" and obj.scale_with_zoom == true
      end)
      if ok_txt and is_cursor_txt then
        return true
      end
    end

    return false
  end

  local function collect_tracked_cursor_ids()
    local tracked = {}
    if not mod.player_cursor_renders then return tracked end

    local function mark_obj(obj)
      if obj and obj.valid then
        local ok_id, rid = pcall(function() return obj.id end)
        if ok_id and rid then
          tracked[rid] = true
        end
      end
    end

    for _, p_renders in pairs(mod.player_cursor_renders) do
      if p_renders and p_renders.items then
        for _, item in ipairs(p_renders.items) do
          for _, mode in ipairs(MODES) do
            if item.bgs then mark_obj(item.bgs[mode]) end
            if item.sprites then mark_obj(item.sprites[mode]) end
            if item.texts then mark_obj(item.texts[mode]) end
          end
          mark_obj(item.bg)
          mark_obj(item.sprite)
          mark_obj(item.text)
        end
      end
    end
    return tracked
  end

  local function is_object_for_target_player(obj, target_p)
    if not target_p then return true end

    local ok_tgt, tgt = pcall(function() return obj.target end)
    if ok_tgt and type(tgt) == "table" and tgt.player then
      local tp = tgt.player
      local tp_idx = (type(tp) == "number" and tp) or (type(tp) == "userdata" and tp.valid and tp.index)
      if tp_idx then
        return tp_idx == target_p
      end
    end

    local ok_pls, pls = pcall(function() return obj.players end)
    if ok_pls and type(pls) == "table" then
      local any_valid = false
      for _, pl in pairs(pls) do
        local p_idx = (type(pl) == "number" and pl) or (pl and pl.valid and pl.index)
        if p_idx then
          any_valid = true
          if p_idx == target_p then
            return true
          end
        end
      end
      if any_valid then
        return false
      end
    end

    return true
  end

  local function sweep_cursor_renderings(include_tracked, target_p)
    if not (rendering and rendering.get_all_objects) then return end
    local all_objs = rendering.get_all_objects(script.mod_name)
    if not all_objs then return end

    local tracked = include_tracked and AD.EMPTY_TAB or collect_tracked_cursor_ids()
    for _, obj in pairs(all_objs) do
      if obj and obj.valid and is_cursor_render_object(obj) then
        local ok_id, rid = pcall(function() return obj.id end)
        if include_tracked or not (ok_id and rid and tracked[rid]) then
          if is_object_for_target_player(obj, target_p) then
            destroy_render_obj(obj)
          end
        end
      end
    end
  end

  
  common_player.clear_cursor_icons = function(p)
    if not p then return end
    mod.player_cursor_renders = mod.player_cursor_renders or {}
    local p_renders = mod.player_cursor_renders[p]
    if p_renders then
      if p_renders.items then
        for _, item in ipairs(p_renders.items) do
          for _, mode in ipairs(MODES) do
            if item.bgs then destroy_render_obj(item.bgs[mode]) end
            if item.sprites then destroy_render_obj(item.sprites[mode]) end
            if item.texts then destroy_render_obj(item.texts[mode]) end
          end
          destroy_render_obj(item.bg)
          destroy_render_obj(item.sprite)
          destroy_render_obj(item.text)
        end
      end
      mod.player_cursor_renders[p] = nil
    end
  end

  
  common_player.sweep_orphan_cursor_renderings = function(target_p)
    sweep_cursor_renderings(false, target_p)
  end

  
  common_player.purge_all_cursor_renderings = function()
    if mod.player_cursor_renders then
      for p, _ in pairs(mod.player_cursor_renders) do
        common_player.clear_cursor_icons(p)
      end
    end
    mod.player_cursor_renders = {}

    sweep_cursor_renderings(true, nil)

    if game and game.connected_players and common_player.has_remote_control and common_player.update_cursor_icons then
      for _, player in pairs(game.connected_players) do
        if player and player.valid and common_player.has_remote_control(player) then
          common_player.update_cursor_icons(player.index)
        end
      end
    end
  end

  
  local function get_selected_vehicle_counts(p)
    local p_data = mod.player_data and mod.player_data[p]
    local selected_map = p_data and p_data.last_selected_units
    if not selected_map then return nil end

    local counts = {}
    local order = {}
    for unit_number, vehicle in pairs(selected_map) do
      if vehicle and vehicle.valid then
        local v_name = vehicle.name
        if not counts[v_name] then
          counts[v_name] = 0
          table.insert(order, v_name)
        end
        counts[v_name] = counts[v_name] + 1
      end
    end

    if #order == 0 then return nil end
    local result = {}
    for _, v_name in ipairs(order) do
      table.insert(result, { name = v_name, count = counts[v_name] })
    end
    return result
  end

  local sprite_path_cache = {}

  local function check_sprite_valid(path)
    return helpers and helpers.is_valid_sprite_path and helpers.is_valid_sprite_path(path)
  end

  
  local function get_sprite_path(entity_name)
    if not entity_name then return nil end
    if sprite_path_cache[entity_name] ~= nil then
      return sprite_path_cache[entity_name] or nil
    end

    local found_path = nil

    
    if check_sprite_valid("item/" .. entity_name) then
      found_path = "item/" .. entity_name
    elseif check_sprite_valid("item." .. entity_name) then
      found_path = "item." .. entity_name
    
    elseif check_sprite_valid("entity/" .. entity_name) then
      found_path = "entity/" .. entity_name
    elseif check_sprite_valid("entity." .. entity_name) then
      found_path = "entity." .. entity_name
    end

    
    if not found_path then
      local proto = prototypes and prototypes.entity and prototypes.entity[entity_name]
      local items = proto and proto.items_to_place_this
      if items then
        for _, it in ipairs(items) do
          local item_name = (type(it) == "table" and it.name) or (type(it) == "string" and it)
          if item_name then
            if check_sprite_valid("item/" .. item_name) then
              found_path = "item/" .. item_name
              break
            elseif check_sprite_valid("item." .. item_name) then
              found_path = "item." .. item_name
              break
            end
          end
        end
      end
    end

    
    if not found_path then
      if check_sprite_valid("utility/questionmark") then
        found_path = "utility/questionmark"
      end
    end

    sprite_path_cache[entity_name] = found_path or false
    return found_path
  end

  local BG_SPRITE  = "utility/slot"
  local BG_TINT    = { r = 0.65, g = 0.65, b = 0.65, a = 0.50 }
  
  local BASE_SCALE = 0.70
  local BG_SCALE   = 0.35
  local BASE_OFF_X = 1.35
  local BASE_OFF_Y = 1.15
  local SPACING_X  = 0.90
  local TXT_REL_X  = 0.34
  local TXT_REL_Y  = 0.34
  local TXT_SCALE  = 0.75

  
  common_player.has_remote_control = function(player)
    if not (player and player.valid) then return false end
    if player.cursor_stack and player.cursor_stack.valid_for_read and AD.is_remote_control(player.cursor_stack.name) then
      return true
    elseif player.cursor_ghost then
      local gname = player.cursor_ghost.name
      if type(gname) == "table" then gname = gname.name end
      if AD.is_remote_control(gname) then
        return true
      end
    end
    return false
  end

  
  common_player.update_cursor_icons = function(p)
    local player = AD.ascertain_player(p)
    if not (player and player.valid) then
      common_player.clear_cursor_icons(p)
      return
    end

    local p_data = mod.player_data and mod.player_data[p]
    if p_data and p_data.is_selecting_area then
      common_player.clear_cursor_icons(p)
      return
    end

    
    if not common_player.has_remote_control(player) then
      common_player.clear_cursor_icons(p)
      return
    end

    local groups = get_selected_vehicle_counts(p)
    if not (groups and #groups > 0) then
      common_player.clear_cursor_icons(p)
      return
    end

    
    common_player.clear_cursor_icons(p)

    local z = player.zoom or 1.0
    if z <= 0.01 then z = 1.0 end

    local cur_scale = BASE_SCALE / z
    local cur_bg_scale = BG_SCALE / z
    local items = {}

    for i, grp in ipairs(groups) do
      local spr_path = get_sprite_path(grp.name)
      local off_x = (BASE_OFF_X + (i - 1) * SPACING_X) / z
      local off_y = BASE_OFF_Y / z
      local tgt = {
        type = "cursor",
        player = player,
        offset = { off_x, off_y }
      }
      local txt_off_x = (BASE_OFF_X + (i - 1) * SPACING_X + TXT_REL_X) / z
      local txt_off_y = (BASE_OFF_Y + TXT_REL_Y) / z
      local txt_tgt = {
        type = "cursor",
        player = player,
        offset = { txt_off_x, txt_off_y }
      }

      local bgs = {}
      local sprites = {}
      local texts = {}

      for _, mode in ipairs(MODES) do
        if check_sprite_valid(BG_SPRITE) then
          bgs[mode] = rendering.draw_sprite{
            sprite = BG_SPRITE,
            target = tgt,
            surface = player.surface,
            players = { player },
            render_layer = "higher-object-above",
            render_mode = mode,
            tint = BG_TINT,
            x_scale = cur_bg_scale,
            y_scale = cur_bg_scale,
          }
        end

        if spr_path then
          sprites[mode] = rendering.draw_sprite{
            sprite = spr_path,
            target = tgt,
            surface = player.surface,
            players = { player },
            render_layer = "higher-object-above",
            render_mode = mode,
            x_scale = cur_scale,
            y_scale = cur_scale,
          }
        end

        local txt_obj = rendering.draw_text{
          text = tostring(grp.count),
          surface = player.surface,
          target = txt_tgt,
          color = { r = 1.0, g = 1.0, b = 1.0 },
          scale = TXT_SCALE,
          scale_with_zoom = true,
          players = { player },
          alignment = "right",
          vertical_alignment = "bottom",
          draw_on_ground = false,
          render_mode = mode,
        }
        if txt_obj and txt_obj.valid then
          txt_obj.bring_to_front()
        end
        texts[mode] = txt_obj
      end

      table.insert(items, {
        bgs = bgs,
        sprites = sprites,
        texts = texts,
        base_index = i,
        count = grp.count,
      })
    end

    mod.player_cursor_renders = mod.player_cursor_renders or {}
    mod.player_cursor_renders[p] = {
      items = items,
      last_zoom = z,
      surface = player.surface,
    }
  end

  
  common_player.tick_cursor_icons = function(p)
    local p_renders = mod.player_cursor_renders and mod.player_cursor_renders[p]
    if not p_renders then return end

    local player = AD.ascertain_player(p)
    if not (player and player.valid) then
      common_player.clear_cursor_icons(p)
      return
    end

    if not common_player.has_remote_control(player) then
      common_player.clear_cursor_icons(p)
      return
    end

    local groups = get_selected_vehicle_counts(p)
    if not (groups and #groups > 0) then
      common_player.clear_cursor_icons(p)
      return
    end

    local p_data = mod.player_data and mod.player_data[p]
    if p_data and p_data.is_selecting_area then
      common_player.clear_cursor_icons(p)
      return
    end

    if not p_renders.items or #groups ~= #p_renders.items then
      common_player.update_cursor_icons(p)
      return
    end

    for idx, grp in ipairs(groups) do
      local it = p_renders.items[idx]
      if not it or not it.bgs or it.count ~= grp.count then
        common_player.update_cursor_icons(p)
        return
      end
    end

    if p_renders.surface and player.surface ~= p_renders.surface then
      common_player.update_cursor_icons(p)
      return
    end

    local cur_zoom = player.zoom or 1.0
    if cur_zoom <= 0.01 then cur_zoom = 1.0 end

    if math.abs(cur_zoom - (p_renders.last_zoom or 1.0)) < 0.005 then
      return
    end

    p_renders.last_zoom = cur_zoom

    local cur_scale = BASE_SCALE / cur_zoom
    local cur_bg_scale = BG_SCALE / cur_zoom

    for _, item in ipairs(p_renders.items or {}) do
      local i = item.base_index or 1
      local off_x = (BASE_OFF_X + (i - 1) * SPACING_X) / cur_zoom
      local off_y = BASE_OFF_Y / cur_zoom
      local tgt = {
        type = "cursor",
        player = player,
        offset = { off_x, off_y }
      }
      local txt_off_x = (BASE_OFF_X + (i - 1) * SPACING_X + TXT_REL_X) / cur_zoom
      local txt_off_y = (BASE_OFF_Y + TXT_REL_Y) / cur_zoom
      local txt_tgt = {
        type = "cursor",
        player = player,
        offset = { txt_off_x, txt_off_y }
      }

      for _, mode in ipairs(MODES) do
        local bg = item.bgs and item.bgs[mode]
        if bg and bg.valid then
          bg.x_scale = cur_bg_scale
          bg.y_scale = cur_bg_scale
          bg.target = tgt
        end

        local spr = item.sprites and item.sprites[mode]
        if spr and spr.valid then
          spr.x_scale = cur_scale
          spr.y_scale = cur_scale
          spr.target = tgt
        end

        local txt = item.texts and item.texts[mode]
        if txt and txt.valid then
          txt.scale = TXT_SCALE
          txt.target = txt_tgt
          txt.bring_to_front()
        end
      end
    end
  end

end
