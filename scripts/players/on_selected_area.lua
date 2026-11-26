return function(common_player)
  
  common_player.on_player_selected_area = function(event)
    AD.entered_function({event})

    
    AD.writeDebugNewBlock("Checking selection tool!")
    if not event.item or (event.item ~= AD.remote_control_name and not string.find(event.item, "autodrive")) then
      AD.entered_function(AD.EMPTY_TAB, "leave", AD.argprint(event.item).." is not our remote")
      return
    end

    local p = event.player_index
    local player = AD.ascertain_player(p)
    local p_data = player and player.valid and mod.player_data[p]

    
    AD.writeDebugNewBlock("Has %s been suspended?", {AD.argprint(player)})
    if p_data and p_data.suspended then
      local in_cursor = player.cursor_stack
      if in_cursor.valid_for_read and AD.is_remote_control(in_cursor.name) then
        in_cursor.clear()
      end
      AD.output(player, {"AUTODRIVE-misc.player_suspended"})
      AD.entered_function(AD.EMPTY_TAB, "leave", "player has been suspended from game")
      return
    end

    
    local f_data = player and player.valid and mod.force_data and mod.force_data[player.force.name]
    local is_unlocked = (f_data and f_data.enable_selectiontool)
    if not is_unlocked and player and player.valid then
      local tech = player.force.technologies["autodriving"] or player.force.technologies["nullius-autodriving"]
      if tech and tech.researched then
        if f_data then f_data.enable_selectiontool = true end
        is_unlocked = true
      end
    end

    if not is_unlocked then
      AD.entered_function(AD.EMPTY_TAB, "leave", "unlock tech not yet researched by force")
      return
    end

    
    if event.area and player and player.valid and AD_path and AD_path.find_patrol_waypoint_near_player then
      local cx = (event.area.left_top.x + event.area.right_bottom.x) * 0.5
      local cy = (event.area.left_top.y + event.area.right_bottom.y) * 0.5
      local is_click = math.abs(event.area.right_bottom.x - event.area.left_top.x) < 2.5 and math.abs(event.area.right_bottom.y - event.area.left_top.y) < 2.5
      if is_click then
        local near_wpt, surf, force = AD_path.find_patrol_waypoint_near_player(player, { x = cx, y = cy }, 2.5)
        if near_wpt and AD_path.increment_waypoint_wait then
          AD_path.increment_waypoint_wait(near_wpt, surf, force, player)
          AD.entered_function("leave")
          return
        end
      end
    end

    
    common_player.clear_player_selection(event.player_index)
    if mod.player_data and mod.player_data[p] then
      mod.player_data[p].last_selected_units = nil
    end

    local vehicles = {}
    local radio, channel

    for e, entity in ipairs(event.entities or AD.EMPTY_TAB) do
      if entity.name == AD.shortwave_radio_name then
        radio = entity
        channel = SHORTWAVE and AD.remote_call(AD.shortwave_interface_name, 'get_channel', radio)
      elseif AD_vehicle.is_autodrive_vehicle(entity) then
        if not AD_vehicle.has_fuel(entity) then
          local state_e = mod.vehicles[entity.unit_number]
          if state_e then
            AD_vehicle.remove_vehicle(state_e)
          end
          if player and player.valid then
            player.create_local_flying_text{
              position = entity.position,
              text = {"AUTODRIVE-messages.no-fuel"},
              color = {r = 1, g = 0.25, b = 0.25}
            }
          end
        else
          vehicles[#vehicles+1] = entity
        end
      end
    end

    
    if #vehicles == 0 and event.area and event.surface and event.surface.valid then
      local search_area = {
        left_top = {x = event.area.left_top.x - 1.0, y = event.area.left_top.y - 1.0},
        right_bottom = {x = event.area.right_bottom.x + 1.0, y = event.area.right_bottom.y + 1.0}
      }
      local nearby = event.surface.find_entities_filtered{
        area = search_area,
        type = {"car", "spider-vehicle"},
        force = player.force,
      }
      for _, ent in ipairs(nearby) do
        if AD_vehicle.is_autodrive_vehicle(ent) then
          if not AD_vehicle.has_fuel(ent) then
            local state_e = mod.vehicles[ent.unit_number]
            if state_e then AD_vehicle.remove_vehicle(state_e) end
            if player and player.valid then
              player.create_local_flying_text{
                position = ent.position,
                text = {"AUTODRIVE-messages.no-fuel"},
                color = {r = 1, g = 0.25, b = 0.25}
              }
            end
          else
            vehicles[#vehicles+1] = ent
          end
        end
      end
    end

    if next(vehicles) then
      common_player.select_vehicles(event.player_index, vehicles, channel)
    end

    
    local squad_num = AD.get_remote_control_number(event.item)
    if squad_num and player and player.valid and mod.player_data and mod.player_data[p] then
      local squad = mod.player_data[p].squads and mod.player_data[p].squads[squad_num]
      local is_same = false
      if squad and next(squad) and #vehicles == table_size(squad) then
        is_same = true
        for _, v in ipairs(vehicles) do
          if not squad[v.unit_number] then
            is_same = false
            break
          end
        end
      end

      if not is_same then
        local c_stack = player.cursor_stack
        if c_stack and c_stack.valid_for_read and AD.is_remote_control(c_stack.name) then
          c_stack.set_stack({ name = AD.remote_control_name, count = 1 })
        elseif player.cursor_ghost then
          local gname = player.cursor_ghost.name
          if type(gname) == "table" then gname = gname.name end
          if AD.is_remote_control(gname) then
            player.cursor_ghost = AD.remote_control_name
          end
        end
      end
    end

    AD.entered_function("leave")
  end
end
