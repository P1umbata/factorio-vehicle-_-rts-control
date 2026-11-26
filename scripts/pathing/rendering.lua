return function(common_path)
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  

  local PATH_RENDER_TTL = 7200 

  
  
  
  local function draw_path_segment_pair(surface, force, from, to, is_patrol, options)
    return common_path.master_draw_path_segment(surface, force, from, to, is_patrol, options)
  end

  local function destroy_segment_pair(seg)
    common_path.master_destroy_path_segment(seg)
  end

  local function dist_sq(p1, p2)
    local dx = p1.x - p2.x
    local dy = p1.y - p2.y
    return dx * dx + dy * dy
  end

  common_path.render_path_segment = function(vehicle, from, to, is_patrol, options)
    AD.entered_function({vehicle, from, to})

    if not (vehicle and vehicle.valid) then
      AD.arg_err(vehicle, "vehicle")
    end

    local id = vehicle.unit_number
    mod.path_renderings[id] = mod.path_renderings[id] or {}

    local is_patrol_line = is_patrol
    if is_patrol_line == nil then
      local v_st = mod.vehicles and mod.vehicles[id]
      if v_st then
        if v_st.in_patrol_approach then
          is_patrol_line = false
        elseif v_st.is_patrol then
          is_patrol_line = true
        elseif v_st.drive_mode == "convoy" and v_st.convoy_id and mod.active_convoys and mod.active_convoys[v_st.convoy_id] then
          local cdata = mod.active_convoys[v_st.convoy_id]
          if cdata.in_patrol_approach then
            is_patrol_line = false
          elseif cdata.is_patrol then
            is_patrol_line = true
          end
        end
      end
    end

    
    
    local is_follow = false
    local is_rescue = false
    local is_short = false
    local v_st = mod.vehicles and mod.vehicles[id]
    if v_st then
      if (v_st.follow ~= nil or v_st.drive_mode == "follow_player") then
        is_follow = true
      end
      if v_st.is_rescue_routing then
        is_rescue = true
      end
      if v_st.path_render_suppressed then
        is_short = true
      end
    end

    if is_short then
      AD.entered_function(AD.EMPTY_TAB, "leave", "suppressed path line below distance threshold")
      return
    end

    if (is_patrol_line or is_follow or is_rescue) and (from == vehicle or to == vehicle or (type(from) == "table" and from.valid) or (type(to) == "table" and to.valid)) then
      AD.entered_function(AD.EMPTY_TAB, "leave", "suppressed vehicle body line in patrol/follow mode")
      return
    end

    local seg = draw_path_segment_pair(vehicle.surface, vehicle.force, from, to, is_patrol_line, options)
    if seg then
      table.insert(mod.path_renderings[id], seg)
    end

    AD.entered_function("leave")
  end

  
  common_path.remove_path_segment_rendering = function(vehicle_or_state_or_id, index)
    AD.entered_function({vehicle_or_state_or_id, index})

    AD.assert(vehicle_or_state_or_id, {"LuaEntity", "table", "number"},
                                      "vehicle or vehicle state or ID")
    AD.assert(index, {"number", "nil"}, "index or nil")

    local id
    local vehicle = nil
    do
      local t = type(vehicle_or_state_or_id)
      if (t == "number") then
        id = vehicle_or_state_or_id
        local v_st = mod.vehicles and mod.vehicles[id]
        vehicle = v_st and v_st.entity
      elseif (t == "table") then
        if vehicle_or_state_or_id.valid and vehicle_or_state_or_id.unit_number then
          id = vehicle_or_state_or_id.unit_number
          vehicle = vehicle_or_state_or_id
        else
          id = vehicle_or_state_or_id.id or (vehicle_or_state_or_id.entity and vehicle_or_state_or_id.entity.valid and vehicle_or_state_or_id.entity.unit_number)
          vehicle = vehicle_or_state_or_id.entity
        end
      else
        id = (vehicle_or_state_or_id.valid and vehicle_or_state_or_id.unit_number)
        vehicle = vehicle_or_state_or_id
      end
    end
    AD.show("id", id)

    if not mod.path_renderings[id] then
      AD.entered_function({}, "leave", "no path_renderings stored for vehicle")
      return
    end

    index = index or 1

    local segments = mod.path_renderings[id]
    if segments[index] then
      destroy_segment_pair(segments[index])
      table.remove(segments, index)

      
      if index == 1 and vehicle and vehicle.valid then
        local next_seg = segments[1]
        if next_seg and not next_seg.is_patrol and common_path.master_set_segment_from then
          common_path.master_set_segment_from(next_seg, vehicle)
        end
      end
    end

    AD.entered_function("leave")
  end

  
  
  
  
  
  
  common_path.sync_lead_segment = function(state)
    if not state then return end
    local vehicle = state.entity
    if not (vehicle and vehicle.valid) then return end
    local id = vehicle.unit_number
    mod.path_renderings = mod.path_renderings or {}
    local renderings = mod.path_renderings[id]

    
    if state.is_patrol and not state.in_patrol_approach then return end
    if state.follow ~= nil or state.drive_mode == "follow_player" then return end
    if state.is_rescue_routing then return end
    if state.path_render_suppressed then return end

    local cur_target = state.path and state.path[1]
    if not cur_target then return end
    local cur_pos = cur_target.position or cur_target
    if not (cur_pos and cur_pos.x) then return end

    local is_p = state.is_patrol and not state.in_patrol_approach

    
    if not renderings or #renderings == 0 then
      local is_wpt = cur_target.is_loop_waypoint or cur_target.waypoint_idx ~= nil
      local is_qwpt = (not is_p) and (cur_target.is_queue_waypoint == true)
      common_path.render_path_segment(vehicle, vehicle, cur_pos, is_p, { is_loop_waypoint = is_wpt, is_queue_waypoint = is_qwpt })
      return
    end

    local lead_seg = renderings[1]
    if not lead_seg then return end

    
    if lead_seg.from ~= vehicle and not lead_seg.is_patrol and common_path.master_set_segment_from then
      common_path.master_set_segment_from(lead_seg, vehicle)
    end

    
    local t_pos = (lead_seg.to and lead_seg.to.position) or lead_seg.to
    if t_pos and t_pos.x then
      local dx = t_pos.x - cur_pos.x
      local dy = t_pos.y - cur_pos.y
      if (dx * dx + dy * dy) > 0.25 then
        
        local matched_idx = nil
        for i = 2, #renderings do
          local seg_t = renderings[i].to and (renderings[i].to.position or renderings[i].to)
          if seg_t and seg_t.x then
            local s_dx = seg_t.x - cur_pos.x
            local s_dy = seg_t.y - cur_pos.y
            if (s_dx * s_dx + s_dy * s_dy) <= 0.25 then
              matched_idx = i
              break
            end
          end
        end

        if matched_idx then
          for k = 1, matched_idx - 1 do
            destroy_segment_pair(renderings[1])
            table.remove(renderings, 1)
          end
          if renderings[1] and common_path.master_set_segment_from then
            common_path.master_set_segment_from(renderings[1], vehicle)
          end
        else
          local f_pos = lead_seg.from and (lead_seg.from.position or lead_seg.from)
          local starts_at_cur = false
          if f_pos and f_pos.x and f_pos.y then
            local fdx = f_pos.x - cur_pos.x
            local fdy = f_pos.y - cur_pos.y
            starts_at_cur = (fdx * fdx + fdy * fdy) <= 0.25
          end
          if not starts_at_cur then
            destroy_segment_pair(renderings[1])
            table.remove(renderings, 1)
          end
          local is_wpt = cur_target.is_loop_waypoint or cur_target.waypoint_idx ~= nil
          local is_qwpt = (not is_p) and (cur_target.is_queue_waypoint == true)
          local new_seg = draw_path_segment_pair(vehicle.surface, vehicle.force, vehicle, cur_pos, is_p, { is_loop_waypoint = is_wpt, is_queue_waypoint = is_qwpt })
          if new_seg then
            table.insert(renderings, 1, new_seg)
          end
        end
      end
    end
  end

  
  common_path.remove_target_rendering = function(vehicle_or_state_or_id)
    AD.entered_function({vehicle_or_state_or_id})

    AD.assert(vehicle_or_state_or_id, {"LuaEntity", "table", "number"},
                                      "vehicle or vehicle state")
    local id
    do
      local t = type(vehicle_or_state_or_id)
      if (t == "number") then
        id = vehicle_or_state_or_id
      elseif (t == "table") then
        id = vehicle_or_state_or_id.id
      else
        id = (vehicle_or_state_or_id.valid and vehicle_or_state_or_id.unit_number)
      end
    end
    AD.show("id", id)

    local renderings = mod.path_renderings[id]
    if not renderings then
      AD.entered_function({}, "leave", "no path renderings stores for vehicle")
      return
    end

    AD.writeDebugNewBlock("Do we have renderings for the destination pointer?")
    local pointer = renderings.pointer
    if pointer then
      destroy_segment_pair(pointer)
      AD.writeDebugNewBlock("Removing table for renderings of destination pointer!")
      renderings.pointer = nil
    else
      AD.writeDebug("No!")
    end

    AD.entered_function("leave")
  end

  
  common_path.render_target = function(state)
    AD.entered_function({state})

    AD.assert(state, "table")

    local vehicle = state.entity

    if not (vehicle and vehicle.valid) then
      local reason = vehicle and "not a valid vehicle" or "no vehicle"
      AD.entered_function(AD.EMPTY_TAB, "leave", reason)
      return
    end

    local id = vehicle.unit_number

    mod.path_renderings = mod.path_renderings or {}
    local renderings = mod.path_renderings[id]
    AD.show("renderings", renderings)

    common_path.remove_target_rendering(id)
    AD.show("renderings", renderings)
    AD.show("state.goal", state.goal)

    
    local is_follow = (state.follow ~= nil or state.follow_vehicle_id ~= nil or state.drive_mode == "follow_player" or state.drive_mode == "follow_vehicle")
    if is_follow then
      AD.entered_function(AD.EMPTY_TAB, "leave", "target pointer suppressed in follow mode")
      return
    end

    if state.goal then
      if not renderings then
        mod.path_renderings[id] = {}
        renderings = mod.path_renderings[id]
      end

      if renderings.pointer then
        AD.writeDebug("No: have renderings!")
      else
        local is_patrol = state.is_patrol or (state.drive_mode == "convoy" and state.convoy_id and mod.active_convoys and mod.active_convoys[state.convoy_id] and mod.active_convoys[state.convoy_id].is_patrol)
        local pointer_color = is_patrol and {r = 0.75, g = 0.25, b = 0.95, a = 0.45} or {r = 0.10, g = 0.55, b = 0.15, a = 0.35}

        local render_data = {
          color = pointer_color,
          radius = 0.3,
          filled = true,
          target = state.goal,
          surface = vehicle.surface,
          forces = { vehicle.force },
          draw_on_ground = true,
          time_to_live = (is_patrol and 0 or PATH_RENDER_TTL),
        }

        AD.writeDebug("Yes: creating rendering for normal view!")
        renderings.pointer = { game = rendering.draw_circle(render_data), }

        AD.writeDebug("Creating rendering for map/remote view!")
        render_data.render_mode = "chart"
        renderings.pointer.chart = rendering.draw_circle(render_data)
      end
    else
      AD.writeDebug("No: no goal!")
    end
    AD.show("renderings.pointer", renderings and renderings.pointer)

    AD.entered_function("leave")
  end

  
  common_path.render_path_slice = function(vehicle, path_table, start_idx, end_idx, is_patrol)
    if not (vehicle and vehicle.valid and path_table and #path_table >= 2) then return end
    start_idx = math.max(2, start_idx or 2)
    end_idx = math.min(#path_table, end_idx or #path_table)
    for i = start_idx, end_idx do
      if not (path_table[i] and path_table[i].is_trunk) then
        local p1 = path_table[i - 1].position or path_table[i - 1]
        local p2 = path_table[i].position or path_table[i]
        if p1 and p2 then
          local seg_patrol = (path_table[i] and path_table[i].is_patrol ~= nil) and path_table[i].is_patrol or is_patrol
          local is_wpt = path_table[i] and (path_table[i].is_loop_waypoint or path_table[i].waypoint_idx ~= nil)
          local is_qwpt = (not seg_patrol) and (path_table[i] and path_table[i].is_queue_waypoint == true)
          common_path.render_path_segment(vehicle, p1, p2, seg_patrol, { is_loop_waypoint = is_wpt, is_queue_waypoint = is_qwpt })
        end
      end
    end
  end

  
  
  
  
  local function get_path_render_min_distance(vehicle)
    if not (vehicle and vehicle.valid) then return 20 end
    local mtype = (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground"
    if mtype == "spider" or mtype == "flying" or vehicle.type == "spider-vehicle" then
      return 80
    end
    return 20
  end
  common_path.get_path_render_min_distance = get_path_render_min_distance

  local function get_path_total_length(state)
    local vehicle = state and state.entity
    if not (vehicle and vehicle.valid) then return 0 end

    local total = 0
    local prev = vehicle.position
    local path = state.path

    if path and #path > 0 then
      for i = 1, #path do
        local pt = path[i].position or path[i]
        if pt and pt.x and pt.y then
          local dx = pt.x - prev.x
          local dy = pt.y - prev.y
          total = total + math.sqrt(dx * dx + dy * dy)
          prev = pt
        end
      end
      if state.goal then
        local g = state.goal.position or state.goal
        if g and g.x and g.y then
          local dx = g.x - prev.x
          local dy = g.y - prev.y
          local d_goal = math.sqrt(dx * dx + dy * dy)
          if d_goal > 1.0 then
            total = total + d_goal
          end
        end
      end
    elseif state.goal then
      local g = state.goal.position or state.goal
      if g and g.x and g.y then
        local dx = g.x - prev.x
        local dy = g.y - prev.y
        total = math.sqrt(dx * dx + dy * dy)
      end
    end

    return total
  end
  common_path.get_path_total_length = get_path_total_length

  local function should_suppress_path_rendering(state)
    if not state then return false end
    local is_follow = (state.follow ~= nil or state.follow_vehicle_id ~= nil or state.drive_mode == "follow_player" or state.drive_mode == "follow_vehicle")
    if not is_follow then
      state.path_render_suppressed = false
      return false
    end
    if state.path_render_suppressed ~= nil then
      return state.path_render_suppressed
    end
    local vehicle = state.entity
    if not (vehicle and vehicle.valid) then return false end

    local min_dist = get_path_render_min_distance(vehicle)
    local total_len = get_path_total_length(state)

    local suppressed = (total_len < min_dist)
    state.path_render_suppressed = suppressed
    return suppressed
  end
  common_path.should_suppress_path_rendering = should_suppress_path_rendering

  
  common_path.render_path = function(state)
    AD.entered_function({state})

    AD.assert(state, "table")

    if should_suppress_path_rendering(state) then
      if state.path then
        state.path_index = #state.path + 1
      end
      AD.entered_function(AD.EMPTY_TAB, "leave", "path lines suppressed due to length threshold")
      return
    end

    AD.show("state.path_index", state.path_index)
    AD.show("#state.path", #state.path)
    AD.show("state.path_index <= #state.path", state.path_index and state.path_index <= #state.path)

    local vehicle = state.entity
    if not (vehicle and vehicle.valid) then
      AD.arg_err(vehicle, "vehicle")
    end

    local id = vehicle.unit_number
    mod.path_renderings = mod.path_renderings or {}
    mod.path_renderings[id] = mod.path_renderings[id] or {}

    local is_p = state.is_patrol
    if state.in_patrol_approach then
      is_p = false
    end

    
    if #mod.path_renderings[id] == 0 and state.path and #state.path >= 1 then
      local first_pos = state.path[1].position or state.path[1]
      if first_pos then
        local is_wpt = state.path[1].is_loop_waypoint or state.path[1].waypoint_idx ~= nil
        local is_qwpt = (not is_p) and (state.path[1].is_queue_waypoint == true)
        common_path.render_path_segment(vehicle, vehicle, first_pos, is_p, { is_loop_waypoint = is_wpt, is_queue_waypoint = is_qwpt })
      end
    end

    local start_idx = state.path_index
    if not is_p and state.drive_mode ~= "convoy" and start_idx and #mod.path_renderings[id] > 0 then
      local rendered_limit = #mod.path_renderings[id] + 1
      if start_idx > rendered_limit then
        start_idx = math.max(2, rendered_limit)
      end
    end

    if start_idx and state.path and start_idx <= #state.path then
      common_path.render_path_slice(vehicle, state.path, start_idx, #state.path, is_p)
      state.path_index = #state.path + 1
    end

    AD.entered_function("leave")
  end

  
  common_path.remove_path_rendering = function(state, options)
    AD.entered_function({state})

    AD.assert(state, "table", "vehicle state")

    local id = state.id or (state.entity and state.entity.valid and state.entity.unit_number)
    local renderings = id and mod.path_renderings and mod.path_renderings[id]

    local is_convoy = (state.drive_mode == "convoy")
    local convoy_data = is_convoy and state.convoy_id and mod.active_convoys and mod.active_convoys[state.convoy_id]
    local is_patrol = (state.is_patrol == true) or (convoy_data and convoy_data.is_patrol == true)
    local force_all = options and options.force_all

    if not is_patrol or force_all then
      if id and common_path.master_destroy_network then
        common_path.master_destroy_network("v_" .. tostring(id))
        common_path.master_destroy_network("c_" .. tostring(id))
      end
      if state.convoy_id and common_path.master_destroy_network then
        common_path.master_destroy_network("c_" .. tostring(state.convoy_id))
        common_path.master_destroy_network("v_" .. tostring(state.convoy_id))
      end
      state.target_waypoint = nil

      if state.patrol_leg_renderings then
        for _, leg_segs in pairs(state.patrol_leg_renderings) do
          for _, seg in ipairs(leg_segs) do
            local s = seg.seg or seg
            if common_path.master_destroy_path_segment then
              common_path.master_destroy_path_segment(s)
            end
          end
        end
        state.patrol_leg_renderings = nil
      end

      local loop_wpts = state.loop_waypoints or state.patrol_spots
      if loop_wpts and common_path.cleanup_wait_waypoints then
        common_path.cleanup_wait_waypoints(loop_wpts)
      end
    end

    AD.writeDebugNewBlock("Try to remove path renderings for vehicle %s?", {id})
    if renderings then
      AD.show("renderings", renderings)

      common_path.remove_target_rendering(id)

      AD.writeDebugNewBlock("Trying to remove renderings of path segments!")
      for segment = #renderings, 1, -1 do
        AD.show("renderings["..segment.."]", renderings[segment])
        common_path.remove_path_segment_rendering(state, segment)
      end

      for k, seg in pairs(renderings) do
        if type(seg) == "table" and (seg.game or seg.chart or seg.game_dot or seg.chart_dot) then
          destroy_segment_pair(seg)
        end
      end

      mod.path_renderings[id] = nil
    end
    state.path_render_suppressed = nil
    AD.show("renderings", renderings)

    AD.entered_function("leave")
  end

  
  common_path.remove_waypoint_rendering = function(state)
    if not state then return end

    local is_convoy = (state.drive_mode == "convoy")
    local convoy_data = is_convoy and state.convoy_id and mod.active_convoys and mod.active_convoys[state.convoy_id]
    local is_patrol = state.is_patrol or (convoy_data and convoy_data.is_patrol)
    local is_single_line = (state.path and #state.path <= 1)
    local next_pt = state.path and state.path[1]

    
    local cdata = convoy_data or (next_pt and next_pt.convoy_id and mod.active_convoys and mod.active_convoys[next_pt.convoy_id])
    if cdata and not is_patrol and cdata.trunk_segments and cdata.trunk_segments[1] then
      local entry1 = cdata.trunk_segments[1]
      if entry1.expected_vehicles and entry1.seg then
        local vid = state.id or (state.entity and state.entity.valid and state.entity.unit_number)
        if vid and entry1.expected_vehicles[vid] then
          local p2 = cdata.master_path and cdata.master_path[2] and (cdata.master_path[2].position or cdata.master_path[2])
          local pos = next_pt and (next_pt.position or next_pt)
          local at_or_past_p2 = (next_pt and next_pt.trunk_seg_idx and next_pt.trunk_seg_idx >= 1)
                             or (state.path and state.path[2] and state.path[2].trunk_seg_idx and state.path[2].trunk_seg_idx >= 2)
                             or (pos and p2 and ((pos.x - p2.x)^2 + (pos.y - p2.y)^2 < 4.0))
          if at_or_past_p2 then
            entry1.expected_vehicles[vid] = nil
            if next(entry1.expected_vehicles) == nil and common_path.decrement_trunk_segment then
              common_path.decrement_trunk_segment(cdata, 1)
            end
          end
        end
      end
    end

    if next_pt and next_pt.is_trunk then
      local cdata = (next_pt.convoy_id and mod.active_convoys and mod.active_convoys[next_pt.convoy_id]) or convoy_data
      local seg_entry = (cdata and cdata.trunk_segments and next_pt.trunk_seg_idx and cdata.trunk_segments[next_pt.trunk_seg_idx])
      local is_pt_patrol = next_pt.is_patrol or (seg_entry and seg_entry.is_patrol)
      if is_pt_patrol then
        return
      end
      local vid = state.id or (state.entity and state.entity.valid and state.entity.unit_number)
      if cdata and next_pt.trunk_seg_idx and common_path.decrement_trunk_segment then
        common_path.decrement_trunk_segment(cdata, next_pt.trunk_seg_idx, vid)
      elseif cdata and common_path.remove_convoy_trunk_segment then
        common_path.remove_convoy_trunk_segment(cdata)
      end
    elseif not is_single_line then
      local in_approach = state.in_patrol_approach or (convoy_data and convoy_data.in_patrol_approach)
      if is_patrol and not in_approach then
        return
      end
      common_path.remove_path_segment_rendering(state)
    end
  end

  
  common_path.render_convoy_trunk = function(convoy_data, trunk, surface, force)
    if not (convoy_data and trunk and #trunk >= 2 and surface and force) then return end

    common_path.clear_convoy_trunk(convoy_data, true)
    convoy_data.master_renderings = {}
    convoy_data.trunk_segments = {}

    local is_p = convoy_data.is_patrol and not convoy_data.in_patrol_approach
    for i = 2, #trunk do
      local p1 = trunk[i - 1].position or trunk[i - 1]
      local p2 = trunk[i].position or trunk[i]
      if p1 and p2 then
        local is_wpt = trunk[i] and (trunk[i].is_loop_waypoint or trunk[i].target_idx ~= nil or trunk[i].waypoint_id ~= nil)
        local seg_is_p = (trunk[i] and trunk[i].is_patrol ~= nil) and trunk[i].is_patrol
                      or is_p
        local seg = draw_path_segment_pair(surface, force, p1, p2, seg_is_p, { is_loop_waypoint = is_wpt })
        convoy_data.trunk_segments[i - 1] = {
          seg = seg,
          is_patrol = seg_is_p,
          expected_vehicles = {}
        }
        if seg then
          table.insert(convoy_data.master_renderings, seg)
        end
      end
    end
  end

  
  common_path.append_convoy_trunk_segment = function(convoy_data, from, to, surface, force, options)
    if not (convoy_data and from and to and surface and force) then return end
    convoy_data.master_renderings = convoy_data.master_renderings or {}
    convoy_data.trunk_segments = convoy_data.trunk_segments or {}

    local is_wpt = (options and options.is_loop_waypoint) or (to and (to.is_loop_waypoint or to.target_idx ~= nil or to.waypoint_idx ~= nil))
    local opts = { is_loop_waypoint = is_wpt }
    if options then
      for k, v in pairs(options) do
        opts[k] = v
      end
    end
    local seg = draw_path_segment_pair(surface, force, from, to, convoy_data.is_patrol, opts)
    local seg_idx = #convoy_data.trunk_segments + 1
    convoy_data.trunk_segments[seg_idx] = {
      seg = seg,
      is_patrol = convoy_data.is_patrol,
      expected_vehicles = {}
    }
    if seg then
      table.insert(convoy_data.master_renderings, seg)
    end
    return seg_idx
  end

  
  common_path.decrement_trunk_segment = function(convoy_data, seg_idx, vehicle_id)
    if not (convoy_data and convoy_data.trunk_segments and seg_idx) then return end
    local entry = convoy_data.trunk_segments[seg_idx]
    if not entry then return end

    if entry.is_patrol then
      return
    end

    if entry.expected_vehicles then
      if vehicle_id then
        entry.expected_vehicles[vehicle_id] = nil
      end
      if next(entry.expected_vehicles) ~= nil then
        return
      end
    end

    if entry.seg then
      local seg = entry.seg
      entry.seg = nil
      destroy_segment_pair(seg)
      if convoy_data.master_renderings then
        for i = #convoy_data.master_renderings, 1, -1 do
          if convoy_data.master_renderings[i] == seg then
            table.remove(convoy_data.master_renderings, i)
            break
          end
        end
      end
    end

    
    if seg_idx >= 2 and vehicle_id and convoy_data.trunk_segments[1] and convoy_data.trunk_segments[1].expected_vehicles then
      convoy_data.trunk_segments[1].expected_vehicles[vehicle_id] = nil
      if next(convoy_data.trunk_segments[1].expected_vehicles) == nil and convoy_data.trunk_segments[1].seg then
        common_path.decrement_trunk_segment(convoy_data, 1)
      end
    end
  end

  
  common_path.unregister_vehicle_from_convoy_trunk = function(convoy_data, vehicle_id)
    if not (convoy_data and convoy_data.trunk_segments and vehicle_id) then return end
    for seg_idx, entry in pairs(convoy_data.trunk_segments) do
      if entry.expected_vehicles and entry.expected_vehicles[vehicle_id] then
        entry.expected_vehicles[vehicle_id] = nil
        if (not convoy_data.is_patrol) and (not entry.is_patrol) and (next(entry.expected_vehicles) == nil) and entry.seg then
          local seg = entry.seg
          entry.seg = nil
          destroy_segment_pair(seg)
          if convoy_data.master_renderings then
            for i = #convoy_data.master_renderings, 1, -1 do
              if convoy_data.master_renderings[i] == seg then
                table.remove(convoy_data.master_renderings, i)
                break
              end
            end
          end
        end
      end
    end
  end

  
  common_path.remove_convoy_trunk_segment = function(convoy_data)
    if not convoy_data or convoy_data.is_patrol then return end
    if convoy_data.trunk_segments and #convoy_data.trunk_segments > 0 then
      for _, entry in ipairs(convoy_data.trunk_segments) do
        if entry.seg and not entry.is_patrol then
          local seg = entry.seg
          entry.seg = nil
          entry.ref_count = 0
          destroy_segment_pair(seg)
          break
        end
      end
    end
    if convoy_data.master_renderings and #convoy_data.master_renderings > 0 then
      if convoy_data.is_patrol then
        local first_seg = convoy_data.master_renderings[1]
        if first_seg and first_seg.is_patrol then
          return
        end
      end
      local seg = table.remove(convoy_data.master_renderings, 1)
      if seg then
        destroy_segment_pair(seg)
      end
    end
  end

  
  common_path.clear_trunk_segments_beyond = function(convoy_data, throat_out)
    if not (convoy_data and throat_out) then return end

    local cut_idx = nil
    if convoy_data.master_renderings and #convoy_data.master_renderings > 0 then
      for idx, seg in ipairs(convoy_data.master_renderings) do
        local s_from = seg.from and (seg.from.position or (seg.from.x and seg.from))
        if s_from then
          local dx = s_from.x - throat_out.x
          local dy = s_from.y - throat_out.y
          if (dx * dx + dy * dy) < 0.25 then
            cut_idx = idx
            break
          end
        end
      end
      if cut_idx then
        for i = #convoy_data.master_renderings, cut_idx, -1 do
          local seg = table.remove(convoy_data.master_renderings, i)
          if seg then
            destroy_segment_pair(seg)
          end
        end
      end
    end

    if cut_idx and convoy_data.trunk_segments then
      for i = #convoy_data.trunk_segments, cut_idx, -1 do
        local entry = table.remove(convoy_data.trunk_segments, i)
        if entry and entry.seg then
          destroy_segment_pair(entry.seg)
          entry.seg = nil
        end
      end
    end
  end

  
  common_path.clear_convoy_trunk = function(convoy_data, keep_patrol_targets)
    if not convoy_data then return end
    local cid = convoy_data.id or convoy_data.convoy_id
    local is_patrol = (convoy_data.is_patrol == true)
    if not is_patrol and not keep_patrol_targets then
      if cid and common_path.master_destroy_network then
        common_path.master_destroy_network("c_" .. tostring(cid))
        common_path.master_destroy_network("v_" .. tostring(cid))
      end
      if common_path.cleanup_wait_waypoints and convoy_data.patrol_targets then
        common_path.cleanup_wait_waypoints(convoy_data.patrol_targets)
      end
    end
    if (not is_patrol or not keep_patrol_targets) and convoy_data.patrol_leg_renderings then
      for _, leg_segs in pairs(convoy_data.patrol_leg_renderings) do
        for _, entry in ipairs(leg_segs) do
          local seg = entry.seg or entry
          if common_path.master_destroy_path_segment then
            common_path.master_destroy_path_segment(seg)
          end
        end
      end
      convoy_data.patrol_leg_renderings = nil
    end
    if convoy_data.trunk_segments then
      for _, entry in pairs(convoy_data.trunk_segments) do
        if entry.seg then
          destroy_segment_pair(entry.seg)
          entry.seg = nil
        end
      end
      convoy_data.trunk_segments = nil
    end
    if convoy_data.master_renderings then
      for _, seg in ipairs(convoy_data.master_renderings) do
        destroy_segment_pair(seg)
      end
      convoy_data.master_renderings = nil
    end
    convoy_data.patrol_closed = nil
  end

  
  common_path.clear_patrol_approach_renderings = function(target)
    if not target then return end

    
    local cdata = (target.convoy_id and mod.active_convoys and mod.active_convoys[target.convoy_id])
               or (target.trunk_segments and target)
               or (target.master_renderings and target)
    if cdata then
      cdata.in_patrol_approach = nil
      if cdata.vehicles then
        for _, vid in ipairs(cdata.vehicles) do
          local vst = mod.vehicles and mod.vehicles[vid]
          if vst then
            vst.in_patrol_approach = nil
          end
        end
      end
      if cdata.trunk_segments then
        for _, entry in pairs(cdata.trunk_segments) do
          if entry and not entry.is_patrol then
            if entry.seg then
              local s = entry.seg
              entry.seg = nil
              destroy_segment_pair(s)
              if cdata.master_renderings then
                for i = #cdata.master_renderings, 1, -1 do
                  if cdata.master_renderings[i] == s then
                    table.remove(cdata.master_renderings, i)
                    break
                  end
                end
              end
            end
            entry.expected_vehicles = {}
          end
        end
      end
      if cdata.master_renderings then
        for i = #cdata.master_renderings, 1, -1 do
          local seg = cdata.master_renderings[i]
          if seg and not seg.is_patrol then
            destroy_segment_pair(seg)
            table.remove(cdata.master_renderings, i)
          end
        end
      end
    end

    
    local state = (target.entity or target.drive_mode or target.loop_waypoints or target.patrol_spots) and target
    if state then
      state.in_patrol_approach = nil
      local id = state.id or (state.entity and state.entity.valid and state.entity.unit_number)
      local renderings = id and mod.path_renderings and mod.path_renderings[id]
      if renderings then
        for i = #renderings, 1, -1 do
          local seg = renderings[i]
          if seg and not seg.is_patrol then
            destroy_segment_pair(seg)
            table.remove(renderings, i)
          end
        end
      end
    end
  end
end
