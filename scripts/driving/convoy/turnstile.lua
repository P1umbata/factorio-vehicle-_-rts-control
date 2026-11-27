

local Validator = require("scripts.vehicle_groups.validator")
local Renderer = require("scripts.vehicle_groups.renderer")
local Layout = require("scripts.vehicle_groups.layout")

return function(convoy)

  local function dist_sq(p1, p2)
    local dx = p1.x - p2.x
    local dy = p1.y - p2.y
    return dx * dx + dy * dy
  end

  local function dist(p1, p2)
    return math.sqrt(dist_sq(p1, p2))
  end

  convoy.request_next_trunk_extension = function(convoy_data)
    if not (convoy_data and convoy_data.order_queue and #convoy_data.order_queue > 0) then return end
    if convoy_data.waiting_extension_path then return end

    local leader_v = mod.vehicles and mod.vehicles[convoy_data.leader_id]
    local leader_entity = leader_v and leader_v.entity
    if not (leader_entity and leader_entity.valid) then return end

    local next_order = convoy_data.order_queue[1]
    local start_pt = (convoy_data.master_path and #convoy_data.master_path > 0 and convoy_data.master_path[#convoy_data.master_path].position)
                  or convoy_data.target

    local bbox = AD_path.master_get_expanded_bounding_box and AD_path.master_get_expanded_bounding_box(leader_entity, leader_v)
              or { left_top = {-1.5, -1.5}, right_bottom = {1.5, 1.5} }
    local ctx = AD_path and AD_path.get_pathing_context and AD_path.get_pathing_context(leader_v, bbox)
    local mask = (ctx and ctx.collision_mask)
              or (AD_path and AD_path.master_get_collision_mask and AD_path.master_get_collision_mask(leader_entity, ctx and ctx.mtype))
              or (leader_entity.prototype and leader_entity.prototype.collision_mask)

    local ext_goal = next_order.target
    if ctx and ctx.mtype == "water" and AD_path and AD_path.get_water_approach_goal then
      local approach_goal = AD_path.get_water_approach_goal(convoy_data.surface, next_order.target, leader_entity)
      if approach_goal and (approach_goal.x ~= next_order.target.x or approach_goal.y ~= next_order.target.y) then
        ext_goal = approach_goal
      end
    end

    local path_args = {
      bounding_box        = bbox,
      collision_mask      = mask,
      start               = start_pt,
      goal                = ext_goal,
      force               = leader_entity.force,
      radius              = 1.5,
      can_open_gates      = true,
      entity_to_ignore    = leader_entity,
      pathfind_flags      = AD_path and AD_path.master_get_pathfind_flags and AD_path.master_get_pathfind_flags(leader_entity),
    }

    
    local direct_ext = {
      { position = { x = start_pt.x, y = start_pt.y } },
      { position = { x = ext_goal.x, y = ext_goal.y } }
    }
    local is_direct_clear = AD_path and AD_path.master_validate_direct_path and AD_path.master_validate_direct_path(
      direct_ext, leader_entity, leader_v, bbox, true, true
    )

    if is_direct_clear then
      AD.writeDebug("Convoy %s direct trunk extension approved (0-tick)! Extending trunk immediately.", {convoy_data.id})
      if AD_path and AD_path.subdivide_long_segments then
        direct_ext = AD_path.subdivide_long_segments(direct_ext, 5.0)
      end
      local data = {
        convoy_id = convoy_data.id,
        target = next_order.target,
        order = next_order,
        start_pt = start_pt,
      }
      convoy.handle_extension_path_finished({ path = direct_ext }, data)
    else
      local extra = {
        convoy_id = convoy_data.id,
        target = next_order.target,
        order = next_order,
        start_pt = start_pt,
      }
      convoy_data.waiting_extension_path = true

      if AD_path and AD_path.enqueue_engine_request then
        local leader_state = mod.vehicles and mod.vehicles[convoy_data.leader_id]
        local leader_ent = leader_state and leader_state.entity
        AD_path.enqueue_engine_request(leader_state, { vehicle = leader_ent, surface = convoy_data.surface, goal = next_order.target }, path_args, "convoy_extension", extra)
      else
        local req_id = convoy_data.surface.request_path(path_args)
        if req_id then
          mod.convoy_extension_requests = mod.convoy_extension_requests or {}
          mod.convoy_extension_requests[req_id] = extra
          AD.writeDebug("Requested Convoy Trunk Extension %s (req_id=%s) from {%s, %s} to Target {%s, %s}!",
                        {convoy_data.id, req_id, start_pt.x, start_pt.y, next_order.target.x, next_order.target.y})
        end
      end
    end
  end

  convoy.handle_extension_path_finished = function(event_data, data)
    local convoy_data = mod.active_convoys and mod.active_convoys[data.convoy_id]
    if not convoy_data then return end

    convoy_data.waiting_extension_path = nil

    if convoy_data.order_queue and #convoy_data.order_queue > 0 then
      local first_tgt = convoy_data.order_queue[1].target
      if first_tgt and data.target and (first_tgt == data.target or (first_tgt.x == data.target.x and first_tgt.y == data.target.y)) then
        table.remove(convoy_data.order_queue, 1)
      end
    end

    if not event_data.path or #event_data.path == 0 then
      AD.writeDebug("Convoy %s extension path failed! Triggering next queued or keeping existing path.", {convoy_data.id})
      if convoy_data.order_queue and #convoy_data.order_queue > 0 then
        convoy.request_next_trunk_extension(convoy_data)
      end
      return
    end

    local raw_ext = {}
    for _, pt in ipairs(event_data.path) do
      if pt and pt.position then
        table.insert(raw_ext, { position = { x = pt.position.x, y = pt.position.y } })
      end
    end

    local leader_v = mod.vehicles[convoy_data.leader_id]
    local leader_entity = leader_v and leader_v.entity
    local compacted = (AD_path and AD_path.compress_path and leader_entity) and AD_path.compress_path(raw_ext, leader_entity) or raw_ext
    if not compacted or #compacted == 0 then compacted = raw_ext end
    if AD_path and AD_path.subdivide_long_segments and #compacted >= 2 then
      compacted = AD_path.subdivide_long_segments(compacted, 4.0)
    end

    local leader_id = convoy_data.leader_id or (convoy_data.vehicles and convoy_data.vehicles[1])
    local leader_st = leader_id and mod.vehicles and mod.vehicles[leader_id]
    local is_queue_waiting = convoy_data.is_queue_order and (
      (convoy_data.order_queue and #convoy_data.order_queue > 0) or
      (convoy_data.last_queue_click_tick and (game.tick - convoy_data.last_queue_click_tick < 60)) or
      (leader_st and leader_st.initial_departure_delay and leader_st.initial_departure_delay > game.tick)
    )
    local has_more_queued = (convoy_data.order_queue and #convoy_data.order_queue > 0)
    local is_intermediate = has_more_queued or convoy_data.is_patrol or is_queue_waiting

    local num_pts = #compacted
    local total_ext_len = 0
    for k = 1, num_pts - 1 do
      total_ext_len = total_ext_len + dist(compacted[k].position, compacted[k + 1].position)
    end

    local spare_margin = (convoy_data.spacing or 4.0) * 2.5
    local ideal_c1_dist = math.max(20.0, (convoy_data.max_dest_radius or 6.0) + spare_margin + 6.0)
    local min_clear_dist = (convoy_data.max_dest_radius or 4.0) + 2.0
    local max_allowed_c1 = math.max(min_clear_dist, total_ext_len * 0.65)
    local target_c1_dist = math.min(ideal_c1_dist, max_allowed_c1)
    local cum_dist = 0
    local c1_idx = num_pts

    for j = num_pts, 2, -1 do
      local p1 = compacted[j].position
      local p2 = compacted[j - 1].position
      local seg_len = dist(p1, p2)
      cum_dist = cum_dist + seg_len
      if cum_dist >= target_c1_dist then
        c1_idx = j - 1
        break
      end
      c1_idx = j - 1
    end
    if not is_intermediate and num_pts >= 2 then
      c1_idx = math.max(1, math.min(c1_idx, num_pts - 1))
    else
      c1_idx = math.max(1, math.min(c1_idx, num_pts))
    end

    local throat_fork = compacted[c1_idx].position
    local start_anchor = data.start_pt or convoy_data.target

    local new_trunk_segment = {}
    local tgt_idx = data.order and data.order.target_idx
    local is_loop_leg = data.order and data.order.is_loop_leg
    for idx = 1, num_pts do
      table.insert(new_trunk_segment, {
        position = { x = compacted[idx].position.x, y = compacted[idx].position.y },
        is_trunk = true,
        is_patrol = is_loop_leg and true or nil,
        is_loop_leg = is_loop_leg and true or nil,
      })
    end
    if #new_trunk_segment > 0 then
      if is_loop_leg or convoy_data.is_patrol then
        new_trunk_segment[#new_trunk_segment].is_loop_waypoint = true
        new_trunk_segment[#new_trunk_segment].waypoint_idx = tgt_idx
        new_trunk_segment[#new_trunk_segment].waypoint_id = data.order and data.order.waypoint_id
      else
        new_trunk_segment[#new_trunk_segment].is_queue_waypoint = true
      end
    end

    local master_start_k = 1
    if convoy_data.master_path and #convoy_data.master_path > 0 and #new_trunk_segment > 0 then
      local last_m = convoy_data.master_path[#convoy_data.master_path].position
      local first_m = new_trunk_segment[1].position
      if last_m and first_m and dist_sq(last_m, first_m) < 0.25 then
        master_start_k = 2
      end
    end

    if not convoy_data.master_path then
      convoy_data.master_path = {}
    end

    for k = master_start_k, #new_trunk_segment do
      table.insert(convoy_data.master_path, new_trunk_segment[k])
    end

    local is_closing = data.order and data.order.is_closing_leg
    local should_render_trunk = (not convoy_data.patrol_closed) or convoy_data.is_patrol

    local leader_v = mod.vehicles and mod.vehicles[convoy_data.leader_id]
    local leader_ent = leader_v and leader_v.entity
    if leader_ent and leader_ent.valid and should_render_trunk and AD_path and AD_path.append_convoy_trunk_segment then
      local tgt_idx = data.order and data.order.target_idx
      if convoy_data.is_patrol and tgt_idx then
        convoy_data.patrol_leg_renderings = convoy_data.patrol_leg_renderings or {}
        if convoy_data.patrol_leg_renderings[tgt_idx] then
          for _, old_entry in ipairs(convoy_data.patrol_leg_renderings[tgt_idx]) do
            if old_entry.seg then
              local s = old_entry.seg
              old_entry.seg = nil
              if AD_path and AD_path.master_destroy_path_segment then
                AD_path.master_destroy_path_segment(s)
              end
              if convoy_data.master_renderings then
                for idx = #convoy_data.master_renderings, 1, -1 do
                  if convoy_data.master_renderings[idx] == s then
                    table.remove(convoy_data.master_renderings, idx)
                    break
                  end
                end
              end
            end
          end
        end
        convoy_data.patrol_leg_renderings[tgt_idx] = {}
      end

      for k = 2, #new_trunk_segment do
        local is_last = (k == #new_trunk_segment)
        local opt = {
          is_loop_waypoint = (convoy_data.is_patrol == true) and is_last or false,
          is_queue_waypoint = (not convoy_data.is_patrol) and is_last or false,
        }
        if is_closing and is_last then
          opt.skip_dot = true
        end
        local seg_idx = AD_path.append_convoy_trunk_segment(convoy_data, new_trunk_segment[k - 1].position, new_trunk_segment[k], leader_ent.surface, leader_ent.force, opt)
        new_trunk_segment[k].trunk_seg_idx = seg_idx
        if convoy_data.is_patrol and tgt_idx and seg_idx and convoy_data.trunk_segments and convoy_data.trunk_segments[seg_idx] then
          table.insert(convoy_data.patrol_leg_renderings[tgt_idx], convoy_data.trunk_segments[seg_idx])
        end
      end

      if convoy_data.is_patrol and tgt_idx then
        local c_net_id = "c_" .. tostring(convoy_data.id)
        local net = mod.waypoint_networks and mod.waypoint_networks[c_net_id]
        if net and net.nodes and convoy_data.patrol_targets then
          local prev_idx = (tgt_idx == 1) and #convoy_data.patrol_targets or (tgt_idx - 1)
          local prev_wpt = convoy_data.patrol_targets[prev_idx]
          local prev_nid = prev_wpt and prev_wpt.id
          local prev_node = prev_nid and net.nodes[prev_nid]
          if prev_node and prev_node.renders and prev_node.renders.edge_seg then
            if AD_path and AD_path.master_destroy_path_segment then
              AD_path.master_destroy_path_segment(prev_node.renders.edge_seg)
            end
            prev_node.renders.edge_seg = nil
          end
        end
      end

      if convoy_data.is_patrol and tgt_idx and AD_path and AD_path.splice_patrol_leg and convoy_data.master_path then
        local m_tail_count = #new_trunk_segment - master_start_k + 1
        convoy_data.master_path = AD_path.splice_patrol_leg(
          convoy_data.master_path, tgt_idx, new_trunk_segment, m_tail_count, data.order and data.order.waypoint_id
        )
      end
    end

    if is_closing or (convoy_data.is_patrol and data.order and data.order.target_idx == 1 and convoy_data.patrol_finalized) then
      convoy_data.patrol_closed = true
    end

    local is_target_changed = not convoy_data.target or not data.target or (convoy_data.target.x ~= data.target.x or convoy_data.target.y ~= data.target.y)
    convoy_data.throat_out = throat_fork
    convoy_data.target = data.target
    convoy_data.layout_applied = false
    if is_target_changed then
      convoy_data.formation_ready = nil
    end
    convoy_data.compacted_scout = compacted
    convoy_data.b1_idx = c1_idx

    local selected_vehicles = {}
    for _, vid in ipairs(convoy_data.vehicles) do
      local vst = mod.vehicles[vid]
      if vst and vst.entity and vst.entity.valid then
        table.insert(selected_vehicles, { state = vst, vehicle = vst.entity })
      end
    end

    local metrics = Layout and Layout.calculate_group_metrics and Layout.calculate_group_metrics(selected_vehicles, data.target, { p = convoy_data.player_index })
    local new_dest_slots = (convoy.calculate_destination_slots and convoy.calculate_destination_slots(selected_vehicles, data.target, metrics)) or {}
    if throat_fork and #new_dest_slots > 1 then
      table.sort(new_dest_slots, function(slot_a, slot_b)
        return dist(slot_a, throat_fork) > dist(slot_b, throat_fork)
      end)
    end
    if is_target_changed or not convoy_data.formation_ready or not (convoy_data.destination_slots and #convoy_data.destination_slots >= #selected_vehicles) then
      convoy_data.destination_slots = new_dest_slots
    end

    local leader_id = convoy_data.leader_id or (convoy_data.vehicles and convoy_data.vehicles[1])
    local leader_st = leader_id and mod.vehicles and mod.vehicles[leader_id]
    local is_departing = leader_st and leader_st.initial_departure_delay and (leader_st.initial_departure_delay > game.tick)
    local is_queue_active = convoy_data.is_queue_order or (convoy_data.order_queue and #convoy_data.order_queue > 0) or is_departing or (convoy_data.last_queue_click_tick and (game.tick - convoy_data.last_queue_click_tick < 60))
    local form_task_id = "convoy_form_" .. tostring(convoy_data.id)
    local form_task_active = mod.formation_tasks and mod.formation_tasks[form_task_id]
    if not is_intermediate and not is_queue_active and not form_task_active and not convoy_data.formation_ready and AD_player and AD_player.queue_convoy_formation_task and convoy_data.surface and #selected_vehicles > 0 then
      AD_player.queue_convoy_formation_task(convoy_data.id, selected_vehicles, data.target, convoy_data.surface, convoy_data.player_index, nil)
    end
    if not is_intermediate and not is_queue_active then
      local click_age = convoy_data.last_queue_click_tick and (game.tick - convoy_data.last_queue_click_tick) or 999
      local min_idle = (convoy_data.is_queue_order or is_departing) and 60 or 30
      if not is_departing and click_age >= min_idle and convoy.apply_final_parking_layout then
        convoy.apply_final_parking_layout(convoy_data)
      end
    end

    for idx, sv in ipairs(selected_vehicles) do
      local v_state = sv.state
      local v_entity = sv.vehicle

      local current_slots = convoy_data.destination_slots or new_dest_slots
      local my_slot = (not is_intermediate and current_slots[idx]) or data.target
      v_state.convoy_slot = not is_intermediate and my_slot or nil
      v_state.last_target_goal = my_slot

      if v_state.convoy_status == "waiting_departure" or v_state.convoy_status == "waiting_launch_turn" or v_state.convoy_status == "waiting_entry_path" then
        
        v_state.entry_goal = convoy_data.throat_in
        v_state.goal = data.target
        v_state.saved_main_goal = data.target
      else
        local updated_path = {}
        for _, pt in ipairs(v_state.path or {}) do
          table.insert(updated_path, pt)
        end

        local seg_start_k = 1
        if #updated_path > 0 and #new_trunk_segment > 0 then
          local last_u = updated_path[#updated_path].position
          local first_seg = new_trunk_segment[1].position
          if last_u and first_seg and dist_sq(last_u, first_seg) < 0.25 then
            seg_start_k = 2
          end
        end

        for k = seg_start_k, #new_trunk_segment do
          local pt = new_trunk_segment[k]
          local seg_idx = pt.trunk_seg_idx
          if seg_idx and convoy_data.trunk_segments and convoy_data.trunk_segments[seg_idx] then
            local entry = convoy_data.trunk_segments[seg_idx]
            if entry.expected_vehicles then
              entry.expected_vehicles[v_state.id] = true
            end
          end
          table.insert(updated_path, {
            position = { x = pt.position.x, y = pt.position.y },
            is_trunk = (seg_idx ~= nil),
            is_loop_waypoint = pt.is_loop_waypoint,
            is_queue_waypoint = pt.is_queue_waypoint,
            waypoint_idx = pt.waypoint_idx,
            waypoint_id = pt.waypoint_id,
            convoy_id = convoy_data.id,
            trunk_seg_idx = seg_idx,
          })
        end

        if convoy_data.is_patrol and tgt_idx and AD_path and AD_path.splice_patrol_leg then
          local v_tail_count = #new_trunk_segment - seg_start_k + 1
          updated_path = AD_path.splice_patrol_leg(
            updated_path, tgt_idx, new_trunk_segment, v_tail_count, data.order and data.order.waypoint_id, convoy_data, v_state.id
          )
        end

        v_state.goal = data.target
        v_state.path = updated_path
        v_state.path_index = 1
        v_state.convoy_status = "cruising"
        v_state.is_driving = true

        local is_spider = v_state.is_spider or (v_entity and v_entity.valid and v_entity.type == "spider-vehicle")
        if is_spider and AD_vehicle and AD_vehicle.sync_spider_autopilot then
          AD_vehicle.sync_spider_autopilot(v_state, v_entity)
        end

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

    if has_more_queued then
      convoy.request_next_trunk_extension(convoy_data)
    elseif convoy_data.is_patrol and convoy_data.patrol_finalized and convoy.replenish_convoy_patrol_buffer then
      convoy.replenish_convoy_patrol_buffer(convoy_data)
    end
  end

  
  
  
  
  convoy.replenish_convoy_patrol_buffer = function(convoy_data)
    if not (convoy_data and convoy_data.is_patrol and convoy_data.patrol_finalized and convoy_data.patrol_targets and #convoy_data.patrol_targets >= 2) then
      return
    end
    if convoy_data.is_replenishing_patrol then return end
    convoy_data.is_replenishing_patrol = true

    local n = #convoy_data.patrol_targets
    local target_legs = n + 2

    local leader_id = convoy_data.leader_id or (convoy_data.vehicles and convoy_data.vehicles[1])
    local leader_st = leader_id and mod.vehicles and mod.vehicles[leader_id]
    local legs_in_path = 0
    if leader_st and leader_st.path and #leader_st.path > 0 then
      for _, pt in ipairs(leader_st.path) do
        if pt.is_loop_waypoint then
          legs_in_path = legs_in_path + 1
        end
      end
    end

    local queued_count = (convoy_data.order_queue and #convoy_data.order_queue) or 0
    local in_flight = convoy_data.waiting_extension_path and 1 or 0
    local total_legs_ahead = legs_in_path + queued_count + in_flight

    local legs_needed = target_legs - total_legs_ahead
    if legs_needed <= 0 then
      convoy_data.is_replenishing_patrol = nil
      return
    end

    convoy_data.order_queue = convoy_data.order_queue or {}
    local cycle_idx = convoy_data.patrol_cycle_idx or n

    for i = 1, legs_needed do
      cycle_idx = (cycle_idx % n) + 1
      local next_pt = convoy_data.patrol_targets[cycle_idx]
      local is_closing = (cycle_idx == 1 and not convoy_data.patrol_closed) and true or nil
      table.insert(convoy_data.order_queue, {
        target = { x = next_pt.x, y = next_pt.y },
        target_idx = cycle_idx,
        waypoint_id = next_pt.id or cycle_idx,
        is_loop_leg = true,
        is_closing_leg = is_closing,
        created_tick = game.tick
      })
    end
    convoy_data.patrol_cycle_idx = cycle_idx

    if convoy_data.status == "cruising" and not convoy_data.waiting_extension_path then
      convoy.request_next_trunk_extension(convoy_data)
    end
    convoy_data.is_replenishing_patrol = nil
  end

  convoy.append_order_to_convoy = function(convoy_id, target, event, p, player, chunk_exists, chunk_pos, s, x, y, is_loop)
    local convoy_data = mod.active_convoys and mod.active_convoys[convoy_id]
    if not convoy_data or convoy_data.is_follow_convoy then return false end

    local leader_id = convoy_data.leader_id
    local leader_v = leader_id and mod.vehicles and mod.vehicles[leader_id]
    local leader_ent = leader_v and leader_v.entity
    local mtype = leader_ent and AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(leader_ent) or "ground"
    if mtype == "water" and Validator and Validator.find_nearest_shore_water_pos and not Validator.is_water_tile(event.surface, target) then
      local shore_target = Validator.find_nearest_shore_water_pos(event.surface, target, leader_ent)
      if shore_target then
        target = shore_target
      end
    end

    local next_wpt = nil
    if is_loop then
      convoy_data.is_patrol = true
      convoy_data.last_patrol_click_tick = game.tick
      convoy_data.patrol_player_index = p
      convoy_data.patrol_targets = convoy_data.patrol_targets or {}
      local c_net_id = "c_" .. tostring(convoy_data.id)
      local surf = (leader_ent and leader_ent.valid and leader_ent.surface) or (player and player.valid and player.surface)
      local f = (leader_ent and leader_ent.valid and leader_ent.force) or (player and player.valid and player.force)
      if #convoy_data.patrol_targets == 0 and convoy_data.target then
        local first_wpt = { x = convoy_data.target.x, y = convoy_data.target.y, is_loop_waypoint = true }
        if AD_path and AD_path.master_create_node then
          local nid, node = AD_path.master_create_node(c_net_id, surf, f, first_wpt, nil, { is_patrol = true })
          first_wpt = node or first_wpt
          first_wpt.id = nid or first_wpt.id
        elseif AD_path and AD_path.ensure_waypoint_model then
          first_wpt = AD_path.ensure_waypoint_model(first_wpt, convoy_data)
        end
        table.insert(convoy_data.patrol_targets, first_wpt)
      end
      next_wpt = { x = target.x, y = target.y, is_loop_waypoint = true }
      if AD_path and AD_path.master_create_node then
        local nid, node = AD_path.master_create_node(c_net_id, surf, f, next_wpt, nil, { is_patrol = true })
        next_wpt = node or next_wpt
        next_wpt.id = nid or next_wpt.id
        local prev_wpt = convoy_data.patrol_targets[#convoy_data.patrol_targets]
        if prev_wpt and prev_wpt.id and nid and AD_path.master_link_nodes then
          AD_path.master_link_nodes(c_net_id, prev_wpt.id, nid, { is_patrol = true })
        end
      elseif AD_path and AD_path.ensure_waypoint_model then
        next_wpt = AD_path.ensure_waypoint_model(next_wpt, convoy_data)
      end
      table.insert(convoy_data.patrol_targets, next_wpt)
      convoy_data.patrol_cycle_idx = #convoy_data.patrol_targets
      convoy_data.target_waypoint_id = next_wpt.id
      if AD_path and AD_path.master_bind_convoy_target and convoy_data.patrol_targets[1] then
        AD_path.master_bind_convoy_target(convoy_data.id, c_net_id, convoy_data.patrol_targets[1].id)
      end

      for _, vid in ipairs(convoy_data.vehicles or {}) do
        local vst = mod.vehicles[vid]
        if vst then
          vst.is_patrol = true
          vst.last_patrol_click_tick = game.tick
          vst.patrol_player_index = p
        end
      end
    else
      convoy_data.is_queue_order = true
      convoy_data.last_queue_click_tick = game.tick
      for _, vid in ipairs(convoy_data.vehicles or {}) do
        local vst = mod.vehicles[vid]
        if vst then
          vst.is_queue_order = true
          vst.last_queue_click_tick = game.tick
        end
      end

      local leader_st = leader_id and mod.vehicles and mod.vehicles[leader_id]
      if leader_st and leader_st.initial_departure_delay and leader_st.initial_departure_delay > game.tick then
        leader_st.initial_departure_delay = math.max(leader_st.initial_departure_delay, game.tick + 60)
      end
    end

    convoy_data.order_queue = convoy_data.order_queue or {}
    table.insert(convoy_data.order_queue, {
      target = { x = target.x, y = target.y },
      target_idx = is_loop and (convoy_data.patrol_targets and #convoy_data.patrol_targets) or nil,
      waypoint_id = is_loop and next_wpt and next_wpt.id or nil,
      event = event,
      player_index = p,
      is_loop_leg = is_loop,
      created_tick = game.tick
    })

    if p and mod.player_click_renderings and mod.player_click_renderings[p] then
      for _, rid in ipairs(mod.player_click_renderings[p]) do
        if rid and rid.valid then rid:destroy() end
      end
      mod.player_click_renderings[p] = {}
    end

    convoy_data.layout_applied = false
    convoy_data.pending_layout_queue = nil

    for _, vid in ipairs(convoy_data.vehicles or {}) do
      local vst = mod.vehicles[vid]
      if vst then
        vst.convoy_slot = nil
        if AD_path and AD_path.remove_target_rendering then
          AD_path.remove_target_rendering(vid)
        end
      end
    end

    mod.player_click_renderings = mod.player_click_renderings or {}
    if p and mod.player_click_renderings[p] then
      for _, rid in ipairs(mod.player_click_renderings[p]) do
        if rid and rid.valid then rid:destroy() end
      end
      mod.player_click_renderings[p] = {}
    end

    if convoy_data.is_patrol and convoy_data.patrol_finalized and #convoy_data.patrol_targets >= 2 and convoy.replenish_convoy_patrol_buffer then
      convoy.replenish_convoy_patrol_buffer(convoy_data)
    elseif convoy_data.status == "cruising" and not convoy_data.waiting_extension_path then
      convoy.request_next_trunk_extension(convoy_data)
    end

    return true
  end

  
  
  
  convoy.finalize_convoy_patrol = function(convoy_data)
    if not (convoy_data and convoy_data.is_patrol and not convoy_data.patrol_finalized) then return false end
    local targets = convoy_data.patrol_targets
    if not (targets and #targets >= 2) then
      convoy_data.patrol_finalized = true
      return false
    end

    convoy_data.patrol_finalized = true
    for _, vid in ipairs(convoy_data.vehicles or {}) do
      local vst = mod.vehicles and mod.vehicles[vid]
      if vst then
        vst.patrol_finalized = true
      end
    end

    local c_net_id = "c_" .. tostring(convoy_data.id)
    local first_pt = targets[1]
    local last_pt = targets[#targets]
    if c_net_id and first_pt and last_pt and first_pt.id and last_pt.id and AD_path and AD_path.master_link_nodes then
      AD_path.master_link_nodes(c_net_id, last_pt.id, first_pt.id, { is_patrol = true })
    end

    if convoy.replenish_convoy_patrol_buffer then
      convoy.replenish_convoy_patrol_buffer(convoy_data)
    end
    return true
  end

  convoy.check_vehicle_departure = function(state, vehicle)
    if not (state and state.drive_mode == "convoy" and state.convoy_status == "waiting_departure") then
      return false
    end

    local convoy_id = state.convoy_id
    local convoy_data = mod.active_convoys and mod.active_convoys[convoy_id]
    if not (convoy_data and convoy_data.throat_in) then
      return false
    end

    
    if state.departure_tick and game.tick < state.departure_tick then
      return false
    end

    
    if state.yield_to_vehicle_id then
      local p_state = mod.vehicles and mod.vehicles[state.yield_to_vehicle_id]
      local p_entity = p_state and p_state.entity
      if p_state and p_entity and p_entity.valid then
        
        if p_state.convoy_status == "waiting_departure" or p_state.convoy_status == "waiting_master_path" or p_state.convoy_status == "waiting_entry_path" or not p_state.departed then
          return false
        end
        
        local d_sq = dist_sq(vehicle.position, p_entity.position)
        if d_sq < 36.0 then
          return false
        end
      end
    end

    
    if convoy.launch_vehicle_stitched_route then
      convoy.launch_vehicle_stitched_route(state, vehicle, convoy_data)
      return true
    end

    return false
  end

  convoy.check_launch_release = function(state, vehicle)
    if not (state and state.drive_mode == "convoy" and state.convoy_id) then return end

    local convoy_data = mod.active_convoys and mod.active_convoys[state.convoy_id]
    if not (convoy_data and convoy_data.throat_in) then return end

    
    local is_queue_active = convoy_data.is_queue_order and (
      (convoy_data.order_queue and #convoy_data.order_queue > 0) or
      (convoy_data.last_queue_click_tick and (game.tick - convoy_data.last_queue_click_tick < 60))
    )
    local leader_waiting = (state.initial_departure_delay and state.initial_departure_delay > game.tick)
    if not convoy_data.layout_applied and not convoy_data.is_patrol and not is_queue_active and not leader_waiting and (not convoy_data.order_queue or #convoy_data.order_queue == 0) then
      local leader_id = convoy_data.leader_id or (convoy_data.vehicles and convoy_data.vehicles[1])
      if state.id == leader_id then
        local last_check = convoy_data._last_layout_check_tick or 0
        local check_interval = (convoy_data._near_goal and 2) or 10
        if (game.tick - last_check) >= check_interval then
          convoy_data._last_layout_check_tick = game.tick
          local leader_st = mod.vehicles and mod.vehicles[leader_id]
          local leader_ent = leader_st and leader_st.entity
          if leader_st and leader_ent and leader_ent.valid and leader_st.path and #leader_st.path > 0 then
            local rem_len = dist(leader_ent.position, leader_st.path[1].position)
            for k = 1, #leader_st.path - 1 do
              rem_len = rem_len + dist(leader_st.path[k].position, leader_st.path[k + 1].position)
            end
            local spare_margin = (convoy_data.spacing or 4.0) * 2.5
            local target_b1_dist = math.max(25.0, (convoy_data.max_dest_radius or 6.0) + spare_margin + 6.0)
            local target_c1_dist = target_b1_dist + 15.0
            if rem_len <= (target_c1_dist + 20.0) then
              convoy_data._near_goal = true
            end
            local should_apply = convoy_data.is_queue_order or (rem_len <= target_c1_dist or #leader_st.path <= 2)
            if should_apply and convoy.apply_final_parking_layout then
              convoy.apply_final_parking_layout(convoy_data)
            end
          end
        end
      end
    end

    
    if convoy_data.is_patrol and convoy_data.patrol_finalized and convoy_data.patrol_targets and #convoy_data.patrol_targets >= 2 then
      local leader_id = convoy_data.leader_id or (convoy_data.vehicles and convoy_data.vehicles[1])
      if state.id == leader_id then
        local last_tick = convoy_data.last_patrol_replenish_tick or 0
        if (game.tick - last_tick) >= 30 then
          convoy_data.last_patrol_replenish_tick = game.tick
          if convoy.replenish_convoy_patrol_buffer then
            convoy.replenish_convoy_patrol_buffer(convoy_data)
          end
        end
      end
    end

    convoy_data.cleared_vehicles = convoy_data.cleared_vehicles or {}

    if not convoy_data.cleared_vehicles[state.id] then
      local d_to_a1 = dist(vehicle.position, convoy_data.throat_in)
      local cleared_a1 = false

      local min_clear_dist = 4.0
      if AD_vehicle and AD_vehicle.master_get_vehicle_buffer then
        local v_buf, _, v_sz = AD_vehicle.master_get_vehicle_buffer(vehicle, state)
        min_clear_dist = (v_sz or 2.0) + (v_buf or 1.2) + 0.5
      end

      if state.path then
        local has_a1_wp = false
        for _, wp in ipairs(state.path) do
          if wp.is_throat_in then
            has_a1_wp = true
            break
          end
        end
        if not has_a1_wp and d_to_a1 >= min_clear_dist then
          cleared_a1 = true
        end
      end

      local timed_out = (game.tick - (state.departed or game.tick)) > 360
      local far_ahead = (d_to_a1 > 14.0 and state.departed and (game.tick - state.departed) > 60)

      if cleared_a1 or timed_out or far_ahead then
        convoy_data.cleared_vehicles[state.id] = true
        convoy_data.cleared_count = (convoy_data.cleared_count or 0) + 1
        convoy_data.in_transit_count = math.max(0, (convoy_data.in_transit_count or 1) - 1)
      end
    end

    local last_rel = convoy_data.last_release_tick or 0
    if (game.tick - last_rel) < 60 then
      return
    end

    local queue = convoy_data.launch_queue
    if not (queue and #queue > 0) then
      return
    end

    local in_transit = convoy_data.in_transit_count or 0
    local max_allowed_in_transit = 3

    while in_transit < max_allowed_in_transit and #queue > 0 do
      local next_vid = queue[1]
      local next_st = mod.vehicles and mod.vehicles[next_vid]
      if next_st and next_st.entity and next_st.entity.valid then
        local next_ent = next_st.entity
        local is_spider = next_st.is_spider or (next_ent and next_ent.valid and next_ent.type == "spider-vehicle")
        local is_flying = (AD_vehicle and AD_vehicle.is_flying_vehicle and AD_vehicle.is_flying_vehicle(next_ent)) or false

        
        if not next_st.path or #next_st.path == 0 then
          if next_st.convoy_status ~= "waiting_entry_path" and not next_st.is_awaiting_engine_path and not next_st.is_awaiting_queue then
            next_st.entry_goal = convoy_data.throat_in
            next_st.convoy_status = "waiting_entry_path"
            if AD_path and AD_path.request_path then
              AD_path.request_path(next_st)
            end
          end
          break
        end

        if next_st.convoy_status == "waiting_entry_path" then
          break
        end

        table.remove(queue, 1)
        convoy_data.in_transit_count = in_transit + 1
        in_transit = in_transit + 1
        convoy_data.last_release_tick = game.tick

        next_st.convoy_status = "cruising"
        next_st.convoy_group_id = convoy_data.id
        next_st.is_driving = true
        next_st.initial_departure_delay = nil
        next_st.departed = game.tick
        if is_spider and AD_vehicle and AD_vehicle.sync_spider_autopilot then
          AD_vehicle.sync_spider_autopilot(next_st, next_ent)
        end
        if AD_driving and AD_driving.convoy and AD_driving.convoy.precalculate_exit_path then
          AD_driving.convoy.precalculate_exit_path(convoy_data, next_st, next_ent)
        end
        if not is_spider and not is_flying then
          AD_vehicle.notify(next_st, {"AUTODRIVE-messages.driving"})
          break
        end
      else
        table.remove(queue, 1)
      end
    end
  end

  convoy.handle_convoy_arrival = function(state, vehicle)
    local convoy_id = state.convoy_id
    local convoy_data = mod.active_convoys and mod.active_convoys[convoy_id]
    if not convoy_data then return end

    
    local is_queue_active = convoy_data.is_queue_order and (
      (convoy_data.order_queue and #convoy_data.order_queue > 0) or
      (convoy_data.last_queue_click_tick and (game.tick - convoy_data.last_queue_click_tick < 60))
    )
    if not convoy_data.layout_applied and not convoy_data.is_patrol and not is_queue_active and (not convoy_data.order_queue or #convoy_data.order_queue == 0) then
      if convoy.apply_final_parking_layout then
        convoy.apply_final_parking_layout(convoy_data)
      end
    end

    convoy_data.arrived_vehicles = convoy_data.arrived_vehicles or {}
    convoy_data.arrived_vehicles[state.id] = true

    
    state.convoy_id = nil
    state.convoy_status = nil
    state.convoy_leader = nil
    state.convoy_front = nil
    state.convoy_rear = nil
    state.convoy_slot = nil
    state.yield_to_vehicle_id = nil
    state.departure_tick = nil
    state.drive_mode = "goto_point"
    state.path = nil
    state.goal = nil
    state.is_driving = false
    state.arrived = state.arrived or game.tick
    state.cleanup_after_tick = game.tick + 60
    state.touch_push_ticks = nil
    state.hot_aura_ticks = nil
    state.aura_override_ticks = nil
    if state.entity and state.entity.valid then
      if not (state.is_spider or state.entity.type == "spider-vehicle") then
        state.entity.speed = 0
      end
      if AD_driving and AD_driving.master_hold_vehicle_stop then
        AD_driving.master_hold_vehicle_stop(state, state.entity, true)
      end
    end
    if AD_path and AD_path.remove_path_rendering then
      AD_path.remove_path_rendering(state)
    end
    if AD_path and AD_path.remove_target_rendering then
      AD_path.remove_target_rendering(state)
    end

    local all_arrived = true
    for _, vid in ipairs(convoy_data.vehicles) do
      if not convoy_data.arrived_vehicles[vid] then
        local st = mod.vehicles and mod.vehicles[vid]
        if not (st and st.entity and st.entity.valid) then
          convoy_data.arrived_vehicles[vid] = true
        else
          local is_near = not st.path or #st.path == 0 or (#st.path == 1 and st.convoy_slot and dist(st.entity.position, st.convoy_slot) <= 4.0)
          local is_standing = is_near and math.abs(st.entity.speed or 0) < 0.05
          if is_standing or st.arrived then
            convoy_data.arrived_vehicles[vid] = true
          else
            all_arrived = false
            break
          end
        end
      end
    end

    if all_arrived then
      if convoy_data.is_patrol and convoy_data.patrol_targets and #convoy_data.patrol_targets >= 2 then
        if not convoy_data.patrol_finalized and convoy.finalize_convoy_patrol then
          convoy.finalize_convoy_patrol(convoy_data)
        end
        AD.writeDebug("Convoy %s patrol loop arrival check: replenishing buffer...", {convoy_id})
        convoy_data.arrived_vehicles = {}
        if convoy.replenish_convoy_patrol_buffer then
          convoy.replenish_convoy_patrol_buffer(convoy_data)
        end
        return
      end

      AD.writeDebug("Convoy %s has completely arrived at final destination! Cleaning up convoy tracking.", {convoy_id})
      if AD_path and AD_path.master_destroy_network then
        AD_path.master_destroy_network("c_" .. tostring(convoy_id))
      end
      if AD_path and AD_path.cleanup_wait_waypoints then
        AD_path.cleanup_wait_waypoints(convoy_data)
      end
      if AD_path and AD_path.clear_convoy_trunk then
        AD_path.clear_convoy_trunk(convoy_data)
      end
      for _, vid in ipairs(convoy_data.vehicles) do
        local st = mod.vehicles and mod.vehicles[vid]
        if st then
          st.convoy_id = nil
          st.convoy_status = nil
          st.convoy_leader = nil
          st.convoy_front = nil
          st.convoy_rear = nil
          st.convoy_slot = nil
          st.drive_mode = "goto_point"
          st.path = nil
          st.goal = nil
          st.is_driving = false
          st.arrived = st.arrived or game.tick
          st.cleanup_after_tick = game.tick + 60
          st.touch_push_ticks = nil
          st.hot_aura_ticks = nil
          st.aura_override_ticks = nil
          if st.entity and st.entity.valid then
            if not (st.is_spider or st.entity.type == "spider-vehicle") then
              st.entity.speed = 0
            end
            if AD_driving and AD_driving.master_hold_vehicle_stop then
              AD_driving.master_hold_vehicle_stop(st, st.entity, true)
            end
          end
          if AD_path and AD_path.remove_path_rendering then
            AD_path.remove_path_rendering(st)
          end
          if AD_path and AD_path.remove_target_rendering then
            AD_path.remove_target_rendering(st)
          end
        end
      end
      mod.active_convoys[convoy_id] = nil
    end
  end

  convoy.handle_convoy_vehicle_loss = function(dead_v_id, convoy_id)
    local convoy_data = mod.active_convoys and mod.active_convoys[convoy_id]
    if not convoy_data then return end

    local new_vehicles = {}
    local dead_idx = nil
    for idx, vid in ipairs(convoy_data.vehicles) do
      if vid == dead_v_id then
        dead_idx = idx
      else
        table.insert(new_vehicles, vid)
      end
    end
    convoy_data.vehicles = new_vehicles

    if #new_vehicles == 0 then
      if AD_path and AD_path.master_destroy_network then
        AD_path.master_destroy_network("c_" .. tostring(convoy_id))
      end
      if AD_path and AD_path.cleanup_wait_waypoints then
        AD_path.cleanup_wait_waypoints(convoy_data)
      end
      if AD_path and AD_path.clear_convoy_trunk then
        AD_path.clear_convoy_trunk(convoy_data)
      end
      mod.active_convoys[convoy_id] = nil
      return
    end

    for idx, vid in ipairs(new_vehicles) do
      local st = mod.vehicles[vid]
      if st then
        st.convoy_index = idx
        st.convoy_front = (idx > 1) and new_vehicles[idx - 1] or nil
        st.convoy_rear = (idx < #new_vehicles) and new_vehicles[idx + 1] or nil
        st.convoy_leader = convoy_data.leader_id
        if convoy_data.destination_slots and convoy_data.destination_slots[idx] then
          st.convoy_slot = convoy_data.destination_slots[idx]
        end
      end
    end

    if dead_idx == 1 then
      convoy_data.leader_id = new_vehicles[1]
      local new_leader_st = mod.vehicles[new_vehicles[1]]
      if new_leader_st then
        new_leader_st.convoy_index = 1
        new_leader_st.convoy_front = nil
        new_leader_st.convoy_leader = new_vehicles[1]
        new_leader_st.convoy_status = "cruising"
        new_leader_st.is_driving = true
      end
      for idx, vid in ipairs(new_vehicles) do
        local st = mod.vehicles[vid]
        if st then
          st.convoy_leader = new_vehicles[1]
        end
      end
      if convoy_data.is_patrol and convoy.replenish_convoy_patrol_buffer then
        convoy_data.is_replenishing_patrol = nil
        convoy_data.waiting_extension_path = nil
        convoy.replenish_convoy_patrol_buffer(convoy_data)
      end
      AD.writeDebug("Convoy %s leader detached! Promoted vehicle %s as new leader.", {convoy_id, new_vehicles[1]})
    end

    if convoy_data.arrived_vehicles then
      convoy_data.arrived_vehicles[dead_v_id] = nil
    end

    if convoy_data.launch_queue then
      for i = #convoy_data.launch_queue, 1, -1 do
        if convoy_data.launch_queue[i] == dead_v_id then
          table.remove(convoy_data.launch_queue, i)
        end
      end
    end
  end

end
