


local Matcher = {}

local function dist_sq(a, b)
  local dx = a.x - b.x
  local dy = a.y - b.y
  return dx * dx + dy * dy
end

function Matcher.optimize_2opt_uncrossing(departure_queue)
  if not (departure_queue and #departure_queue > 1) then
    return departure_queue
  end

  if AD_path and AD_path.master_2opt_uncross then
    departure_queue = AD_path.master_2opt_uncross(departure_queue, {
      get_pos = function(item)
        return item.sv and item.sv.vehicle and item.sv.vehicle.valid and item.sv.vehicle.position
      end,
      get_goal = function(item)
        return item.assigned_goal
      end,
      set_goal = function(item, new_goal)
        item.assigned_goal = new_goal
        if item.sv then
          item.sv.assigned_slot = new_goal
        end
      end,
      max_dist_sq = 2500,
      max_iter = 30
    })
  end

  
  for i = 1, #departure_queue do
    departure_queue[i].dep_idx = i
  end

  return departure_queue
end

function Matcher.assign_goals(selected_vehicles, valid_slots, target)
  if not (selected_vehicles and #selected_vehicles > 0 and valid_slots and #valid_slots > 0 and target) then
    return {}
  end

  local active_vehicles = {}
  for _, sv in ipairs(selected_vehicles) do
    if sv.vehicle and sv.vehicle.valid then
      table.insert(active_vehicles, sv)
    end
  end
  if #active_vehicles == 0 then return {} end
  selected_vehicles = active_vehicles

  
  local group_center_x, group_center_y = 0.0, 0.0
  local min_start_x, max_start_x = 999999, -999999
  local min_start_y, max_start_y = 999999, -999999

  local max_veh_size = 2.0
  local max_veh_buf = 1.5

  for _, sv in ipairs(selected_vehicles) do
    local pos = sv.vehicle.position
    group_center_x = group_center_x + pos.x
    group_center_y = group_center_y + pos.y
    if pos.x < min_start_x then min_start_x = pos.x end
    if pos.x > max_start_x then max_start_x = pos.x end
    if pos.y < min_start_y then min_start_y = pos.y end
    if pos.y > max_start_y then max_start_y = pos.y end
    if AD_vehicle and AD_vehicle.master_get_vehicle_metrics and sv.vehicle and sv.vehicle.valid then
      local m = AD_vehicle.master_get_vehicle_metrics(sv.vehicle)
      if m and m.size and m.size > max_veh_size then
        max_veh_size = m.size
        max_veh_buf = m.base_buf or max_veh_buf
      end
    end
  end

  local n_vehicles = #selected_vehicles
  group_center_x = group_center_x / n_vehicles
  group_center_y = group_center_y / n_vehicles

  local start_span_x = max_start_x - min_start_x
  local start_span_y = max_start_y - min_start_y
  local max_start_radius = math.max(3.0, math.sqrt((start_span_x / 2)^2 + (start_span_y / 2)^2))

  local start_center = { x = group_center_x, y = group_center_y }
  local dir_x = target.x - group_center_x
  local dir_y = target.y - group_center_y
  local dir_len = math.sqrt(dir_x * dir_x + dir_y * dir_y)
  local unit_dir_x = (dir_len > 0.1) and (dir_x / dir_len) or 1.0
  local unit_dir_y = (dir_len > 0.1) and (dir_y / dir_len) or 0.0

  local local_reformation_dist = 2.0 * max_veh_size + max_veh_buf
  local is_local_reformation = (dir_len <= local_reformation_dist)
  local departure_queue = {}

  if is_local_reformation then
    
    local available_slots = {}
    for _, vs in ipairs(valid_slots) do
      table.insert(available_slots, vs.slot)
    end

    local remaining_vehicles = {}
    for _, sv in ipairs(selected_vehicles) do
      table.insert(remaining_vehicles, sv)
    end

    local pair_k = 1
    while #remaining_vehicles > 0 and #available_slots > 0 do
      local best_v_idx, best_s_idx = 1, 1
      local min_d_sq = 99999999

      for vi, sv in ipairs(remaining_vehicles) do
        local vp = sv.vehicle.position
        for si, slot_pos in ipairs(available_slots) do
          local d_sq = (vp.x - slot_pos.x)^2 + (vp.y - slot_pos.y)^2
          if d_sq < min_d_sq then
            min_d_sq = d_sq
            best_v_idx = vi
            best_s_idx = si
          end
        end
      end

      local sv = table.remove(remaining_vehicles, best_v_idx)
      local assigned_slot = table.remove(available_slots, best_s_idx)
      sv.assigned_slot = assigned_slot
      table.insert(departure_queue, {
        sv = sv,
        assigned_goal = assigned_slot,
        dep_idx = pair_k,
        wave_idx = 1,
        wave_delay = 0
      })
      pair_k = pair_k + 1
    end

    departure_queue = Matcher.optimize_2opt_uncrossing(departure_queue)
    for k, item in ipairs(departure_queue) do
      item.dep_idx = k
      item.wave_idx = 1
      item.wave_delay = 0
    end
    return departure_queue
  else
    
    local sorted_slots = {}
    for _, vs in ipairs(valid_slots) do
      local s_proj = (vs.slot.x - target.x) * unit_dir_x + (vs.slot.y - target.y) * unit_dir_y
      table.insert(sorted_slots, {
        slot = vs.slot,
        proj = s_proj,
      })
    end
    table.sort(sorted_slots, function(a, b)
      return a.proj > b.proj
    end)

    local sorted_vehicles = {}
    for _, sv in ipairs(selected_vehicles) do
      local v_pos = sv.vehicle.position
      local v_proj = (v_pos.x - start_center.x) * unit_dir_x + (v_pos.y - start_center.y) * unit_dir_y
      table.insert(sorted_vehicles, {
        sv = sv,
        proj = v_proj
      })
    end
    table.sort(sorted_vehicles, function(a, b)
      return a.proj > b.proj
    end)

    local n_pairs = math.min(#sorted_vehicles, #sorted_slots)
    local min_wave_veh = 8
    local max_wave_veh = 100
    local count_ratio = math.max(0, math.min(1.0, (n_pairs - min_wave_veh) / (max_wave_veh - min_wave_veh)))
    local wave_step_ticks = math.floor(6 + count_ratio * 54 + 0.5) 
    if dir_len <= 25.0 then
      wave_step_ticks = math.max(6, math.floor(wave_step_ticks * 0.75 + 0.5))
    end
    local enable_waves = (n_pairs >= min_wave_veh and wave_step_ticks > 0)

    
    
    local layer_vehicles = {}
    local cur_wave = 1
    local cur_wave_count = 0
    local wave_ref_proj = sorted_vehicles[1] and sorted_vehicles[1].proj or 0
    local row_threshold = 2.5
    local max_per_wave = 5

    for k = 1, n_pairs do
      local sv_entry = sorted_vehicles[k]
      
      if cur_wave_count >= max_per_wave or (wave_ref_proj - sv_entry.proj) >= row_threshold then
        cur_wave = cur_wave + 1
        cur_wave_count = 0
        wave_ref_proj = sv_entry.proj
      end
      layer_vehicles[cur_wave] = layer_vehicles[cur_wave] or {}
      table.insert(layer_vehicles[cur_wave], sv_entry.sv)
      cur_wave_count = cur_wave_count + 1
    end
    local max_layer = cur_wave

    
    local slot_cursor = 1
    local overall_idx = 1

    for l_idx = 1, max_layer do
      local v_list = layer_vehicles[l_idx]
      if v_list and #v_list > 0 then
        local layer_pairs = {}
        for _, sv in ipairs(v_list) do
          if slot_cursor <= #sorted_slots then
            local assigned_slot = sorted_slots[slot_cursor].slot
            sv.assigned_slot = assigned_slot
            table.insert(layer_pairs, {
              sv = sv,
              assigned_goal = assigned_slot,
              wave_idx = l_idx,
              wave_delay = enable_waves and ((l_idx - 1) * wave_step_ticks) or 0
            })
            slot_cursor = slot_cursor + 1
          end
        end

        
        if #layer_pairs > 1 then
          layer_pairs = Matcher.optimize_2opt_uncrossing(layer_pairs)
        end

        for _, item in ipairs(layer_pairs) do
          item.dep_idx = overall_idx
          table.insert(departure_queue, item)
          overall_idx = overall_idx + 1
        end
      end
    end

    return departure_queue
  end
end

return Matcher
