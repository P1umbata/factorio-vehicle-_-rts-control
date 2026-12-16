return function(common_path)
  
  
  
  
  
  
  
  
  

  local function get_owner_node(pt)
    if type(pt) ~= "table" then return nil end
    return pt.shared_node or pt
  end

  local function is_segment_valid(seg)
    if not seg then return false end
    return (seg.game and seg.game.valid) or (seg.chart and seg.chart.valid) or false
  end

  local function destroy_segment_pair(seg)
    if seg and common_path.master_destroy_path_segment then
      common_path.master_destroy_path_segment(seg)
    end
  end

  local function resolve_vehicle_and_id(vehicle_or_state_or_id)
    if not vehicle_or_state_or_id then return nil, nil end
    local t = type(vehicle_or_state_or_id)
    if t == "number" then
      local v_st = mod.vehicles and mod.vehicles[vehicle_or_state_or_id]
      return v_st, vehicle_or_state_or_id
    elseif t == "table" then
      if vehicle_or_state_or_id.valid and vehicle_or_state_or_id.unit_number then
        local vid = vehicle_or_state_or_id.unit_number
        return (mod.vehicles and mod.vehicles[vid]), vid
      end
      local vid = vehicle_or_state_or_id.id
        or (vehicle_or_state_or_id.entity and vehicle_or_state_or_id.entity.valid and vehicle_or_state_or_id.entity.unit_number)
      return vehicle_or_state_or_id, vid
    elseif vehicle_or_state_or_id.valid and vehicle_or_state_or_id.unit_number then
      local vid = vehicle_or_state_or_id.unit_number
      return (mod.vehicles and mod.vehicles[vid]), vid
    end
    return nil, nil
  end

  
  
  
  local function prune_dead_owners(tbl)
    if not tbl then return false end
    for oid in pairs(tbl) do
      if not (mod.vehicles and mod.vehicles[oid]) then
        tbl[oid] = nil
      end
    end
    return next(tbl) ~= nil
  end

  common_path.retain_path_point = function(pt, vehicle_id)
    local node = get_owner_node(pt)
    if not (node and vehicle_id) then return end
    node.needed_by = node.needed_by or {}
    node.needed_by[vehicle_id] = true
  end

  common_path.retain_patrol_point = function(pt, owners)
    local node = get_owner_node(pt)
    if not (node and owners) then return end
    node.patrol_owners = node.patrol_owners or {}
    if type(owners) == "table" then
      for _, vid in ipairs(owners) do
        if vid then node.patrol_owners[vid] = true end
      end
    else
      node.patrol_owners[owners] = true
    end
  end

  common_path.release_path_point = function(pt, vehicle_id, force_destroy, options)
    local node = get_owner_node(pt)
    if not node then return end
    if vehicle_id then
      if node.needed_by then
        node.needed_by[vehicle_id] = nil
      end
      if options and options.release_patrol and node.patrol_owners then
        node.patrol_owners[vehicle_id] = nil
      end
    end

    local still_needed = prune_dead_owners(node.needed_by)
    local still_patrol_owned = prune_dead_owners(node.patrol_owners)
    local has_other_owners = still_needed or still_patrol_owned

    if force_destroy and (vehicle_id == nil or not has_other_owners) then
      if node.render_seg then
        destroy_segment_pair(node.render_seg)
        node.render_seg = nil
      end
      node.needed_by = nil
      node.patrol_owners = nil
      return
    end

    local patrol_can_clear = (not node.is_persistent) or (options and options.release_patrol and node.patrol_owners ~= nil)
    if not has_other_owners and patrol_can_clear then
      if node.render_seg then
        destroy_segment_pair(node.render_seg)
        node.render_seg = nil
      end
    end
  end

  common_path.release_path_points = function(path_list, vehicle_id, force_destroy, options)
    if not path_list then return end
    for i = 1, #path_list do
      common_path.release_path_point(path_list[i], vehicle_id, force_destroy, options)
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

  local function is_follow_state(state)
    return state ~= nil and (state.follow ~= nil or state.follow_vehicle_id ~= nil or state.drive_mode == "follow_player" or state.drive_mode == "follow_vehicle")
  end

  local function is_patrol_state(state)
    if not state then return false end
    if state.is_patrol == true then return true end
    if state.drive_mode == "convoy" and state.convoy_id and mod.active_convoys then
      local cdata = mod.active_convoys[state.convoy_id]
      if cdata and cdata.is_patrol == true then return true end
    end
    return false
  end

  local function is_patrol_visual_suppressed(force_or_player)
    return AD and AD.is_patrol_visual_allowed and (not AD.is_patrol_visual_allowed(force_or_player)) or false
  end

  local function should_hide_follow_path_without_remote(state, vehicle)
    if not is_follow_state(state) then return false end
    if AD and AD.is_remote_visual_allowed then
      local target_scope = (vehicle and vehicle.valid and vehicle.force) or state.follow or state.owner
      return not AD.is_remote_visual_allowed("follow_path_require_remote", target_scope, true)
    end
    return false
  end

  local function should_suppress_path_rendering(state)
    if not state then return false end
    if not is_follow_state(state) then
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

  
  
  
  
  local function resolve_segment_flags(state, pt, node)
    local is_p
    if node.is_patrol ~= nil then
      is_p = node.is_patrol
    elseif pt.is_patrol ~= nil then
      is_p = pt.is_patrol
    elseif state.in_patrol_approach or pt.is_patrol_approach then
      is_p = false
    else
      is_p = (state.is_patrol == true)
    end
    local is_wpt = (pt.is_loop_waypoint or pt.waypoint_idx ~= nil or node.is_loop_waypoint or node.waypoint_idx ~= nil) and true or false
    local is_qwpt = (not is_p) and ((pt.is_queue_waypoint == true) or (node.is_queue_waypoint == true))
    return is_p, is_wpt, is_qwpt
  end

  common_path.sync_path_renderings = function(state)
    if not state then return end
    local vehicle = state.entity
    if not (vehicle and vehicle.valid) then return end
    local vid = state.id or vehicle.unit_number
    local path = state.path
    if not (path and #path > 0) then return end

    local suppressed_short = should_suppress_path_rendering(state)
    local is_follow = is_follow_state(state)
    local is_patrol_vehicle = is_patrol_state(state)
    local suppressed_follow_remote = is_follow and should_hide_follow_path_without_remote(state, vehicle)
    local suppressed_patrol_remote = is_patrol_vehicle and is_patrol_visual_suppressed(vehicle.force)
    local suppressed_path = suppressed_short or suppressed_follow_remote or suppressed_patrol_remote
    local is_rescue = (state.is_rescue_routing == true)
    local in_patrol_loop = (state.is_patrol == true) and (not state.in_patrol_approach)
    local suppress_body_line = suppressed_path or is_follow or is_rescue or in_patrol_loop
    local lead_seg = nil

    for i = 1, #path do
      local pt = path[i]
      common_path.retain_path_point(pt, vid)

      local node = get_owner_node(pt)
      if node then
        local is_p, is_wpt, is_qwpt = resolve_segment_flags(state, pt, node)

        if suppressed_patrol_remote and (is_p or is_patrol_vehicle) and not node.is_trunk and not node.is_persistent then
          if node.render_seg then
            destroy_segment_pair(node.render_seg)
            node.render_seg = nil
          end
        elseif i == 1 then
          if not node.is_trunk and not node.is_persistent then
            if suppress_body_line then
              if node.render_seg and node.render_seg.from == vehicle then
                destroy_segment_pair(node.render_seg)
                node.render_seg = nil
              end
            elseif is_segment_valid(node.render_seg) then
              if node.render_seg.from ~= vehicle and common_path.master_set_segment_from then
                common_path.master_set_segment_from(node.render_seg, vehicle)
              end
            else
              local p_to = pt.position or pt
              if p_to and p_to.x then
                node.render_seg = common_path.master_draw_path_segment(
                  vehicle.surface, vehicle.force, vehicle, p_to, is_p,
                  { is_loop_waypoint = is_wpt, is_queue_waypoint = is_qwpt }
                )
              end
            end
          end
          lead_seg = node.render_seg
        elseif not suppressed_path and not node.is_trunk and not node.is_persistent then
          if not is_segment_valid(node.render_seg) then
            local p1 = path[i - 1].position or path[i - 1]
            local p2 = pt.position or pt
            if p1 and p1.x and p2 and p2.x then
              node.render_seg = common_path.master_draw_path_segment(
                vehicle.surface, vehicle.force, p1, p2, is_p,
                { is_loop_waypoint = is_wpt, is_queue_waypoint = is_qwpt }
              )
            end
          end
        end
      end
    end

    if common_path.master_purge_vehicle_lead_segments then
      common_path.master_purge_vehicle_lead_segments(vehicle, lead_seg)
    end
    if common_path.master_sweep_legacy_orphan_lines then
      common_path.master_sweep_legacy_orphan_lines(vehicle, lead_seg)
    end
  end

  common_path.render_path = common_path.sync_path_renderings
  common_path.sync_lead_segment = common_path.sync_path_renderings

  common_path.refresh_follow_path_renderings = function()
    if not mod.vehicles then return end
    for _, state in pairs(mod.vehicles) do
      if state and is_follow_state(state) then
        local vehicle = state.entity
        if vehicle and vehicle.valid and state.path and #state.path > 0 then
          local vid = state.id or vehicle.unit_number
          if should_suppress_path_rendering(state) or should_hide_follow_path_without_remote(state, vehicle) then
            common_path.release_path_points(state.path, vid, false)
          else
            common_path.sync_path_renderings(state)
          end
        end
      end
    end
  end

  
  
  
  common_path.remove_target_rendering = function(vehicle_or_state_or_id)
    local state = resolve_vehicle_and_id(vehicle_or_state_or_id)
    if state and state.target_render then
      destroy_segment_pair(state.target_render)
      state.target_render = nil
    end
  end

  common_path.render_target = function(state)
    if not state then return end
    local vehicle = state.entity
    if not (vehicle and vehicle.valid) then return end

    common_path.remove_target_rendering(state)

    local is_follow = (state.follow ~= nil or state.follow_vehicle_id ~= nil or state.drive_mode == "follow_player" or state.drive_mode == "follow_vehicle")
    if is_follow or not state.goal then return end

    local is_patrol = state.is_patrol or (state.drive_mode == "convoy" and state.convoy_id and mod.active_convoys and mod.active_convoys[state.convoy_id] and mod.active_convoys[state.convoy_id].is_patrol)
    local alpha_mult = (is_patrol and AD and AD.get_patrol_visual_alpha_mult) and AD.get_patrol_visual_alpha_mult(vehicle.force) or 1.0
    if is_patrol and alpha_mult <= 0 then return end
    local pointer_color
    if is_patrol then
      local base_patrol = {r = 0.75, g = 0.25, b = 0.95, a = 0.45}
      pointer_color = (AD and AD.premultiply_color) and AD.premultiply_color(base_patrol, alpha_mult, 0.45)
        or {r = 0.75 * 0.45 * alpha_mult, g = 0.25 * 0.45 * alpha_mult, b = 0.95 * 0.45 * alpha_mult, a = 0.45 * alpha_mult}
    else
      pointer_color = {r = 0.10, g = 0.55, b = 0.15, a = 0.35}
    end

    local render_data = {
      color = pointer_color,
      radius = 0.3,
      filled = true,
      target = state.goal,
      surface = vehicle.surface,
      forces = { vehicle.force },
      draw_on_ground = true,
      time_to_live = (is_patrol and 0 or 7200),
    }

    local game_obj = rendering.draw_circle(render_data)
    render_data.render_mode = "chart"
    local chart_obj = rendering.draw_circle(render_data)
    state.target_render = { game = game_obj, chart = chart_obj }
  end

  
  
  
  common_path.remove_path_rendering = function(state, options)
    if not state then return end
    local vid = state.id or (state.entity and state.entity.valid and state.entity.unit_number)
    local is_convoy = (state.drive_mode == "convoy")
    local convoy_data = is_convoy and state.convoy_id and mod.active_convoys and mod.active_convoys[state.convoy_id]
    local is_patrol = (state.is_patrol == true) or (convoy_data and convoy_data.is_patrol == true)
    local force_all = options and options.force_all

    local release_patrol = (not is_patrol) or (force_all == true)

    if release_patrol then
      if vid and common_path.master_release_network then
        common_path.master_release_network("v_" .. tostring(vid), vid)
        common_path.master_release_network("c_" .. tostring(vid), vid)
      end
      if state.convoy_id and common_path.master_release_network then
        common_path.master_release_network("c_" .. tostring(state.convoy_id), vid)
        common_path.master_release_network("v_" .. tostring(state.convoy_id), vid)
      end
      state.target_waypoint = nil

      if state.patrol_leg_nodes then
        for _, leg_nodes in pairs(state.patrol_leg_nodes) do
          common_path.release_path_points(leg_nodes, vid, false, { release_patrol = true })
        end
        state.patrol_leg_nodes = nil
      end
      if convoy_data and convoy_data.patrol_leg_nodes and vid then
        for _, leg_nodes in pairs(convoy_data.patrol_leg_nodes) do
          common_path.release_path_points(leg_nodes, vid, false, { release_patrol = true })
        end
      end

      if common_path.cleanup_wait_waypoints then
        common_path.cleanup_wait_waypoints(state, vid)
      end
    end

    common_path.remove_target_rendering(state)
    if state.path then
      common_path.release_path_points(state.path, vid, false, { release_patrol = release_patrol })
    end
    if common_path.master_purge_vehicle_lead_segments then
      common_path.master_purge_vehicle_lead_segments(state.entity or vid, nil)
    end
    if state.entity and common_path.master_sweep_legacy_orphan_lines then
      common_path.master_sweep_legacy_orphan_lines(state.entity, nil)
    end
    state.path_render_suppressed = nil
  end

  
  
  
  common_path.render_convoy_trunk = function(convoy_data, trunk, surface, force)
    if not (convoy_data and trunk and #trunk >= 2 and surface and force) then return end

    common_path.clear_convoy_trunk(convoy_data, true)

    local is_p = convoy_data.is_patrol and not convoy_data.in_patrol_approach
    for i = 2, #trunk do
      local node = trunk[i]
      local p1 = trunk[i - 1].position or trunk[i - 1]
      local p2 = node.position or node
      if p1 and p2 then
        local is_wpt = (node.is_loop_waypoint or node.target_idx ~= nil or node.waypoint_id ~= nil) and true or false
        local seg_is_p = (node.is_patrol ~= nil) and node.is_patrol or is_p
        node.is_trunk = true
        node.is_persistent = (seg_is_p == true)
        node.needed_by = node.needed_by or {}
        if seg_is_p and convoy_data.vehicles then
          common_path.retain_patrol_point(node, convoy_data.vehicles)
        end
        node.render_seg = common_path.master_draw_path_segment(
          surface, force, p1, p2, seg_is_p,
          { is_loop_waypoint = is_wpt }
        )
      end
    end
  end

  common_path.append_convoy_trunk_point = function(convoy_data, from, node, surface, force, options)
    if not (convoy_data and from and node and surface and force) then return end
    local is_p = (options and options.is_patrol ~= nil) and options.is_patrol or (convoy_data.is_patrol == true)
    local is_wpt = (options and options.is_loop_waypoint) or (node.is_loop_waypoint or node.target_idx ~= nil or node.waypoint_idx ~= nil)
    local opts = { is_loop_waypoint = is_wpt }
    if options then
      for k, v in pairs(options) do
        opts[k] = v
      end
    end
    node.is_trunk = true
    node.is_persistent = (is_p == true)
    node.needed_by = node.needed_by or {}
    if is_p and convoy_data.vehicles then
      common_path.retain_patrol_point(node, convoy_data.vehicles)
    end
    node.render_seg = common_path.master_draw_path_segment(surface, force, from, node, is_p, opts)
  end

  common_path.render_patrol_leg_points = function(owner, leg_idx, points, surface, force, options)
    if not (owner and leg_idx and points and surface and force) then return end
    options = options or {}
    local owner_vid = options.owner_vid
    local leg_owners = options.owners or owner_vid

    owner.patrol_leg_nodes = owner.patrol_leg_nodes or {}
    if owner.patrol_leg_nodes[leg_idx] then
      common_path.release_path_points(owner.patrol_leg_nodes[leg_idx], nil, true)
    end
    owner.patrol_leg_nodes[leg_idx] = {}

    local start_k = options.start_k or 2
    for k = start_k, #points do
      local leg_pt = points[k]
      local p1 = (k == 1) and options.prev_anchor or (points[k - 1] and (points[k - 1].position or points[k - 1]))
      local p2 = leg_pt and (leg_pt.position or leg_pt)
      if p1 and p2 and leg_pt then
        local is_last = (k == #points)
        local opt = {
          is_loop_waypoint = is_last,
          is_patrol = true,
        }
        if options.is_closing and is_last then
          opt.skip_dot = true
        end
        leg_pt.leg_from = { x = p1.x, y = p1.y }
        leg_pt.leg_opt = {
          is_loop_waypoint = opt.is_loop_waypoint,
          is_patrol = true,
          skip_dot = opt.skip_dot,
          is_trunk = options.is_trunk and true or nil,
        }
        if options.is_trunk then
          common_path.append_convoy_trunk_point(owner, p1, leg_pt, surface, force, opt)
        else
          leg_pt.is_persistent = true
          leg_pt.is_patrol = true
          leg_pt.render_seg = common_path.master_draw_path_segment(surface, force, p1, p2, true, opt)
        end
        if leg_owners then
          common_path.retain_patrol_point(leg_pt, leg_owners)
        end
        table.insert(owner.patrol_leg_nodes[leg_idx], leg_pt)
      end
    end

    if options.network_id and options.waypoints and #options.waypoints > 0 and common_path.master_clear_node_edge_render then
      local prev_idx = (leg_idx == 1) and #options.waypoints or (leg_idx - 1)
      local prev_wpt = options.waypoints[prev_idx]
      if prev_wpt and prev_wpt.id then
        common_path.master_clear_node_edge_render(options.network_id, prev_wpt.id)
      end
    end
  end

  common_path.release_convoy_vehicle_points = function(convoy_data, vehicle_id, options)
    if not (convoy_data and vehicle_id) then return end
    if convoy_data.master_path then
      common_path.release_path_points(convoy_data.master_path, vehicle_id, false, options)
    end
    if convoy_data.patrol_leg_nodes then
      for _, leg_nodes in pairs(convoy_data.patrol_leg_nodes) do
        common_path.release_path_points(leg_nodes, vehicle_id, false, options)
      end
    end
    local vst = mod.vehicles and mod.vehicles[vehicle_id]
    if vst and vst.path then
      common_path.release_path_points(vst.path, vehicle_id, false, options)
    end
  end

  common_path.clear_trunk_points_beyond = function(convoy_data, throat_out)
    if not (convoy_data and convoy_data.master_path and throat_out) then return end
    local master = convoy_data.master_path
    local cut_idx = nil
    for i = 1, #master do
      local pos = master[i] and (master[i].position or master[i])
      if pos then
        local dx = pos.x - throat_out.x
        local dy = pos.y - throat_out.y
        if (dx * dx + dy * dy) < 0.25 then
          cut_idx = i + 1
          break
        end
      end
    end
    if cut_idx and cut_idx <= #master then
      for i = cut_idx, #master do
        common_path.release_path_point(master[i], nil, false)
      end
    end
  end

  common_path.clear_convoy_trunk = function(convoy_data, keep_patrol_targets)
    if not convoy_data then return end
    local cid = convoy_data.id or convoy_data.convoy_id
    local is_patrol = (convoy_data.is_patrol == true)
    local has_live_vehicles = false
    if not keep_patrol_targets and convoy_data.vehicles then
      for _, vid in ipairs(convoy_data.vehicles) do
        if mod.vehicles and mod.vehicles[vid] then
          has_live_vehicles = true
          break
        end
      end
    end
    if not is_patrol and not keep_patrol_targets and not has_live_vehicles then
      if cid and common_path.master_destroy_network then
        common_path.master_destroy_network("c_" .. tostring(cid))
        common_path.master_destroy_network("v_" .. tostring(cid))
      end
      if common_path.cleanup_wait_waypoints and convoy_data.patrol_targets then
        common_path.cleanup_wait_waypoints(convoy_data.patrol_targets)
      end
    end
    if (keep_patrol_targets or not has_live_vehicles) then
      if (not is_patrol or not keep_patrol_targets) and convoy_data.patrol_leg_nodes then
        for _, leg_nodes in pairs(convoy_data.patrol_leg_nodes) do
          common_path.release_path_points(leg_nodes, nil, true)
        end
        convoy_data.patrol_leg_nodes = nil
      end
      if convoy_data.master_path then
        common_path.release_path_points(convoy_data.master_path, nil, keep_patrol_targets == true)
      end
      convoy_data.patrol_closed = nil
    end
  end

  common_path.replace_vehicle_path = function(state, new_path)
    if not state then return end
    local vid = state.id or (state.entity and state.entity.valid and state.entity.unit_number)
    local old_path = state.path
    local keep = {}
    if new_path then
      for i = 1, #new_path do
        local n = get_owner_node(new_path[i])
        if n then keep[n] = true end
      end
    end
    if old_path and vid then
      for i = 1, #old_path do
        local n = get_owner_node(old_path[i])
        if n and not keep[n] then
          common_path.release_path_point(old_path[i], vid)
        end
      end
    end
    state.path = new_path
    if new_path and #new_path > 0 then
      common_path.sync_path_renderings(state)
    end
  end

  common_path.sync_convoy_vehicle_master_points = function(convoy_data, vehicle_id, assigned_path)
    if not (convoy_data and convoy_data.master_path and vehicle_id) then return end
    local keep = {}
    if assigned_path then
      for i = 1, #assigned_path do
        local n = get_owner_node(assigned_path[i])
        if n then keep[n] = true end
      end
    end
    for i = 1, #convoy_data.master_path do
      local m_pt = convoy_data.master_path[i]
      if m_pt and not keep[m_pt] then
        common_path.release_path_point(m_pt, vehicle_id, false)
      end
    end
  end

  
  
  
  common_path.clear_patrol_approach_renderings = function(target)
    if not target then return end

    local cdata = (target.convoy_id and mod.active_convoys and mod.active_convoys[target.convoy_id])
               or (target.master_path and target)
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
      if cdata.master_path then
        for _, pt in ipairs(cdata.master_path) do
          local node = get_owner_node(pt)
          if node and not node.is_persistent and not node.is_patrol then
            common_path.release_path_point(node, nil, true)
          end
        end
      end
    end

    local state = (target.entity or target.drive_mode or target.loop_waypoints or target.patrol_spots) and target
    if state then
      state.in_patrol_approach = nil
      local vid = state.id or (state.entity and state.entity.valid and state.entity.unit_number)
      if state.path then
        for _, pt in ipairs(state.path) do
          local node = get_owner_node(pt)
          if node and not node.is_persistent and not node.is_patrol then
            common_path.release_path_point(node, vid, true)
          end
        end
      end
    end
  end

  
  local function destroy_legacy_render_entry(entry)
    if not entry then return end
    if type(entry) ~= "table" then
      destroy_segment_pair(entry)
      return
    end
    if entry.game or entry.chart or entry.game_dot or entry.chart_dot then
      destroy_segment_pair(entry)
      return
    end
    if entry.pointer then
      destroy_segment_pair(entry.pointer)
      entry.pointer = nil
    end
    for k, sub in pairs(entry) do
      if type(sub) == "table" or type(sub) == "userdata" then
        destroy_legacy_render_entry(sub)
      end
      entry[k] = nil
    end
  end

  local function is_match_coord(a, b)
    if not (a and b and a.x and a.y and b.x and b.y) then return false end
    local dx = a.x - b.x
    local dy = a.y - b.y
    return (dx * dx + dy * dy) < 0.0625
  end

  local function find_master_node(master_path, pt)
    if pt.trunk_seg_idx and master_path[pt.trunk_seg_idx] then
      local cand = master_path[pt.trunk_seg_idx]
      if is_match_coord(cand, pt) then return cand end
    end
    for _, cand in ipairs(master_path) do
      if is_match_coord(cand, pt) then return cand end
    end
    return nil
  end

  local function resolve_convoy_surface_force(cdata)
    if not cdata then return nil, nil end
    local surface = (cdata.surface and cdata.surface.valid) and cdata.surface or nil
    local force = cdata.force
    if type(force) == "userdata" or type(force) == "table" then
      force = force.valid and force or nil
    elseif type(force) ~= "string" and type(force) ~= "number" then
      force = nil
    end

    if (not surface or not force) and cdata.vehicles then
      for _, vid in ipairs(cdata.vehicles) do
        local vst = mod.vehicles and mod.vehicles[vid]
        if vst and vst.entity and vst.entity.valid then
          surface = surface or vst.entity.surface
          force = force or vst.entity.force
          if surface and surface.valid and force then break end
        end
      end
    end

    if not force and cdata.player_index and game and game.players then
      local player = game.players[cdata.player_index]
      if player and player.valid then
        force = player.force
      end
    end
    return surface, force
  end

  local function refresh_patrol_leg_collection(owner, surface, force, allow_vis)
    if not (owner and owner.patrol_leg_nodes) then return end
    for _, leg_nodes in pairs(owner.patrol_leg_nodes) do
      if type(leg_nodes) == "table" then
        for k, leg_pt in ipairs(leg_nodes) do
          local node = get_owner_node(leg_pt)
          if node then
            if not allow_vis then
              if node.render_seg then
                destroy_segment_pair(node.render_seg)
                node.render_seg = nil
              end
            elseif not is_segment_valid(node.render_seg) and surface and surface.valid and force then
              local p1 = leg_pt.leg_from or (k > 1 and (leg_nodes[k - 1].position or leg_nodes[k - 1]))
              local p2 = leg_pt.position or leg_pt
              if p1 and p2 then
                local opt = leg_pt.leg_opt or {
                  is_loop_waypoint = (leg_pt.is_loop_waypoint == true),
                  is_patrol = true,
                }
                node.render_seg = common_path.master_draw_path_segment(surface, force, p1, p2, true, opt)
              end
            end
          end
        end
      end
    end
  end

  local function refresh_convoy_patrol_trunk(cdata, surface, force, allow_vis)
    if not (cdata and cdata.master_path and #cdata.master_path > 0) then return end
    local is_p = cdata.is_patrol and not cdata.in_patrol_approach
    for i = 1, #cdata.master_path do
      local node = cdata.master_path[i]
      if type(node) == "table" then
        local seg_is_p = (node.is_patrol ~= nil) and node.is_patrol or is_p
        if seg_is_p or node.is_persistent then
          if not allow_vis then
            if node.render_seg then
              destroy_segment_pair(node.render_seg)
              node.render_seg = nil
            end
          elseif i >= 2 and not is_segment_valid(node.render_seg) and surface and surface.valid and force then
            local p1 = cdata.master_path[i - 1].position or cdata.master_path[i - 1]
            local p2 = node.position or node
            if p1 and p2 then
              local is_wpt = (node.is_loop_waypoint or node.target_idx ~= nil or node.waypoint_id ~= nil) and true or false
              node.render_seg = common_path.master_draw_path_segment(
                surface, force, p1, p2, true,
                { is_loop_waypoint = is_wpt }
              )
            end
          end
        end
      end
    end
  end

  local function apply_patrol_renderings(force_hide)
    if mod.waypoint_networks then
      local drawn_dot_keys = (not force_hide) and {} or nil
      for net_id, net in pairs(mod.waypoint_networks) do
        if type(net) == "table" then
          if common_path.master_refresh_network_visuals then
            common_path.master_refresh_network_visuals(net_id, force_hide, drawn_dot_keys)
          end
          if not force_hide and net.nodes and common_path.update_waypoint_visuals then
            local net_surf = net.surface_index and game and game.surfaces and game.surfaces[net.surface_index]
            local net_force = net.force_name or "player"
            for _, node in pairs(net.nodes) do
              if type(node) == "table" and ((node.wait_seconds ~= nil and node.wait_seconds >= 0) or node.render_circle or node.render_text or node.marker_entity) then
                local n_surf = (node.surface_index and game and game.surfaces and game.surfaces[node.surface_index]) or net_surf
                if n_surf and n_surf.valid then
                  common_path.update_waypoint_visuals(node, n_surf, node.force_name or net_force)
                end
              end
            end
          end
        end
      end
    end

    if mod.active_convoys then
      for _, cdata in pairs(mod.active_convoys) do
        if type(cdata) == "table" and cdata.is_patrol then
          local surface, force = resolve_convoy_surface_force(cdata)
          local allow_vis = (not force_hide) and (not is_patrol_visual_suppressed(force))
          refresh_patrol_leg_collection(cdata, surface, force, allow_vis)
          refresh_convoy_patrol_trunk(cdata, surface, force, allow_vis)
          if not force_hide and common_path.update_waypoint_visuals and cdata.patrol_targets and surface and surface.valid and force then
            for _, wpt in ipairs(cdata.patrol_targets) do
              if type(wpt) == "table" and ((wpt.wait_seconds ~= nil and wpt.wait_seconds >= 0) or wpt.render_circle or wpt.render_text or wpt.marker_entity) then
                common_path.update_waypoint_visuals(wpt, surface, force)
              end
            end
          end
        end
      end
    end

    if mod.vehicles then
      for _, state in pairs(mod.vehicles) do
        if type(state) == "table" then
          local vehicle = state.entity
          if vehicle and vehicle.valid then
            local allow_vis = (not force_hide) and (not is_patrol_visual_suppressed(vehicle.force))
            refresh_patrol_leg_collection(state, vehicle.surface, vehicle.force, allow_vis)
            if is_patrol_state(state) then
              if force_hide then
                common_path.remove_target_rendering(state)
                if state.path then
                  for _, pt in ipairs(state.path) do
                    local node = get_owner_node(pt)
                    if node and not node.is_trunk and not node.is_persistent and node.render_seg then
                      destroy_segment_pair(node.render_seg)
                      node.render_seg = nil
                    end
                  end
                end
              else
                if state.path and #state.path > 0 then
                  common_path.sync_path_renderings(state)
                end
                if allow_vis and state.goal then
                  common_path.render_target(state)
                else
                  common_path.remove_target_rendering(state)
                end
                if common_path.update_waypoint_visuals then
                  local wpts = state.loop_waypoints or state.patrol_spots
                  if wpts then
                    for _, wpt in ipairs(wpts) do
                      if type(wpt) == "table" and ((wpt.wait_seconds ~= nil and wpt.wait_seconds >= 0) or wpt.render_circle or wpt.render_text or wpt.marker_entity) then
                        common_path.update_waypoint_visuals(wpt, vehicle.surface, vehicle.force)
                      end
                    end
                  end
                end
              end
            end
          end
        end
      end
    end
  end

  common_path.refresh_patrol_renderings = function(force_redraw)
    if force_redraw then
      apply_patrol_renderings(true)
    end
    apply_patrol_renderings(false)
  end

  
  common_path.migrate_legacy_path_renderings = function()
    if not mod then return end
    mod.swept_orphan_lines = nil

    if mod.path_renderings then
      for _, entry in pairs(mod.path_renderings) do
        destroy_legacy_render_entry(entry)
      end
      mod.path_renderings = nil
    end

    if mod.vehicles then
      for vid, v_st in pairs(mod.vehicles) do
        if type(v_st) == "table" then
          if v_st.patrol_leg_renderings then
            destroy_legacy_render_entry(v_st.patrol_leg_renderings)
            v_st.patrol_leg_renderings = nil
          end
          v_st.path_index = nil
          if not (v_st.entity and v_st.entity.valid) and v_st.path then
            common_path.release_path_points(v_st.path, vid, false, { release_patrol = true })
          end
        end
      end
    end

    if mod.active_convoys then
      local dead_convoys = {}
      for cid, cdata in pairs(mod.active_convoys) do
        if type(cdata) == "table" then
          if cdata.trunk_segments then
            destroy_legacy_render_entry(cdata.trunk_segments)
            cdata.trunk_segments = nil
          end
          if cdata.master_renderings then
            destroy_legacy_render_entry(cdata.master_renderings)
            cdata.master_renderings = nil
          end
          if cdata.patrol_leg_renderings then
            destroy_legacy_render_entry(cdata.patrol_leg_renderings)
            cdata.patrol_leg_renderings = nil
          end

          local alive_ids = {}
          if cdata.vehicles then
            for _, vid in ipairs(cdata.vehicles) do
              local v_st = mod.vehicles and mod.vehicles[vid]
              if v_st and v_st.entity and v_st.entity.valid then
                table.insert(alive_ids, vid)
              end
            end
          end
          cdata.vehicles = alive_ids

          if #alive_ids == 0 then
            common_path.clear_convoy_trunk(cdata)
            table.insert(dead_convoys, cid)
          end
        end
      end
      for _, cid in ipairs(dead_convoys) do
        mod.active_convoys[cid] = nil
      end
    end

    if mod.waypoint_networks then
      local orphan_nets = {}
      for net_id, net in pairs(mod.waypoint_networks) do
        if type(net) == "table" and (not net.owners or next(net.owners) == nil) then
          local prefix, raw_num = string.match(tostring(net_id), "^([vc])_(%d+)$")
          if prefix == "v" then
            local vid = tonumber(raw_num)
            local v_st = vid and mod.vehicles and mod.vehicles[vid]
            if v_st and v_st.entity and v_st.entity.valid and (v_st.loop_waypoints or v_st.patrol_spots or (v_st.waypoints and #v_st.waypoints > 0) or (v_st.path and #v_st.path > 0)) then
              if common_path.master_retain_network then
                common_path.master_retain_network(net_id, vid)
              end
            end
          elseif prefix == "c" then
            local cid = tonumber(raw_num)
            local cdata = cid and mod.active_convoys and mod.active_convoys[cid]
            if cdata and cdata.vehicles and #cdata.vehicles > 0 then
              if common_path.master_retain_network then
                common_path.master_retain_network(net_id, cdata.vehicles)
              end
            end
          elseif mod.vehicles then
            for vid, v_st in pairs(mod.vehicles) do
              if type(v_st) == "table" and v_st.entity and v_st.entity.valid then
                local matched = false
                for _, list in ipairs({ v_st.waypoints, v_st.loop_waypoints, v_st.patrol_spots }) do
                  if list then
                    for _, item in ipairs(list) do
                      if type(item) == "table" and item.network_id == net_id then
                        matched = true
                        break
                      end
                    end
                  end
                  if matched then break end
                end
                if matched and common_path.master_retain_network then
                  common_path.master_retain_network(net_id, vid)
                end
              end
            end
          end

          if not net.owners or next(net.owners) == nil then
            table.insert(orphan_nets, net_id)
          end
        end
      end
      if common_path.master_release_network then
        for _, net_id in ipairs(orphan_nets) do
          common_path.master_release_network(net_id, nil, true)
        end
      end
    end

    if mod.active_convoys then
      for _, cdata in pairs(mod.active_convoys) do
        if type(cdata) == "table" and cdata.master_path and #cdata.master_path > 0 then
          local surface, force = resolve_convoy_surface_force(cdata)

          if surface and surface.valid and force then
            common_path.render_convoy_trunk(cdata, cdata.master_path, surface, force)
          end
          if cdata.vehicles then
            for _, vid in ipairs(cdata.vehicles) do
              local v_st = mod.vehicles and mod.vehicles[vid]
              if v_st and v_st.path then
                for _, pt in ipairs(v_st.path) do
                  if type(pt) == "table" and pt.is_trunk then
                    local m_node = find_master_node(cdata.master_path, pt)
                    if m_node then
                      pt.shared_node = m_node
                      common_path.retain_path_point(m_node, vid)
                    end
                  end
                end
              end
            end
          end
          for _, m_pt in ipairs(cdata.master_path) do
            if type(m_pt) == "table" and not m_pt.is_patrol and (not m_pt.needed_by or next(m_pt.needed_by) == nil) then
              common_path.release_path_point(m_pt, nil, true)
            end
          end
        end
      end
    end

    if mod.vehicles then
      for _, v_st in pairs(mod.vehicles) do
        if type(v_st) == "table" and v_st.entity and v_st.entity.valid then
          if v_st.path and #v_st.path > 0 then
            common_path.sync_path_renderings(v_st)
          end
          if v_st.goal then
            common_path.render_target(v_st)
          end
        end
      end
    end
  end

  local function migrate_point_list_owner(pts, old_id, new_id)
    if not pts then return end
    for _, pt in ipairs(pts) do
      local node = get_owner_node(pt)
      if node then
        if node.needed_by and node.needed_by[old_id] then
          node.needed_by[old_id] = nil
          node.needed_by[new_id] = true
        end
        if node.patrol_owners and node.patrol_owners[old_id] then
          node.patrol_owners[old_id] = nil
          node.patrol_owners[new_id] = true
        end
      end
    end
  end

  
  common_path.migrate_vehicle_point_owners = function(state, old_id, new_id)
    if not (state and old_id and new_id) or old_id == new_id then return end
    migrate_point_list_owner(state.path, old_id, new_id)
    if state.patrol_leg_nodes then
      for _, leg_nodes in pairs(state.patrol_leg_nodes) do
        migrate_point_list_owner(leg_nodes, old_id, new_id)
      end
    end
  end
end
