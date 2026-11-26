return function(common_path)
  
  
  
  
  

  common_path.invalidate_loop_cache = function(state)
    if not state then return end
    state.loop_cache = nil
    state.loop_round = nil
  end

  
  
  
  
  common_path.ensure_waypoint_model = function(wpt, container, surface, force)
    if not wpt then return nil end
    local net_id = nil
    if container then
      if container.convoy_id then
        net_id = "c_" .. tostring(container.convoy_id)
      elseif container.vehicles or (type(container.id) == "string" and container.id:find("^convoy_")) then
        net_id = "c_" .. tostring(container.id)
      else
        local vid = container.id or (container.entity and container.entity.valid and container.entity.unit_number)
        if vid then
          net_id = "v_" .. tostring(vid)
        end
      end
    end

    local surf = surface or (container and (container.surface or (container.entity and container.entity.valid and container.entity.surface)))
    local f = force or (container and (container.force or (container.entity and container.entity.valid and container.entity.force)))

    local is_p = (wpt.persistent == true) or (wpt.is_loop_waypoint == true)
    if wpt.persistent == false or wpt.is_loop_waypoint == false then
      is_p = false
    end
    if net_id and common_path.master_create_node then
      local nid, node = common_path.master_create_node(net_id, surf, f, wpt, nil, {
        is_patrol = is_p,
        persistent = is_p,
        node_id = wpt.id,
        skip_dot = not is_p,
      })
      if node then
        wpt.id = nid or wpt.id
        wpt.network_id = net_id
        wpt.persistent = is_p
        wpt.is_loop_waypoint = is_p
        node.persistent = is_p
        node.is_loop_waypoint = is_p
        if node.renders then
          wpt.render_dot_game = node.renders.dot_game
          wpt.render_dot_chart = node.renders.dot_chart
        end
        return node
      end
    end
    wpt.persistent = is_p
    wpt.is_loop_waypoint = is_p
    return wpt
  end

  common_path.normalize_waypoint = function(spot, options, container, surface, force)
    if not spot then return nil end
    options = options or {}
    local is_p = false
    if options.persistent ~= nil then
      is_p = (options.persistent == true)
    elseif options.is_patrol ~= nil then
      is_p = (options.is_patrol == true)
    elseif options.is_loop_waypoint ~= nil then
      is_p = (options.is_loop_waypoint == true)
    elseif spot.persistent ~= nil then
      is_p = (spot.persistent == true)
    elseif spot.is_loop_waypoint ~= nil then
      is_p = (spot.is_loop_waypoint == true)
    end

    local wpt = {
      x = spot.x,
      y = spot.y,
      id = options.id or spot.id,
      persistent = is_p,
      is_loop_waypoint = is_p,
      network_id = options.network_id or spot.network_id
    }

    if common_path.ensure_waypoint_model then
      local node = common_path.ensure_waypoint_model(wpt, container, surface, force)
      if node then
        node.persistent = is_p
        node.is_loop_waypoint = is_p
        return node
      end
    end
    return wpt
  end

  common_path.get_waypoint_by_id = function(container, id)
    if not (container and id) then return nil end
    local net_id = (container.convoy_id and ("c_" .. tostring(container.convoy_id)))
                or (container.id and ("v_" .. tostring(container.id)))
                or (container.entity and container.entity.valid and ("v_" .. tostring(container.entity.unit_number)))
    if net_id and common_path.master_get_node then
      local node = common_path.master_get_node(net_id, id)
      if node then return node end
    end
    if container.waypoints_by_id and container.waypoints_by_id[id] then
      return container.waypoints_by_id[id]
    end
    local list = container.loop_waypoints or container.patrol_spots or container.patrol_targets
    if list and #list > 0 then
      for _, w in ipairs(list) do
        if w.id == id then
          return w
        end
      end
    end
    return nil
  end

  common_path.add_loop_waypoint = function(state, vehicle, spot, surface)
    if not (state and vehicle and vehicle.valid and spot) then return false end

    local surf = surface or vehicle.surface
    local f = vehicle.force or "player"
    local vid = state.id or (vehicle and vehicle.valid and vehicle.unit_number)
    local net_id = vid and ("v_" .. tostring(vid))

    state.is_patrol = true
    state.last_patrol_click_tick = game.tick
    state.loop_waypoints = state.loop_waypoints or {}

    
    if #state.loop_waypoints == 0 then
      local wpt1 = common_path.normalize_waypoint
        and common_path.normalize_waypoint(spot, { persistent = true, is_patrol = true }, state, surf, f)
        or { x = spot.x, y = spot.y, persistent = true, is_loop_waypoint = true, network_id = net_id }
      table.insert(state.loop_waypoints, wpt1)
      state.patrol_spots = state.loop_waypoints
      state.loop_index = 1
      state.target_waypoint_id = wpt1.id
      state.patrol_tail_idx = 1
      if vid and common_path.master_bind_vehicle_target and wpt1.id then
        common_path.master_bind_vehicle_target(vid, net_id, wpt1.id)
      end
      return true
    end

    
    local last_pt = state.loop_waypoints[#state.loop_waypoints]
    if last_pt then
      local d_last = math.sqrt((spot.x - last_pt.x)^2 + (spot.y - last_pt.y)^2)
      if d_last < 2.0 then
        return true
      end
    end

    local new_wpt = common_path.normalize_waypoint
      and common_path.normalize_waypoint(spot, { persistent = true, is_patrol = true }, state, surf, f)
      or { x = spot.x, y = spot.y, persistent = true, is_loop_waypoint = true, network_id = net_id }
    table.insert(state.loop_waypoints, new_wpt)
    state.patrol_spots = state.loop_waypoints
    state.loop_index = state.loop_index or 1

    if net_id and last_pt and last_pt.id and new_wpt.id and common_path.master_link_nodes then
      common_path.master_link_nodes(net_id, last_pt.id, new_wpt.id, { is_patrol = true })
    end
    if vid and common_path.master_bind_vehicle_target and state.loop_waypoints[state.loop_index or 1] then
      common_path.master_bind_vehicle_target(vid, net_id, state.loop_waypoints[state.loop_index or 1].id)
    end

    
    if not state.is_driving and (not state.path or #state.path == 0) and not state.is_awaiting_engine_path then
      local next_pt = state.loop_waypoints[state.loop_index] or state.loop_waypoints[1]
      state.goal = next_pt
      state.last_target_goal = next_pt
      state.active_destination = next_pt
      state.arrived = nil
      state.is_driving = true
      state.patrol_tail_idx = state.loop_index or 1
      if common_path.render_target then
        common_path.render_target(state)
      end
      local bbox = common_path.master_get_expanded_bounding_box and common_path.master_get_expanded_bounding_box(vehicle, state)
      common_path.request_path(state, bbox)
    elseif #state.loop_waypoints >= 2 then
      if state.patrol_finalized then
        if common_path.replenish_patrol_buffer then
          common_path.replenish_patrol_buffer(state, vehicle)
        end
      else
        
        local new_idx = #state.loop_waypoints
        state.pending_extensions = state.pending_extensions or {}
        table.insert(state.pending_extensions, {
          goal = { x = spot.x, y = spot.y },
          target = { x = spot.x, y = spot.y },
          surface = surf,
          is_loop_leg = true,
          waypoint_idx = new_idx,
          waypoint_id = new_wpt.id,
        })
        if common_path.dispatch_next_path_extension then
          common_path.dispatch_next_path_extension(state, vehicle)
        end
        state.patrol_tail_idx = new_idx
      end
    end

    return true
  end

  
  
  
  
  
  
  
  
  
  
  
  common_path.check_patrol_finalization = function(state, vehicle)
    if not (state and state.is_patrol and not state.patrol_finalized) then return false end

    local last_click = state.last_patrol_click_tick or 0
    local elapsed = game.tick - last_click

    local should_finalize = false
    if elapsed >= 600 then
      should_finalize = true
    elseif elapsed >= 120 and state.reached_penultimate_waypoint then
      should_finalize = true
    end

    if not should_finalize then return false end

    if state.drive_mode == "convoy" and state.convoy_id then
      local cdata = mod.active_convoys and mod.active_convoys[state.convoy_id]
      if cdata and not cdata.patrol_finalized then
        if AD_driving and AD_driving.convoy and AD_driving.convoy.finalize_convoy_patrol then
          AD_driving.convoy.finalize_convoy_patrol(cdata)
        else
          cdata.patrol_finalized = true
        end
      end
    else
      if common_path.finalize_patrol then
        common_path.finalize_patrol(state, vehicle)
      else
        state.patrol_finalized = true
      end
    end
    return true
  end

  
  
  
  
  common_path.finalize_patrol = function(state, vehicle)
    if not (state and state.is_patrol and not state.patrol_finalized) then return false end
    local waypoints = state.loop_waypoints or state.patrol_spots
    if not (waypoints and #waypoints >= 2) then
      state.patrol_finalized = true
      state.in_patrol_approach = nil
      return false
    end

    state.patrol_finalized = true

    local vid = state.id or (vehicle and vehicle.valid and vehicle.unit_number)
    local net_id = vid and ("v_" .. tostring(vid))
    local first_pt = waypoints[1]
    local last_pt = waypoints[#waypoints]
    if net_id and first_pt and last_pt and first_pt.id and last_pt.id and common_path.master_link_nodes then
      common_path.master_link_nodes(net_id, last_pt.id, first_pt.id, { is_patrol = true })
    end

    if common_path.replenish_patrol_buffer then
      common_path.replenish_patrol_buffer(state, vehicle)
    end
    return true
  end

  
  
  
  
  
  common_path.replenish_patrol_buffer = function(state, vehicle)
    if not (state and vehicle and vehicle.valid and state.is_patrol and state.patrol_finalized) then return false end
    if state.is_replenishing_patrol then return false end
    local waypoints = state.loop_waypoints or state.patrol_spots
    if not (waypoints and #waypoints >= 2) then return false end

    state.is_replenishing_patrol = true

    local n = #waypoints
    
    local target_legs = n + 2

    
    local legs_in_path = 0
    if state.path and #state.path > 0 then
      for _, pt in ipairs(state.path) do
        if pt.is_loop_waypoint then
          legs_in_path = legs_in_path + 1
        end
      end
    end

    
    local pending_count = (state.pending_extensions and #state.pending_extensions) or 0
    local in_flight = (state.is_awaiting_extension_path or state.is_awaiting_engine_path) and 1 or 0
    local total_legs_ahead = legs_in_path + pending_count + in_flight

    local legs_needed = target_legs - total_legs_ahead
    if legs_needed <= 0 then
      state.is_replenishing_patrol = nil
      return true
    end

    
    local tail_idx = state.patrol_tail_idx
    if not tail_idx then
      if state.pending_extensions and #state.pending_extensions > 0 then
        tail_idx = state.pending_extensions[#state.pending_extensions].waypoint_idx
      elseif state.path and #state.path > 0 then
        for i = #state.path, 1, -1 do
          if state.path[i].is_loop_waypoint and state.path[i].waypoint_idx then
            tail_idx = state.path[i].waypoint_idx
            break
          end
        end
      end
      if not tail_idx then
        tail_idx = state.loop_index or 1
      end
    end

    state.pending_extensions = state.pending_extensions or {}

    for i = 1, legs_needed do
      local next_idx = (tail_idx % n) + 1
      tail_idx = next_idx
      local next_goal = waypoints[next_idx]
      table.insert(state.pending_extensions, {
        goal = { x = next_goal.x, y = next_goal.y },
        target = { x = next_goal.x, y = next_goal.y },
        surface = vehicle.surface,
        is_loop_leg = true,
        waypoint_idx = next_idx,
        waypoint_id = next_goal.id,
      })
    end
    state.patrol_tail_idx = tail_idx

    
    if common_path.dispatch_next_path_extension then
      common_path.dispatch_next_path_extension(state, vehicle)
    end

    state.is_replenishing_patrol = nil
    return true
  end

  common_path.advance_loop_round = function(state, vehicle, surface)
    if not (state and vehicle and vehicle.valid) then return false end
    if state.waypoint_wait_until_tick and state.waypoint_wait_until_tick > game.tick then return false end
    local waypoints = state.loop_waypoints or state.patrol_spots
    if not (state.is_patrol and waypoints and #waypoints >= 2) then
      return false
    end

    state.loop_waypoints = waypoints
    state.patrol_spots = waypoints
    local n = #waypoints
    local surf = surface or vehicle.surface

    if state.in_patrol_approach then
      state.in_patrol_approach = nil
      if common_path.clear_patrol_approach_renderings then
        common_path.clear_patrol_approach_renderings(state)
      end
    end

    
    if state.path and #state.path > 0 then
      state.is_driving = true
      state.arrived = nil
      local is_spider = (vehicle.type == "spider-vehicle" or state.is_spider)
      if is_spider and AD_vehicle and AD_vehicle.sync_spider_autopilot then
        AD_vehicle.sync_spider_autopilot(state, vehicle)
      end
      if state.patrol_finalized and common_path.replenish_patrol_buffer then
        common_path.replenish_patrol_buffer(state, vehicle)
      end
      return true
    end

    
    local cur_idx = state.loop_index or 1
    local next_idx = (cur_idx % n) + 1
    state.loop_index = next_idx
    state.patrol_tail_idx = next_idx

    local vid = state.id or (vehicle and vehicle.valid and vehicle.unit_number)
    local next_node_id, next_node = nil, nil
    if vid and common_path.master_advance_vehicle_target then
      next_node_id, next_node = common_path.master_advance_vehicle_target(vid)
    end

    local next_pt = next_node or waypoints[next_idx]
    if not next_node and vid and common_path.master_bind_vehicle_target and next_pt then
      local net_id = "v_" .. tostring(vid)
      local pt_id = next_pt.id or next_idx
      common_path.master_bind_vehicle_target(vid, net_id, pt_id)
      next_node_id = pt_id
    end

    if next_node_id or (next_pt and next_pt.id) then
      state.target_waypoint_id = next_node_id or next_pt.id
    end

    state.goal = next_pt
    state.last_target_goal = next_pt
    state.active_destination = next_pt
    state.arrived = nil
    state.is_driving = true
    state.stuck_ticks = 0
    state.last_pos_check = nil
    state.pos_10s_check = nil

    if common_path.render_target then
      common_path.render_target(state)
    end

    local bbox = common_path.master_get_expanded_bounding_box and common_path.master_get_expanded_bounding_box(vehicle, state)
    common_path.request_path(state, bbox)
    AD.writeDebug("Vehicle #%s advancing patrol queue -> Waypoint %s/%s {%s, %s}",
                  {vehicle.unit_number, next_idx, n, next_pt.x, next_pt.y})
    return true
  end

  
  common_path.rebuild_patrol_path = function(state, vehicle, surface)
    return common_path.advance_loop_round(state, vehicle, surface)
  end

  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  common_path.advance_or_consume_waypoint = function(state, vehicle)
    if not (state and vehicle and vehicle.valid) then return false end

    
    if state.waypoint_wait_until_tick and state.waypoint_wait_until_tick > game.tick then
      return false
    end

    
    
    if state.order_queue and #state.order_queue > 0 then
      local next_order = table.remove(state.order_queue, 1)
      local next_goal = next_order.goal or next_order.target
      state.goal = next_goal
      state.last_target_goal = next_goal
      state.arrived = nil
      state.is_driving = true
      state.stuck_ticks = 0
      state.last_pos_check = nil
      state.pos_10s_check = nil
      state.active_destination = nil
      state.path = nil
      state.path_index = nil
      state.launch_group_id = nil
      state.launch_group_index = nil
      state.initial_departure_delay = nil
      state.repath_after_tick = nil
      state.failed_path_delay_applied = nil

      if AD.is_debug then
        AD.writeDebug("Vehicle %s consumed next order from queue -> Goal {%s, %s} (remaining in queue: %s)",
                      {state.id, next_goal.x, next_goal.y, #state.order_queue})
      end

      
      if common_path.remove_path_rendering then
        common_path.remove_path_rendering(state)
      end
      
      if common_path.render_target then
        common_path.render_target(state)
      end

      
      local bbox = common_path.master_get_expanded_bounding_box and common_path.master_get_expanded_bounding_box(vehicle, state)
      common_path.request_path(state, bbox)
      return true
    end

    
    
    if state.is_patrol and ((state.loop_waypoints and #state.loop_waypoints >= 2) or (state.patrol_spots and #state.patrol_spots >= 2)) then
      state.loop_waypoints = state.loop_waypoints or state.patrol_spots
      if common_path.advance_loop_round then
        if common_path.advance_loop_round(state, vehicle, vehicle.surface) then
          return true
        end
      end
    end

    return false
  end

  
  
  
  
  
  common_path.splice_patrol_leg = function(path_table, tgt_idx, new_points, tail_count, waypoint_id, convoy_data, v_id)
    if not (path_table and #path_table > tail_count and tgt_idx and new_points and #new_points >= 2) then
      return path_table
    end

    local search_limit = #path_table - tail_count
    local i = 1
    while i <= search_limit do
      local pt = path_table[i]
      if pt and pt.is_loop_waypoint and pt.waypoint_idx == tgt_idx then
        local end_idx = i
        local prev_wpt_idx = nil
        for j = end_idx - 1, 1, -1 do
          if path_table[j] and path_table[j].is_loop_waypoint then
            prev_wpt_idx = j
            break
          end
        end

        if prev_wpt_idx then
          local spliced = {}
          for k = 1, prev_wpt_idx do
            table.insert(spliced, path_table[k])
          end
          for k = 2, #new_points do
            local src = new_points[k]
            local pos = src.position or src
            local seg_idx = src.trunk_seg_idx
            if seg_idx and convoy_data and convoy_data.trunk_segments and convoy_data.trunk_segments[seg_idx] then
              local entry = convoy_data.trunk_segments[seg_idx]
              if entry.expected_vehicles and v_id then
                entry.expected_vehicles[v_id] = true
              end
            end
            local p = {
              position = { x = pos.x, y = pos.y },
              is_trunk = src.is_trunk,
              is_patrol = true,
              is_loop_leg = true,
              convoy_id = src.convoy_id,
              trunk_seg_idx = seg_idx,
            }
            if k == #new_points then
              p.is_loop_waypoint = true
              p.waypoint_idx = tgt_idx
              p.waypoint_id = waypoint_id or src.waypoint_id or path_table[end_idx].waypoint_id
            end
            table.insert(spliced, p)
          end
          for k = end_idx + 1, #path_table do
            table.insert(spliced, path_table[k])
          end

          local delta = (#new_points - 1) - (end_idx - prev_wpt_idx)
          search_limit = search_limit + delta
          i = prev_wpt_idx + #new_points
          path_table = spliced
        else
          i = i + 1
        end
      else
        i = i + 1
      end
    end
    if common_path.annotate_path_curvature then
      local v_state = nil
      local v_ent = nil
      if type(v_id) == "table" then
        v_state = v_id
        v_ent = v_state.entity
      elseif type(v_id) == "number" then
        v_state = mod.vehicles and mod.vehicles[v_id]
        v_ent = v_state and v_state.entity
      elseif convoy_data and convoy_data.master_id then
        v_state = mod.vehicles and mod.vehicles[convoy_data.master_id]
        v_ent = v_state and v_state.entity
      end
      common_path.annotate_path_curvature(path_table, v_ent, v_state)
    end
    return path_table
  end
end
