


return function(convoy)

  local function dist_sq(p1, p2)
    local dx = p1.x - p2.x
    local dy = p1.y - p2.y
    return dx * dx + dy * dy
  end

  local function dist(p1, p2)
    return math.sqrt(dist_sq(p1, p2))
  end

  local function request_exit_detour_path(v_entity, v_state, throat_out, final_slot, convoy_id, bounding_box)
    if not (v_entity and v_entity.valid and throat_out and final_slot) then return end

    local surface = v_entity.surface
    local bbox = bounding_box or (AD_path.master_get_expanded_bounding_box and AD_path.master_get_expanded_bounding_box(v_entity, v_state))
                 or { left_top = {-1.5, -1.5}, right_bottom = {1.5, 1.5} }
    local ctx = AD_path and AD_path.get_pathing_context and AD_path.get_pathing_context(v_state, bbox)
    local mask = (ctx and ctx.collision_mask)
              or (AD_path and AD_path.master_get_collision_mask and AD_path.master_get_collision_mask(v_entity, ctx and ctx.mtype))
              or (v_entity.prototype and v_entity.prototype.collision_mask)

    local path_args = {
      bounding_box        = bbox,
      collision_mask      = mask,
      start               = throat_out,
      goal                = final_slot,
      force               = v_entity.force,
      radius              = 1.5,
      can_open_gates      = true,
      entity_to_ignore    = v_entity,
      pathfind_flags      = AD_path and AD_path.master_get_pathfind_flags and AD_path.master_get_pathfind_flags(v_entity),
    }

    local extra = {
      convoy_id = convoy_id,
      vehicle_id = v_entity.unit_number,
      throat_out = throat_out,
      final_slot = final_slot,
    }

    if AD_path and AD_path.enqueue_engine_request then
      AD_path.enqueue_engine_request(v_state, ctx or { vehicle = v_entity, surface = surface, goal = final_slot }, path_args, "convoy_exit", extra)
    else
      local req_id = surface.request_path(path_args)
      if req_id then
        mod.convoy_exit_requests = mod.convoy_exit_requests or {}
        mod.convoy_exit_requests[req_id] = extra
        AD.writeDebug("Requested Convoy Exit Detour Path %s (req_id=%s) for vehicle #%s from Throat B1 {%s, %s} to Slot {%s, %s}!",
                      {convoy_id, req_id, v_entity.unit_number, throat_out.x, throat_out.y, final_slot.x, final_slot.y})
      end
    end
  end

  local function build_safe_exit_subpath(throat_out, final_slot, compacted_scout, b1_idx, num_pts, v_entity, v_state, convoy_id)
    local subpath = {}

    local bbox, rocks, trees
    if AD_vehicle and AD_vehicle.master_get_vehicle_buffer then
      local _, exp_box, _, _, auto_rocks, auto_trees = AD_vehicle.master_get_vehicle_buffer(v_entity, v_state)
      bbox = exp_box
      rocks = auto_rocks
      trees = auto_trees
    end

    local direct_test = { { position = throat_out }, { position = final_slot } }
    local is_direct_clear = AD_path and AD_path.master_validate_direct_path and AD_path.master_validate_direct_path(direct_test, v_entity, v_state, bbox, rocks, trees)

    if is_direct_clear then
      table.insert(subpath, { position = { x = final_slot.x, y = final_slot.y } })
      return subpath
    end

    if b1_idx and num_pts and compacted_scout[b1_idx] and dist_sq(throat_out, compacted_scout[b1_idx].position) < 4.0 then
      for idx = b1_idx + 1, num_pts do
        local candidate = {}
        for k = b1_idx + 1, idx do
          if compacted_scout[k] and compacted_scout[k].position then
            table.insert(candidate, { position = { x = compacted_scout[k].position.x, y = compacted_scout[k].position.y } })
          end
        end
        table.insert(candidate, { position = { x = final_slot.x, y = final_slot.y } })

        if AD_path and AD_path.master_validate_direct_path and AD_path.master_validate_direct_path(candidate, v_entity, v_state, bbox, rocks, trees) then
          return candidate
        end
      end
    end

    if convoy_id and v_entity and v_entity.valid then
      request_exit_detour_path(v_entity, v_state, throat_out, final_slot, convoy_id, bbox)
    end

    table.insert(subpath, { position = { x = final_slot.x, y = final_slot.y } })
    return subpath
  end
  convoy.build_safe_exit_subpath = build_safe_exit_subpath

  local function precalculate_exit_path(convoy_data, v_state, v_entity)
    if not (convoy_data and v_state and v_entity and v_entity.valid) then return end
    if convoy_data.is_patrol then return end

    convoy_data.cached_exit_paths = convoy_data.cached_exit_paths or {}
    local v_id = v_state.id
    if convoy_data.cached_exit_paths[v_id] then return end

    local throat_out = convoy_data.throat_out or convoy_data.target
    if not throat_out then return end

    local idx = v_state.convoy_index or 1
    local dest_slots = convoy_data.destination_slots
    local final_slot = (dest_slots and dest_slots[idx]) or v_state.convoy_slot or convoy_data.target
    v_state.convoy_slot = final_slot

    local compacted = convoy_data.compacted_scout
    local b1_idx = convoy_data.b1_idx
    local num_pts = compacted and #compacted or 0

    local subpath = build_safe_exit_subpath(throat_out, final_slot, compacted, b1_idx, num_pts, v_entity, v_state, convoy_data.id)
    if subpath and #subpath > 0 then
      convoy_data.cached_exit_paths[v_id] = subpath
    end
  end
  convoy.precalculate_exit_path = precalculate_exit_path

  local function calculate_vehicle_merge_idx(v_state, v_entity, convoy_data, is_leader, skip_raycast)
    if not (v_state and v_entity and v_entity.valid and convoy_data and convoy_data.throat_in) then
      return 1, convoy_data and convoy_data.throat_in, nil
    end
    if is_leader or (v_state.convoy_index == 1) then
      return 1, convoy_data.throat_in, nil
    end

    local master = convoy_data.master_path or {}
    local p1 = (master[1] and master[1].position) or convoy_data.throat_in

    local dir_x, dir_y = 0, 0
    for j = 2, #master do
      local dx = master[j].position.x - p1.x
      local dy = master[j].position.y - p1.y
      local d = math.sqrt(dx * dx + dy * dy)
      if d >= 4.0 then
        dir_x = dx / d
        dir_y = dy / d
        break
      end
    end
    if dir_x == 0 and dir_y == 0 and #master > 1 then
      local dx = master[#master].position.x - p1.x
      local dy = master[#master].position.y - p1.y
      local d = math.sqrt(dx * dx + dy * dy)
      if d > 0.001 then
        dir_x = dx / d
        dir_y = dy / d
      end
    end

    local veh_proj = (v_entity.position.x - p1.x) * dir_x + (v_entity.position.y - p1.y) * dir_y
    local candidates = {}
    local max_search = math.min(#master, 5)
    for k = 1, max_search do
      local pt = master[k].position
      if pt then
        table.insert(candidates, {
          idx = k,
          pos = pt,
          d_sq = dist_sq(v_entity.position, pt),
        })
      end
    end

    if #candidates == 0 then
      return 1, convoy_data.throat_in, nil
    end

    if skip_raycast then
      local best_cand = candidates[1] or { idx = 1, pos = convoy_data.throat_in }
      return best_cand.idx, best_cand.pos, nil
    end

    local bbox, rocks, trees
    if AD_vehicle and AD_vehicle.master_get_vehicle_buffer then
      local _, exp_box, _, _, auto_rocks, auto_trees = AD_vehicle.master_get_vehicle_buffer(v_entity, v_state)
      bbox = exp_box
      rocks = auto_rocks
      trees = auto_trees
    end

    
    local closest_k = 1
    local min_d = candidates[1].d_sq
    for k = 2, #candidates do
      if candidates[k].d_sq < min_d then
        min_d = candidates[k].d_sq
        closest_k = k
      end
    end

    
    if closest_k > 2 and AD_path and AD_path.master_validate_direct_path then
      local cand = candidates[closest_k]
      local direct_test = {
        { position = { x = v_entity.position.x, y = v_entity.position.y } },
        { position = { x = cand.pos.x, y = cand.pos.y } }
      }
      if AD_path.master_validate_direct_path(direct_test, v_entity, v_state, bbox, rocks, trees) then
        return cand.idx, cand.pos, direct_test
      end
    end

    
    if #candidates >= 2 and AD_path and AD_path.master_validate_direct_path then
      local cand2 = candidates[2]
      local direct_test2 = {
        { position = { x = v_entity.position.x, y = v_entity.position.y } },
        { position = { x = cand2.pos.x, y = cand2.pos.y } }
      }
      if AD_path.master_validate_direct_path(direct_test2, v_entity, v_state, bbox, rocks, trees) then
        return cand2.idx, cand2.pos, direct_test2
      end
    end

    
    local cand1 = candidates[1]
    local direct_test1 = {
      { position = { x = v_entity.position.x, y = v_entity.position.y } },
      { position = { x = cand1.pos.x, y = cand1.pos.y } }
    }
    if AD_path and AD_path.master_validate_direct_path and AD_path.master_validate_direct_path(
      direct_test1, v_entity, v_state, bbox, rocks, trees
    ) then
      return cand1.idx, cand1.pos, direct_test1
    end

    local best_cand = candidates[1] or { idx = 1, pos = convoy_data.throat_in }
    return best_cand.idx, best_cand.pos, nil
  end
  convoy.calculate_vehicle_merge_idx = calculate_vehicle_merge_idx

  local function launch_vehicle_stitched_route(v_state, v_entity, convoy_data)
    if not (v_state and v_entity and v_entity.valid and convoy_data and convoy_data.throat_in) then
      return false
    end

    local throat_in = convoy_data.throat_in
    local throat_out = convoy_data.throat_out or convoy_data.target
    local final_slot = v_state.convoy_slot or convoy_data.target
    local compacted = convoy_data.compacted_scout
    local b1_idx = convoy_data.b1_idx
    local a1_idx = convoy_data.a1_idx or 1
    local num_pts = compacted and #compacted or 0
    local is_leader = (v_state.convoy_index == 1)
    local leader_id = convoy_data.leader_id or (convoy_data.vehicles and convoy_data.vehicles[1])
    local leader_st = leader_id and mod.vehicles and mod.vehicles[leader_id]
    local is_queue_waiting = convoy_data.is_queue_order and (
      (convoy_data.order_queue and #convoy_data.order_queue > 0) or
      (convoy_data.last_queue_click_tick and (game.tick - convoy_data.last_queue_click_tick < 60)) or
      (leader_st and leader_st.initial_departure_delay and leader_st.initial_departure_delay > game.tick)
    )
    local is_intermediate = convoy_data.is_patrol or (convoy_data.order_queue and #convoy_data.order_queue > 0) or is_queue_waiting

    local stitched = {}

    local merge_idx = 1
    local merge_pt = throat_in

    
    if is_leader then
      for m = 1, a1_idx - 1 do
        if compacted and compacted[m] and compacted[m].position then
          if dist_sq(compacted[m].position, v_entity.position) >= 2.25 then
            table.insert(stitched, { position = { x = compacted[m].position.x, y = compacted[m].position.y } })
          end
        end
      end
      if dist_sq(throat_in, v_entity.position) >= 2.25 or #stitched == 0 then
        table.insert(stitched, { position = { x = throat_in.x, y = throat_in.y }, is_throat_in = true })
      end
    else
      local calc_merge_idx, calc_merge_pt, calc_direct_pts = calculate_vehicle_merge_idx(v_state, v_entity, convoy_data, is_leader)
      if calc_direct_pts then
        merge_idx = calc_merge_idx
        merge_pt = calc_merge_pt

        local entry_pts = calc_direct_pts
        if AD_path and AD_path.subdivide_long_segments then
          entry_pts = AD_path.subdivide_long_segments(entry_pts, 5.0)
        end
        for k = 2, #entry_pts - 1 do
          if dist_sq(entry_pts[k].position, v_entity.position) >= 2.25 then
            table.insert(stitched, { position = { x = entry_pts[k].position.x, y = entry_pts[k].position.y } })
          end
        end
        if dist_sq(merge_pt, v_entity.position) >= 2.25 or #stitched == 0 then
          table.insert(stitched, { position = { x = merge_pt.x, y = merge_pt.y }, is_throat_in = (merge_idx == 1) or nil })
        end
        if convoy_data.is_patrol and v_state.in_patrol_approach and merge_idx and merge_idx > 1 then
          local m_seg = convoy_data.trunk_segments and convoy_data.trunk_segments[merge_idx - 1]
          if m_seg and m_seg.is_patrol then
            v_state.in_patrol_approach = nil
          end
        end
      else
        merge_idx = calc_merge_idx
        merge_pt = calc_merge_pt

        v_state.entry_goal = merge_pt
        v_state.convoy_status = "waiting_entry_path"
        v_state.is_driving = false
        v_state.path = nil
        v_state.goal = final_slot
        v_state.saved_main_goal = final_slot
        v_state.last_target_goal = final_slot
        if AD_path and AD_path.request_path then
          AD_path.request_path(v_state)
        end
        return true
      end
    end

    
    local master_pts = convoy_data.master_path or {}
    for idx = merge_idx + 1, #master_pts do
      local pt = master_pts[idx]
      local is_b1 = (not is_intermediate) and (dist_sq(pt.position, throat_out) < 4.0)
      local seg_idx = idx - 1
      if convoy_data.trunk_segments and convoy_data.trunk_segments[seg_idx] then
        local entry = convoy_data.trunk_segments[seg_idx]
        if entry.expected_vehicles then
          entry.expected_vehicles[v_state.id] = true
        end
      end
      table.insert(stitched, {
        position = { x = pt.position.x, y = pt.position.y },
        is_trunk = true,
        is_throat_out = is_b1 or nil,
        convoy_id = convoy_data.id,
        trunk_seg_idx = seg_idx,
      })
      if is_b1 then
        break
      end
    end
    if not is_intermediate and #stitched > 0 and not stitched[#stitched].is_throat_out then
      stitched[#stitched].is_throat_out = true
    end

    
    if not is_intermediate then
      local start_branch = stitched[#stitched] and stitched[#stitched].position or throat_out
      local exit_pts = convoy.build_safe_exit_subpath and convoy.build_safe_exit_subpath(
        start_branch, final_slot, compacted, b1_idx, num_pts, v_entity, v_state, convoy_data.id
      )
      if exit_pts then
        local start_k = 1
        if #stitched > 0 and exit_pts[1] and exit_pts[1].position then
          if dist_sq(stitched[#stitched].position, exit_pts[1].position) < 1.0 then
            start_k = 2
          end
        end
        for k = start_k, #exit_pts do
          table.insert(stitched, exit_pts[k])
        end
      else
        table.insert(stitched, { position = { x = final_slot.x, y = final_slot.y } })
      end
    end

    if AD_path and AD_path.remove_path_rendering then
      AD_path.remove_path_rendering(v_state)
    end

    local eff_goal = is_intermediate and convoy_data.target or final_slot
    v_state.path = stitched
    v_state.path_index = 1
    v_state.goal = eff_goal
    v_state.last_target_goal = eff_goal
    v_state.saved_main_goal = eff_goal
    v_state.entry_goal = nil
    v_state.convoy_slot = (not is_intermediate) and final_slot or nil
    v_state.convoy_status = "cruising"
    v_state.is_driving = true
    v_state.departed = game.tick
    v_state.stuck_ticks = 0
    v_state.last_pos_check = nil

    local is_spider = v_state.is_spider or (v_entity.type == "spider-vehicle")
    if is_spider and AD_vehicle and AD_vehicle.sync_spider_autopilot then
      AD_vehicle.sync_spider_autopilot(v_state, v_entity)
    end

    if not is_intermediate and AD_path and AD_path.render_target then
      AD_path.render_target(v_state)
    end
    if AD_path and AD_path.render_path then
      AD_path.render_path(v_state)
    else
      v_state.path_index = #stitched + 1
    end
    AD_vehicle.notify(v_state, {"AUTODRIVE-messages.driving"})
    return true
  end
  convoy.launch_vehicle_stitched_route = launch_vehicle_stitched_route

  local function apply_single_vehicle_parking_layout(convoy_data, idx, v_id)
    local v_state = mod.vehicles and mod.vehicles[v_id]
    local v_entity = v_state and v_state.entity
    if not (v_state and v_entity and v_entity.valid) then return end
    if v_state.convoy_id ~= convoy_data.id then return end

    local throat_out = convoy_data.throat_out or convoy_data.target
    local dest_slots = convoy_data.destination_slots or {}
    local compacted = convoy_data.compacted_scout
    local b1_idx = convoy_data.b1_idx
    local num_pts = compacted and #compacted or 0

    local final_slot = dest_slots[idx] or convoy_data.target
    v_state.convoy_slot = final_slot
    v_state.last_target_goal = final_slot

    if v_state.path and #v_state.path > 0 then
      v_state.goal = final_slot

      
      local branch_idx = nil
      local min_d_sq = 999999
      if throat_out then
        for p_idx, pt in ipairs(v_state.path) do
          if pt.position then
            local d_sq = dist_sq(pt.position, throat_out)
            if d_sq < min_d_sq then
              min_d_sq = d_sq
              branch_idx = p_idx
            end
          end
        end
      end

      local d_veh_target = dist(v_entity.position, convoy_data.target)
      local d_throat_target = throat_out and dist(throat_out, convoy_data.target) or 0

      local updated_path = {}
      if branch_idx and min_d_sq < 16.0 then
        
        for k = 1, branch_idx do
          table.insert(updated_path, v_state.path[k])
        end
      elseif d_veh_target < d_throat_target then
        
        for k = 1, math.max(1, #v_state.path - 1) do
          table.insert(updated_path, v_state.path[k])
        end
      else
        
        local cut_idx = branch_idx or (#v_state.path - 1)
        for k = 1, math.max(1, cut_idx) do
          table.insert(updated_path, v_state.path[k])
        end
      end

      if #updated_path == 0 then
        table.insert(updated_path, v_state.path[1] or { position = v_entity.position })
      end

      local start_branch = updated_path[#updated_path].position
      local exit_pts = convoy_data.cached_exit_paths and convoy_data.cached_exit_paths[v_id]
      if not exit_pts then
        exit_pts = convoy.build_safe_exit_subpath and convoy.build_safe_exit_subpath(start_branch, final_slot, compacted, b1_idx, num_pts, v_entity, v_state, convoy_data.id)
      end
      if exit_pts then
        local start_k = 1
        if #updated_path > 0 and exit_pts[1] and exit_pts[1].position then
          local last_p = updated_path[#updated_path].position
          if last_p and dist_sq(last_p, exit_pts[1].position) < 1.0 then
            start_k = 2
          end
        end
        for k = start_k, #exit_pts do
          table.insert(updated_path, exit_pts[k])
        end
      else
        table.insert(updated_path, { position = { x = final_slot.x, y = final_slot.y } })
      end

      v_state.path = updated_path
      v_state.path_index = 1

      if AD_path and AD_path.remove_path_rendering then
        AD_path.remove_path_rendering(v_state)
      end
      if AD_path and AD_path.render_target then
        AD_path.render_target(v_state)
      end
      if AD_path and AD_path.render_path then
        AD_path.render_path(v_state)
      else
        v_state.path_index = #updated_path + 1
      end
    end
  end
  convoy.apply_single_vehicle_parking_layout = apply_single_vehicle_parking_layout

  convoy.process_convoy_parking_queue = function(convoy_data, budget)
    if not (convoy_data and convoy_data.pending_layout_queue and #convoy_data.pending_layout_queue > 0) then return end
    budget = budget or 2
    local count = 0
    while count < budget and #convoy_data.pending_layout_queue > 0 do
      local item = table.remove(convoy_data.pending_layout_queue, 1)
      if item and item.idx and item.v_id then
        apply_single_vehicle_parking_layout(convoy_data, item.idx, item.v_id)
        count = count + 1
      end
    end
    if #convoy_data.pending_layout_queue == 0 then
      convoy_data.pending_layout_queue = nil
      AD.writeDebug("Convoy %s completed time-sliced final parking layout!", {convoy_data.id})
    end
  end

  convoy.process_pending_parking_layouts = function(budget_per_convoy)
    if not mod.active_convoys then return end
    budget_per_convoy = budget_per_convoy or 2
    for _, convoy_data in pairs(mod.active_convoys) do
      if convoy_data and convoy_data.pending_layout_queue and #convoy_data.pending_layout_queue > 0 then
        convoy.process_convoy_parking_queue(convoy_data, budget_per_convoy)
      elseif convoy_data and not convoy_data.layout_applied and not convoy_data.is_patrol and (not convoy_data.order_queue or #convoy_data.order_queue == 0) and not convoy_data.waiting_extension_path then
        local form_task_id = "convoy_form_" .. tostring(convoy_data.id)
        local form_task = mod.formation_tasks and mod.formation_tasks[form_task_id]
        local click_age = convoy_data.last_queue_click_tick and (game.tick - convoy_data.last_queue_click_tick) or 999
        local task_age = (form_task and form_task.created_tick and (game.tick - form_task.created_tick))
                      or (convoy_data.created_tick and (game.tick - convoy_data.created_tick))
                      or 0
        local is_waiting_formation = form_task and not convoy_data.formation_ready and (task_age < 180)
        local leader_id = convoy_data.leader_id or (convoy_data.vehicles and convoy_data.vehicles[1])
        local leader_st = leader_id and mod.vehicles and mod.vehicles[leader_id]
        local is_departing = leader_st and leader_st.initial_departure_delay and (leader_st.initial_departure_delay > game.tick)
        local queue_delay = (convoy_data.is_queue_order or is_departing) and 60 or 30
        if not is_departing and not is_waiting_formation and click_age >= queue_delay and convoy.apply_final_parking_layout then
          convoy.apply_final_parking_layout(convoy_data)
        end
      end
    end
  end

  convoy.apply_final_parking_layout = function(convoy_data)
    if not convoy_data or convoy_data.layout_applied or convoy_data.is_patrol then return end
    if convoy_data.order_queue and #convoy_data.order_queue > 0 then return end
    local leader_id = convoy_data.leader_id or (convoy_data.vehicles and convoy_data.vehicles[1])
    local leader_st = leader_id and mod.vehicles and mod.vehicles[leader_id]
    if leader_st and leader_st.initial_departure_delay and (leader_st.initial_departure_delay > game.tick) then return end
    if convoy_data.is_queue_order and convoy_data.last_queue_click_tick and (game.tick - convoy_data.last_queue_click_tick < 60) then return end

    
    local form_task_id = "convoy_form_" .. tostring(convoy_data.id)
    local form_task = mod.formation_tasks and mod.formation_tasks[form_task_id]
    if form_task and not convoy_data.formation_ready then
      local task_age = (form_task.created_tick and (game.tick - form_task.created_tick))
                    or (convoy_data.created_tick and (game.tick - convoy_data.created_tick))
                    or 0
      if task_age < 180 then
        
        return
      end
    end
    convoy_data.layout_applied = true

    local throat_out = convoy_data.throat_out or convoy_data.target
    local dest_slots = convoy_data.destination_slots
    local n_veh = #convoy_data.vehicles

    local slots_stale = false
    if dest_slots and #dest_slots > 0 then
      local d_slot_tgt = dist(dest_slots[1], convoy_data.target)
      local max_allowed = math.max(35.0, (convoy_data.max_dest_radius or 15.0) + 15.0)
      if d_slot_tgt > max_allowed then
        slots_stale = true
      end
    end

    if (not convoy_data.formation_ready) and (slots_stale or not (dest_slots and #dest_slots >= n_veh)) then
      local selected_vehicles = {}
      for _, vid in ipairs(convoy_data.vehicles) do
        local vst = mod.vehicles and mod.vehicles[vid]
        if vst and vst.entity and vst.entity.valid then
          table.insert(selected_vehicles, { state = vst, vehicle = vst.entity })
        end
      end
      if convoy.calculate_destination_slots and #selected_vehicles > 0 then
        dest_slots = convoy.calculate_destination_slots(selected_vehicles, convoy_data.target, nil, { p = convoy_data.player_index })
      else
        dest_slots = dest_slots or {}
      end
      if throat_out and #dest_slots > 1 then
        table.sort(dest_slots, function(slot_a, slot_b)
          return dist(slot_a, throat_out) > dist(slot_b, throat_out)
        end)
      end
      convoy_data.destination_slots = dest_slots
    end

    if not convoy_data.is_queue_order and AD_path and AD_path.clear_trunk_segments_beyond and throat_out then
      AD_path.clear_trunk_segments_beyond(convoy_data, throat_out)
    end

    
    convoy_data.pending_layout_queue = {}
    for idx, v_id in ipairs(convoy_data.vehicles) do
      table.insert(convoy_data.pending_layout_queue, { idx = idx, v_id = v_id })
    end

    
    convoy.process_convoy_parking_queue(convoy_data, 2)
    local queued_count = convoy_data.pending_layout_queue and #convoy_data.pending_layout_queue or 0
    AD.writeDebug("Convoy %s initialized time-sliced final parking layout (%s vehicles queued)!", {convoy_data.id, queued_count})
  end

  convoy.handle_trunk_path_finished = function(event_data, convoy_id)
    local convoy_data = mod.active_convoys and mod.active_convoys[convoy_id]
    if not convoy_data then return end

    if not event_data.path or #event_data.path == 0 then
      AD.writeDebug("Convoy %s scout path request failed! Falling back to standard paths.", {convoy_id})
      convoy.abort_convoy_to_standard(convoy_id)
      return
    end

    local raw_scout = {}
    for _, pt in ipairs(event_data.path) do
      if pt and pt.position then
        table.insert(raw_scout, { position = { x = pt.position.x, y = pt.position.y } })
      end
    end

    local leader_v = mod.vehicles[convoy_data.leader_id]
    local leader_entity = leader_v and leader_v.entity
    local compacted_scout = (AD_path and AD_path.compress_path and leader_entity) and AD_path.compress_path(raw_scout, leader_entity) or raw_scout
    if not compacted_scout or #compacted_scout == 0 then
      compacted_scout = raw_scout
    end
    if AD_path and AD_path.subdivide_long_segments and #compacted_scout >= 2 then
      compacted_scout = AD_path.subdivide_long_segments(compacted_scout, 4.0)
    end

    local num_pts = #compacted_scout
    if num_pts < 2 then
      convoy.abort_convoy_to_standard(convoy_id)
      return
    end

    local dir_vec = convoy_data.dir_vec or { x = 1, y = 0 }
    local group_center = convoy_data.group_center or { x = 0, y = 0 }

    local max_lead_score = -999999
    local best_v_pos = nil

    for _, v_id in ipairs(convoy_data.vehicles) do
      local v_st = mod.vehicles and mod.vehicles[v_id]
      local v_ent = v_st and v_st.entity
      if v_ent and v_ent.valid then
        local px = v_ent.position.x - group_center.x
        local py = v_ent.position.y - group_center.y
        local proj = px * dir_vec.x + py * dir_vec.y
        local perp = math.abs(px * dir_vec.y - py * dir_vec.x)
        local score = proj - (perp * 0.5)
        if score > max_lead_score then
          max_lead_score = score
          best_v_pos = { x = v_ent.position.x, y = v_ent.position.y }
        end
      end
    end

    local throat_in = best_v_pos or (compacted_scout[1] and compacted_scout[1].position)

    local a1_idx = 1
    local min_a1_d_sq = 999999
    for i, pt in ipairs(compacted_scout) do
      local d_sq = dist_sq(throat_in, pt.position)
      if d_sq < min_a1_d_sq then
        min_a1_d_sq = d_sq
        a1_idx = i
      end
    end

    local leader_id = convoy_data.leader_id or (convoy_data.vehicles and convoy_data.vehicles[1])
    local leader_st = leader_id and mod.vehicles and mod.vehicles[leader_id]
    local is_queue_waiting = convoy_data.is_queue_order and (
      (convoy_data.order_queue and #convoy_data.order_queue > 0) or
      (convoy_data.last_queue_click_tick and (game.tick - convoy_data.last_queue_click_tick < 60)) or
      (leader_st and leader_st.initial_departure_delay and leader_st.initial_departure_delay > game.tick)
    )
    local is_intermediate = (convoy_data.order_queue and #convoy_data.order_queue > 0) or convoy_data.is_patrol or is_queue_waiting
    local spare_margin = (convoy_data.spacing or 4.0) * 2.5

    local total_route_len = 0
    for k = a1_idx, num_pts - 1 do
      total_route_len = total_route_len + dist(compacted_scout[k].position, compacted_scout[k + 1].position)
    end

    local ideal_b1_dist = math.max(20.0, (convoy_data.max_dest_radius or 6.0) + spare_margin + 6.0)
    local min_clear_dist = (convoy_data.max_dest_radius or 4.0) + 2.0
    local max_allowed_b1 = math.max(min_clear_dist, total_route_len * 0.65)
    local target_b1_dist = math.min(ideal_b1_dist, max_allowed_b1)
    local cum_dist_end = 0
    local b1_idx = num_pts

    for j = num_pts, 2, -1 do
      local p1 = compacted_scout[j].position
      local p2 = compacted_scout[j - 1].position
      local seg_len = dist(p1, p2)
      cum_dist_end = cum_dist_end + seg_len
      if cum_dist_end >= target_b1_dist then
        b1_idx = j - 1
        break
      end
      b1_idx = j - 1
    end

    if not is_intermediate and num_pts >= 2 then
      b1_idx = math.min(b1_idx, num_pts - 1)
    end

    if a1_idx >= b1_idx then
      if num_pts >= 3 then
        a1_idx = math.max(1, math.min(a1_idx, math.floor(num_pts * 0.3)))
        b1_idx = math.min(num_pts - 1, math.max(a1_idx + 1, math.ceil(num_pts * 0.7)))
      elseif num_pts == 2 then
        a1_idx = 1
        b1_idx = 1
      else
        a1_idx = 1
        b1_idx = 1
      end
    end

    local throat_in = compacted_scout[a1_idx].position
    local throat_out = compacted_scout[b1_idx].position

    convoy_data.throat_in = throat_in
    convoy_data.throat_out = throat_out
    convoy_data.layout_applied = not is_intermediate
    convoy_data.compacted_scout = compacted_scout
    convoy_data.a1_idx = a1_idx
    convoy_data.b1_idx = b1_idx

    local trunk = {}
    local trunk_end_idx = is_intermediate and num_pts or b1_idx
    for idx = a1_idx, trunk_end_idx do
      local is_wpt = (convoy_data.is_patrol and idx == num_pts) and true or nil
      table.insert(trunk, {
        position = { x = compacted_scout[idx].position.x, y = compacted_scout[idx].position.y },
        is_loop_waypoint = is_wpt,
        waypoint_idx = is_wpt and 1 or nil,
      })
    end
    convoy_data.master_path = trunk
    convoy_data.status = "cruising"
    convoy_data.released_index = 1
    convoy_data.released_tick = game.tick

    table.sort(convoy_data.vehicles, function(id_a, id_b)
      local va = mod.vehicles[id_a] and mod.vehicles[id_a].entity
      local vb = mod.vehicles[id_b] and mod.vehicles[id_b].entity
      if not (va and va.valid and vb and vb.valid) then return false end
      return dist(va.position, throat_in) < dist(vb.position, throat_in)
    end)
    convoy_data.leader_id = convoy_data.vehicles[1]

    local leader_v = mod.vehicles[convoy_data.leader_id]
    local leader_entity = leader_v and leader_v.entity

    
    if AD_path and AD_path.render_convoy_trunk and leader_entity and leader_entity.valid then
      AD_path.render_convoy_trunk(convoy_data, trunk, leader_entity.surface, leader_entity.force)
    end

    
    if convoy_data.trunk_segments then
      local master_pts = convoy_data.master_path or {}
      for idx, v_id in ipairs(convoy_data.vehicles) do
        local v_st = mod.vehicles[v_id]
        local v_ent = v_st and v_st.entity
        if v_st and v_ent and v_ent.valid then
          local merge_idx = calculate_vehicle_merge_idx(v_st, v_ent, convoy_data, idx == 1, true)

          for m_idx = merge_idx + 1, #master_pts do
            local pt = master_pts[m_idx]
            local seg_idx = m_idx - 1
            local entry = convoy_data.trunk_segments[seg_idx]
            if entry and entry.expected_vehicles then
              entry.expected_vehicles[v_id] = true
            end
            if (not is_intermediate) and pt.position and throat_out and (dist_sq(pt.position, throat_out) < 4.0) then
              break
            end
          end
        end
      end

      
      if convoy_data.trunk_segments[1] and convoy_data.trunk_segments[1].expected_vehicles then
        for _, v_id in ipairs(convoy_data.vehicles) do
          convoy_data.trunk_segments[1].expected_vehicles[v_id] = true
        end
      end

      
      if not convoy_data.is_patrol and convoy_data.trunk_segments[1] and next(convoy_data.trunk_segments[1].expected_vehicles) == nil then
        if AD_path and AD_path.decrement_trunk_segment then
          AD_path.decrement_trunk_segment(convoy_data, 1)
        end
      end
    end

    local dest_slots = convoy_data.destination_slots or {}
    table.sort(dest_slots, function(slot_a, slot_b)
      return dist(slot_a, throat_out) > dist(slot_b, throat_out)
    end)
    convoy_data.destination_slots = dest_slots

    local stagger_interval = 60
    local base_start = math.max(game.tick, convoy_data.start_grace_tick or game.tick)
    convoy_data.last_release_tick = base_start

    for idx, v_id in ipairs(convoy_data.vehicles) do
      local v_state = mod.vehicles[v_id]
      local v_entity = v_state and v_state.entity
      if v_state and v_entity and v_entity.valid then
        local my_slot = (not is_intermediate and dest_slots[idx]) or convoy_data.target
        v_state.convoy_index = idx
        v_state.convoy_leader = convoy_data.leader_id
        v_state.convoy_front = (idx > 1) and convoy_data.vehicles[idx - 1] or nil
        v_state.convoy_rear = (idx < #convoy_data.vehicles) and convoy_data.vehicles[idx + 1] or nil
        v_state.convoy_slot = (not is_intermediate) and my_slot or nil
        v_state.last_target_goal = my_slot
        v_state.goal = my_slot

        v_state.departure_tick = base_start + (idx - 1) * stagger_interval
        v_state.yield_to_vehicle_id = (idx > 1) and convoy_data.vehicles[idx - 1] or nil

        local is_water = (v_state.mtype == "water") or (v_entity and v_entity.valid and AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(v_entity) == "water")
        if is_water then
          v_state.shore_departure_grace_until = game.tick + 60
          v_state.water_order_tick = game.tick
        end

        local is_spider = v_state.is_spider or (v_entity.type == "spider-vehicle")
        local is_flying = (AD_vehicle and AD_vehicle.is_flying_vehicle and AD_vehicle.is_flying_vehicle(v_entity)) or false

        
        if AD_path and AD_path.remove_path_rendering then
          AD_path.remove_path_rendering(v_state)
        end

        
        if not is_intermediate and AD_path and AD_path.render_target then
          AD_path.render_target(v_state)
        end

        if idx == 1 then
          v_state.departure_tick = game.tick
          v_state.yield_to_vehicle_id = nil
          convoy.launch_vehicle_stitched_route(v_state, v_entity, convoy_data)
        else
          
          v_state.convoy_status = "waiting_departure"
          v_state.is_driving = false
          v_state.path = nil
          v_state.path_index = nil
          v_state.stuck_ticks = 0
          v_state.last_pos_check = nil
          if not is_spider then
            AD_vehicle.brake(v_state)
          end
        end
      end
    end

    if convoy_data.order_queue and #convoy_data.order_queue > 0 then
      if convoy.request_next_trunk_extension then
        convoy.request_next_trunk_extension(convoy_data)
      end
    elseif convoy_data.is_patrol and convoy_data.patrol_finalized and convoy.replenish_convoy_patrol_buffer then
      convoy.replenish_convoy_patrol_buffer(convoy_data)
    end
  end

  convoy.handle_entry_path_finished = function(event_data, data)
    if not (data and data.vehicle_id) then return end

    local v_state = mod.vehicles and mod.vehicles[data.vehicle_id]
    local v_entity = v_state and v_state.entity
    if not (v_state and v_entity and v_entity.valid) then return end

    
    v_state.is_awaiting_engine_path = nil
    v_state.is_awaiting_queue = nil
    if v_state.status == "waiting_path" then
      v_state.status = nil
    end

    local convoy_data = mod.active_convoys and mod.active_convoys[data.convoy_id]
    if not (convoy_data and convoy_data.master_path) then return end

    if event_data.try_again_later then
      AD.writeDebug("Convoy %s entry path for vehicle %s requested try_again_later! Scheduling retry.", {data.convoy_id, data.vehicle_id})
      v_state.convoy_status = "waiting_launch_turn"
      v_state.is_driving = false
      v_state.path = nil
      v_state.repath_after_tick = game.tick + 20
      AD_vehicle.brake(v_state)
      return
    end

    if not event_data.path or #event_data.path == 0 then
      AD.writeDebug("Convoy %s entry path for vehicle %s failed! Holding vehicle safely on brakes.", {data.convoy_id, data.vehicle_id})
      if AD_vehicle and AD_vehicle.show_floating_text then
        AD_vehicle.show_floating_text(v_state, {"AUTODRIVE-messages.no-path"}, { r = 1.0, g = 0.25, b = 0.25 })
      end
      AD_vehicle.notify(v_state, {"AUTODRIVE-messages.no-path"})
      v_state.convoy_status = "waiting_launch_turn"
      v_state.is_driving = false
      v_state.path = nil
      v_state.repath_after_tick = game.tick + 60
      AD_vehicle.brake(v_state)
      return
    end

    local raw_detour = {}
    for _, pt in ipairs(event_data.path) do
      if pt and pt.position then
        table.insert(raw_detour, { position = { x = pt.position.x, y = pt.position.y } })
      end
    end

    local compacted = (AD_path and AD_path.compress_path) and AD_path.compress_path(raw_detour, v_entity) or raw_detour
    if not compacted or #compacted == 0 then compacted = raw_detour end

    local new_path = {}
    for _, pt in ipairs(compacted) do
      if dist_sq(pt.position, v_entity.position) >= 2.25 then
        table.insert(new_path, { position = { x = pt.position.x, y = pt.position.y } })
      end
    end

    local throat_in = data.throat_in or convoy_data.throat_in
    if throat_in and (dist_sq(throat_in, v_entity.position) >= 2.25 or #new_path == 0) then
      if #new_path == 0 or not (new_path[#new_path].position.x == throat_in.x and new_path[#new_path].position.y == throat_in.y) then
        table.insert(new_path, { position = { x = throat_in.x, y = throat_in.y }, is_throat_in = true })
      else
        new_path[#new_path].is_throat_in = true
      end
    end

    local is_layout_applied = convoy_data.layout_applied and not convoy_data.is_patrol
    local throat_out = convoy_data.throat_out or convoy_data.target

    local final_slot = v_state.convoy_slot
    if is_layout_applied and not final_slot and convoy_data.destination_slots and convoy_data.vehicles then
      for idx, vid in ipairs(convoy_data.vehicles) do
        if vid == v_state.id then
          final_slot = convoy_data.destination_slots[idx]
          break
        end
      end
      final_slot = final_slot or convoy_data.target
      v_state.convoy_slot = final_slot
    end

    
    local merge_idx = 1
    if throat_in and convoy_data.master_path then
      local min_d = 999999
      for m_idx, m_pt in ipairs(convoy_data.master_path) do
        if m_pt.position then
          local d = dist_sq(m_pt.position, throat_in)
          if d < min_d then
            min_d = d
            merge_idx = m_idx
            if d < 1.0 then break end
          end
        end
      end
    end

    if is_layout_applied and final_slot and throat_out then
      local added_throat_out = false
      for idx = merge_idx + 1, #convoy_data.master_path do
        local pt = convoy_data.master_path[idx]
        local is_b1 = (dist_sq(pt.position, throat_out) < 4.0)
        local seg_idx = idx - 1
        if convoy_data.trunk_segments and convoy_data.trunk_segments[seg_idx] then
          local entry = convoy_data.trunk_segments[seg_idx]
          if entry.expected_vehicles then
            entry.expected_vehicles[v_state.id] = true
          end
        end
        table.insert(new_path, {
          position = { x = pt.position.x, y = pt.position.y },
          is_trunk = true,
          is_throat_out = is_b1 or nil,
          convoy_id = convoy_data.id,
          trunk_seg_idx = seg_idx,
        })
        if is_b1 then
          added_throat_out = true
          break
        end
      end
      if not added_throat_out and #new_path > 0 and dist_sq(new_path[#new_path].position, throat_out) >= 4.0 then
        table.insert(new_path, { position = { x = throat_out.x, y = throat_out.y }, is_trunk = true, is_throat_out = true })
      end

      local start_branch = new_path[#new_path].position
      local compacted_scout = convoy_data.compacted_scout
      local b1_idx = convoy_data.b1_idx
      local num_pts = compacted_scout and #compacted_scout or 0
      local exit_pts = convoy.build_safe_exit_subpath and convoy.build_safe_exit_subpath(start_branch, final_slot, compacted_scout, b1_idx, num_pts, v_entity, v_state, convoy_data.id)
      if exit_pts then
        for _, pt in ipairs(exit_pts) do
          table.insert(new_path, pt)
        end
      else
        table.insert(new_path, { position = { x = final_slot.x, y = final_slot.y } })
      end

      if AD_path and AD_path.remove_path_rendering then
        AD_path.remove_path_rendering(v_state)
      end

      v_state.path = new_path
      v_state.path_index = 1
      v_state.goal = final_slot
      v_state.last_target_goal = final_slot
      v_state.saved_main_goal = final_slot
      v_state.entry_goal = nil
    else
      for idx = merge_idx + 1, #convoy_data.master_path do
        local pt = convoy_data.master_path[idx]
        local seg_idx = idx - 1
        if convoy_data.trunk_segments and convoy_data.trunk_segments[seg_idx] then
          local entry = convoy_data.trunk_segments[seg_idx]
          if entry.expected_vehicles then
            entry.expected_vehicles[v_state.id] = true
          end
        end
        table.insert(new_path, {
          position = { x = pt.position.x, y = pt.position.y },
          is_trunk = true,
          convoy_id = convoy_data.id,
          trunk_seg_idx = seg_idx,
        })
      end

      if convoy_data.is_patrol and #new_path > 0 then
        new_path[#new_path].is_loop_waypoint = true
        new_path[#new_path].waypoint_idx = 1
      end

      if AD_path and AD_path.remove_path_rendering then
        AD_path.remove_path_rendering(v_state)
      end

      v_state.path = new_path
      v_state.path_index = 1
      v_state.goal = convoy_data.target
      v_state.last_target_goal = convoy_data.target
      v_state.saved_main_goal = convoy_data.target
      v_state.entry_goal = nil
    end

    v_state.stuck_ticks = 0
    v_state.last_pos_check = nil

    if AD_path and AD_path.render_target then
      AD_path.render_target(v_state)
    end
    if AD_path and AD_path.render_path then
      AD_path.render_path(v_state)
    else
      v_state.path_index = #new_path + 1
    end

    local is_spider = v_state.is_spider or (v_entity.type == "spider-vehicle")
    local is_flying = (AD_vehicle and AD_vehicle.is_flying_vehicle and AD_vehicle.is_flying_vehicle(v_entity)) or false

    v_state.initial_departure_delay = nil
    v_state.convoy_status = "cruising"
    v_state.is_driving = true
    v_state.departed = game.tick
    convoy_data.cleared_vehicles = convoy_data.cleared_vehicles or {}
    convoy_data.cleared_vehicles[v_state.id] = true
    convoy_data.cleared_count = (convoy_data.cleared_count or 0) + 1
    if is_spider and AD_vehicle and AD_vehicle.sync_spider_autopilot then
      AD_vehicle.sync_spider_autopilot(v_state, v_entity)
    end
    AD_vehicle.notify(v_state, {"AUTODRIVE-messages.driving"})
  end

  convoy.handle_exit_path_finished = function(event_data, data)
    if not (data and data.vehicle_id) then return end

    local v_state = mod.vehicles and mod.vehicles[data.vehicle_id]
    local v_entity = v_state and v_state.entity
    if not (v_state and v_entity and v_entity.valid) then return end

    local convoy_id = data.convoy_id
    local convoy_data = mod.active_convoys and mod.active_convoys[convoy_id]

    if not event_data.path or #event_data.path == 0 then return end

    local raw_detour = {}
    for _, pt in ipairs(event_data.path) do
      if pt and pt.position then
        table.insert(raw_detour, { position = { x = pt.position.x, y = pt.position.y } })
      end
    end

    local compacted = (AD_path and AD_path.compress_path) and AD_path.compress_path(raw_detour, v_entity) or raw_detour
    if not compacted or #compacted == 0 then compacted = raw_detour end

    
    if convoy_data then
      convoy_data.cached_exit_paths = convoy_data.cached_exit_paths or {}
      convoy_data.cached_exit_paths[data.vehicle_id] = compacted
    end

    
    
    if not (convoy_data and convoy_data.layout_applied) then
      return
    end

    
    
    if v_state.arrived or (not v_state.path or #v_state.path == 0) then
      return
    end

    local d_to_slot = data.final_slot and dist(v_entity.position, data.final_slot) or 999
    local d_to_throat = data.throat_out and dist(v_entity.position, data.throat_out) or 999
    if d_to_slot <= 3.5 or d_to_slot < d_to_throat then
      return
    end

    local new_path = {}
    local reached_throat_out = false

    for _, pt in ipairs(v_state.path) do
      new_path[#new_path + 1] = pt
      if pt.position and data.throat_out and math.abs(pt.position.x - data.throat_out.x) < 0.5 and math.abs(pt.position.y - data.throat_out.y) < 0.5 then
        reached_throat_out = true
        break
      end
    end

    if not reached_throat_out then
      local closest_idx = 1
      local min_d = 999999
      for p_i, pt in ipairs(v_state.path) do
        if pt.position and data.throat_out then
          local d = dist_sq(pt.position, data.throat_out)
          if d < min_d then
            min_d = d
            closest_idx = p_i
          end
        end
      end
      new_path = {}
      for i = 1, closest_idx do
        new_path[#new_path + 1] = v_state.path[i]
      end
    end

    local start_k = 1
    if #new_path > 0 and compacted[1] and compacted[1].position then
      local last_p = new_path[#new_path].position
      if last_p and dist_sq(last_p, compacted[1].position) < 1.0 then
        start_k = 2
      end
    end
    for k = start_k, #compacted do
      new_path[#new_path + 1] = compacted[k]
    end

    if data.final_slot then
      v_state.convoy_slot = data.final_slot
      v_state.goal = data.final_slot
      v_state.last_target_goal = data.final_slot
    end

    v_state.path = new_path
    v_state.path_index = 1
    if AD_path and AD_path.remove_path_rendering then
      AD_path.remove_path_rendering(v_state)
    end
    if AD_path and AD_path.render_target then
      AD_path.render_target(v_state)
    end
    if AD_path and AD_path.render_path then
      AD_path.render_path(v_state)
    else
      v_state.path_index = #new_path + 1
    end
  end

  convoy.reconnect_to_convoy_path = function(state)
    if not (state and state.drive_mode == "convoy" and state.convoy_id) then return false end

    local convoy_data = mod.active_convoys and mod.active_convoys[state.convoy_id]
    if not (convoy_data and convoy_data.master_path and #convoy_data.master_path > 0) then
      return false
    end

    local vehicle = state.entity
    if not (vehicle and vehicle.valid) then return false end

    local v_pos = vehicle.position
    local master = convoy_data.master_path
    local final_slot = state.convoy_slot or convoy_data.target

    if final_slot then
      local d_to_slot = dist(v_pos, final_slot)
      local _, _, v_size = AD_vehicle and AD_vehicle.master_get_vehicle_buffer and AD_vehicle.master_get_vehicle_buffer(vehicle, state)
      local v_radius = (v_size and v_size / 2.0) or (state.radius or 1.5)
      local slot_radius = math.max(3.5, v_radius + 2.0)
      if d_to_slot <= slot_radius then
        state.goal = final_slot
        state.convoy_slot = final_slot
        state.last_target_goal = final_slot
        state.path = nil
        return false
      end
    end

    
    local cur_trunk_idx = 1
    if state.path and #state.path > 0 then
      for _, pt in ipairs(state.path) do
        if pt.trunk_seg_idx then
          cur_trunk_idx = pt.trunk_seg_idx
          break
        end
      end
    end

    local start_scan = math.max(1, cur_trunk_idx)
    local end_scan = math.min(#master, start_scan + 4) 

    local bbox = AD_path and AD_path.master_get_expanded_bounding_box and AD_path.master_get_expanded_bounding_box(vehicle, state)
    local validate_direct = AD_path and AD_path.master_validate_direct_path

    
    local closest_idx = start_scan
    local min_d_sq = nil
    for i = start_scan, end_scan do
      local pt = master[i].position or master[i]
      if pt and pt.x and pt.y then
        local d_sq = dist_sq(v_pos, pt)
        if not min_d_sq or d_sq < min_d_sq then
          min_d_sq = d_sq
          closest_idx = i
        end
      end
    end

    local chosen_idx = start_scan

    
    if closest_idx > (start_scan + 1) and validate_direct then
      local test_pt = master[closest_idx].position or master[closest_idx]
      local test_seg = { { position = { x = v_pos.x, y = v_pos.y } }, { position = { x = test_pt.x, y = test_pt.y } } }
      if validate_direct(test_seg, vehicle, state, bbox, true, true) then
        chosen_idx = closest_idx
      end
    end

    
    if chosen_idx == start_scan and (start_scan + 1) <= #master and validate_direct then
      local pt2 = master[start_scan + 1].position or master[start_scan + 1]
      local test_seg2 = { { position = { x = v_pos.x, y = v_pos.y } }, { position = { x = pt2.x, y = pt2.y } } }
      if validate_direct(test_seg2, vehicle, state, bbox, true, true) then
        chosen_idx = start_scan + 1
      end
    end

    local target_pt = master[chosen_idx].position or master[chosen_idx]
    local direct_seg = {
      { position = { x = v_pos.x, y = v_pos.y } },
      { position = { x = target_pt.x, y = target_pt.y } }
    }
    local is_direct = validate_direct and validate_direct(direct_seg, vehicle, state, bbox, true, true)

    if not is_direct then
      
      state.goal = target_pt
      state.convoy_status = "waiting_entry_path"
      state.is_driving = false
      if not state.is_spider then
        AD_vehicle.brake(state)
      end
      if AD_path and AD_path.request_path then
        AD_path.request_path(state)
      end
      return false
    end

    local d_to_slot = final_slot and dist(v_pos, final_slot) or 999
    local d_to_throat = convoy_data.throat_out and dist(v_pos, convoy_data.throat_out) or 999
    local is_past_throat = (d_to_slot < d_to_throat) or (d_to_slot <= 4.0)

    local reconnected_path = {}
    table.insert(reconnected_path, { position = { x = v_pos.x, y = v_pos.y } })

    if not is_past_throat then
      if convoy_data.is_patrol and state.in_patrol_approach and chosen_idx and chosen_idx > 1 then
        local c_seg = convoy_data.trunk_segments and convoy_data.trunk_segments[chosen_idx - 1]
        if c_seg and c_seg.is_patrol then
          state.in_patrol_approach = nil
        end
      end
      for i = chosen_idx, #master - 1 do
        local wp = master[i].position
        local seg_idx = i - 1
        if seg_idx >= 1 and convoy_data.trunk_segments and convoy_data.trunk_segments[seg_idx] then
          local entry = convoy_data.trunk_segments[seg_idx]
          if entry.expected_vehicles then
            entry.expected_vehicles[state.id] = true
          end
        end
        table.insert(reconnected_path, {
          position = { x = wp.x, y = wp.y },
          is_trunk = true,
          convoy_id = convoy_data.id,
          trunk_seg_idx = (seg_idx >= 1) and seg_idx or nil,
        })
      end

      if convoy_data.throat_out then
        table.insert(reconnected_path, { position = { x = convoy_data.throat_out.x, y = convoy_data.throat_out.y }, is_trunk = true })
      end
    end
    table.insert(reconnected_path, { position = { x = final_slot.x, y = final_slot.y } })

    if AD_path and AD_path.remove_path_rendering then
      AD_path.remove_path_rendering(state)
    end

    state.goal = final_slot
    state.convoy_slot = final_slot
    state.last_target_goal = final_slot
    state.path = reconnected_path
    state.path_index = 1
    state.is_driving = true
    state.convoy_status = "cruising"
    state.stuck_ticks = 0

    local is_water = (state.mtype == "water") or (vehicle and vehicle.valid and AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle) == "water")
    if is_water then
      state.shore_departure_grace_until = game.tick + 60
      state.water_order_tick = game.tick
    end

    
    if state.is_spider and vehicle and vehicle.valid then
      if AD_vehicle and AD_vehicle.sync_spider_autopilot then
        AD_vehicle.sync_spider_autopilot(state, vehicle)
      end
    end

    if AD_path and AD_path.remove_path_rendering then
      AD_path.remove_path_rendering(state)
    end
    if AD_path and AD_path.render_target then
      AD_path.render_target(state)
    end
    if AD_path and AD_path.render_path then
      AD_path.render_path(state)
    else
      state.path_index = #reconnected_path + 1
    end
    return true
  end

end
