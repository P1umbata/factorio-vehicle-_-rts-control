




return function(common_player)
  
  local function get_slot_item_name(slot_filter)
    if not slot_filter then return nil end
    if type(slot_filter) == "string" then return slot_filter end
    if type(slot_filter) == "table" or type(slot_filter) == "userdata" then
      if slot_filter.filter then
        local f = slot_filter.filter
        if type(f) == "string" then
          return f
        elseif (type(f) == "table" or type(f) == "userdata") and f.name then
          local fn = f.name
          if type(fn) == "string" then return fn end
          if type(fn) == "table" and fn.name then return fn.name end
        end
      end
      if slot_filter.name then
        local n = slot_filter.name
        if type(n) == "string" then return n end
        if type(n) == "table" and n.name then return n.name end
      end
    end
    return nil
  end

  
  common_player.sync_quickbar_squads = function(player)
    if not (player and player.valid) then return end
    local p = player.index

    mod.player_data = mod.player_data or {}
    mod.player_data[p] = mod.player_data[p] or {}
    local p_data = mod.player_data[p]

    if p_data.updating_quickbar then return end

    local used_numbers = {}
    local unassigned_slots = {}
    local scan_succeeded = false

    for page = 1, 10 do
      for slot = 1, 10 do
        local ok, slot_filter = pcall(function() return player.get_quick_bar_slot(page, slot) end)
        if ok then
          scan_succeeded = true
          if slot_filter then
            local item_name = get_slot_item_name(slot_filter)
            if item_name == AD.remote_control_name then
              table.insert(unassigned_slots, { page = page, slot = slot })
            elseif item_name then
              local num = AD.get_remote_control_number(item_name)
              if num then
                used_numbers[num] = true
              end
            end
          end
        end
      end
    end

    if #unassigned_slots > 0 then
      for _, slot_info in ipairs(unassigned_slots) do
        local target_num = nil
        for n = 1, 9 do
          if not used_numbers[n] then
            target_num = n
            break
          end
        end

        if target_num then
          used_numbers[target_num] = true
          p_data.updating_quickbar = true
          local new_name = AD.remote_control_name .. "-" .. target_num
          local set_ok = pcall(function() return player.set_quick_bar_slot(slot_info.page, slot_info.slot, new_name) end)
          if not set_ok then
            set_ok = pcall(function() return player.set_quick_bar_slot(slot_info.page, slot_info.slot, { name = new_name }) end)
          end
          if not set_ok then
            pcall(function() return player.set_quick_bar_slot(slot_info.page, slot_info.slot, { type = "filter", filter = { name = new_name } }) end)
          end
          p_data.updating_quickbar = nil

          
          p_data.squads = p_data.squads or {}
          if not p_data.squads[target_num] or not next(p_data.squads[target_num]) then
            p_data.squads[target_num] = {}

            
            if p_data.last_selected_units and next(p_data.last_selected_units) then
              for u_id, vehicle in pairs(p_data.last_selected_units) do
                if vehicle and vehicle.valid and AD_vehicle.has_fuel(vehicle) then
                  p_data.squads[target_num][u_id] = vehicle
                end
              end
            end

            
            if not next(p_data.squads[target_num]) and mod.vehicles then
              for u_id, v_data in pairs(mod.vehicles) do
                if v_data and v_data.selected then
                  local owner = AD_vehicle.vehicle_owner(v_data)
                  if (owner == player or v_data.owner == p) and v_data.entity and v_data.entity.valid and AD_vehicle.has_fuel(v_data.entity) then
                    p_data.squads[target_num][u_id] = v_data.entity
                  end
                end
              end
            end
          end

          
          local c_stack = player.cursor_stack
          if c_stack and c_stack.valid_for_read and c_stack.name == AD.remote_control_name then
            c_stack.set_stack({ name = new_name, count = 1 })
          elseif player.cursor_ghost then
            local gname = player.cursor_ghost.name
            if type(gname) == "table" then gname = gname.name end
            if gname == AD.remote_control_name then
              player.cursor_ghost = new_name
            end
          end
        else
          player.create_local_flying_text{
            position = player.position,
            text = {"AUTODRIVE-messages.max-squads-reached"},
            color = {r = 1, g = 0.5, b = 0}
          }
        end
      end
    end

    
    if scan_succeeded and p_data.squads and next(p_data.squads) then
      local held_num = nil
      local c_stack = player.cursor_stack
      if c_stack and c_stack.valid_for_read then
        held_num = AD.get_remote_control_number(c_stack.name)
      elseif player.cursor_ghost then
        local gname = player.cursor_ghost.name
        if type(gname) == "table" then gname = gname.name end
        held_num = AD.get_remote_control_number(gname)
      end

      for num, _ in pairs(p_data.squads) do
        if not used_numbers[num] and held_num ~= num then
          p_data.squads[num] = nil
        end
      end
    end
  end

  
  
  
  common_player.on_player_set_quick_bar_slot = function(event)
    local player = AD.ascertain_player(event.player_index)
    if not (player and player.valid) then return end
    common_player.sync_quickbar_squads(player)
  end
end
