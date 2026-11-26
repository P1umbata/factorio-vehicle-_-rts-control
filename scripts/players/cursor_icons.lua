


return function(common_player)

  
  common_player.clear_cursor_icons = function(p)
    if not p then return end
    mod.player_cursor_renders = mod.player_cursor_renders or {}
    local p_renders = mod.player_cursor_renders[p]
    if p_renders then
      if p_renders.items then
        for _, item in ipairs(p_renders.items) do
          if item.bg and item.bg.valid then
            item.bg.destroy()
          end
          if item.sprite and item.sprite.valid then
            item.sprite.destroy()
          end
          if item.text and item.text.valid then
            item.text.destroy()
          end
        end
      end
      mod.player_cursor_renders[p] = nil
    end
  end

  
  common_player.purge_all_cursor_renderings = function()
    if mod.player_cursor_renders then
      for p, _ in pairs(mod.player_cursor_renders) do
        common_player.clear_cursor_icons(p)
      end
    end
    mod.player_cursor_renders = {}

    if rendering and rendering.get_all_objects then
      local all_objs = rendering.get_all_objects(script.mod_name)
      if all_objs then
        for _, obj in pairs(all_objs) do
          if obj and obj.valid then
            local is_cursor = false
            pcall(function()
              local tgt = obj.target
              if tgt and type(tgt) == "table" and tgt.type == "cursor" then
                is_cursor = true
              end
            end)
            if is_cursor then
              pcall(function() obj.destroy() end)
            end
          end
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

      local bg_obj = nil
      if check_sprite_valid(BG_SPRITE) then
        bg_obj = rendering.draw_sprite{
          sprite = BG_SPRITE,
          target = {
            type = "cursor",
            player = player,
            offset = { off_x, off_y }
          },
          surface = player.surface,
          players = { player },
          render_layer = "cursor",
          tint = BG_TINT,
          x_scale = cur_bg_scale,
          y_scale = cur_bg_scale,
        }
      end

      local spr_obj = nil
      if spr_path then
        spr_obj = rendering.draw_sprite{
          sprite = spr_path,
          target = {
            type = "cursor",
            player = player,
            offset = { off_x, off_y }
          },
          surface = player.surface,
          players = { player },
          render_layer = "cursor",
          x_scale = cur_scale,
          y_scale = cur_scale,
        }
      end

      local txt_off_x = (BASE_OFF_X + (i - 1) * SPACING_X + TXT_REL_X) / z
      local txt_off_y = (BASE_OFF_Y + TXT_REL_Y) / z
      local txt_obj = rendering.draw_text{
        text = tostring(grp.count),
        surface = player.surface,
        target = {
          type = "cursor",
          player = player,
          offset = { txt_off_x, txt_off_y }
        },
        color = { r = 1.0, g = 1.0, b = 1.0 },
        scale = TXT_SCALE / z,
        players = { player },
        alignment = "right",
        vertical_alignment = "bottom",
        render_layer = "cursor",
      }

      table.insert(items, {
        bg = bg_obj,
        sprite = spr_obj,
        text = txt_obj,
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
      if not it or it.count ~= grp.count then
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

      if item.bg and item.bg.valid then
        item.bg.x_scale = cur_bg_scale
        item.bg.y_scale = cur_bg_scale
        item.bg.target = {
          type = "cursor",
          player = player,
          offset = { off_x, off_y }
        }
      end

      if item.sprite and item.sprite.valid then
        item.sprite.x_scale = cur_scale
        item.sprite.y_scale = cur_scale
        item.sprite.target = {
          type = "cursor",
          player = player,
          offset = { off_x, off_y }
        }
      end

      if item.text and item.text.valid then
        local txt_off_x = (BASE_OFF_X + (i - 1) * SPACING_X + TXT_REL_X) / cur_zoom
        local txt_off_y = (BASE_OFF_Y + TXT_REL_Y) / cur_zoom
        item.text.scale = TXT_SCALE / cur_zoom
        item.text.target = {
          type = "cursor",
          player = player,
          offset = { txt_off_x, txt_off_y }
        }
      end
    end
  end

end
