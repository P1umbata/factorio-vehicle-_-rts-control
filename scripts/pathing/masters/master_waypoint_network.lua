




return function(common_path)

  local cleanup_hooks = {}

  
  
  
  local function safe_destroy(obj)
    if not obj then return end
    local ok = pcall(function()
      if (type(obj) == "table" or type(obj) == "userdata") and obj.valid then
        obj.destroy()
      end
    end)
    if not ok then
      pcall(function()
        if (type(obj) == "table" or type(obj) == "userdata") and obj.valid then
          obj:destroy()
        end
      end)
    end
    pcall(function()
      if rendering and rendering.destroy then
        rendering.destroy(obj)
      end
    end)
  end

  
  
  
  common_path.master_register_node_cleanup_hook = function(hook_fn)
    if type(hook_fn) == "function" then
      table.insert(cleanup_hooks, hook_fn)
    end
  end

  local function trigger_cleanup_hooks(network_id, node_id, node)
    for _, fn in ipairs(cleanup_hooks) do
      pcall(fn, network_id, node_id, node)
    end
  end

  
  
  
  common_path.master_get_or_create_network = function(network_id, surface, force, owner_type, owner_id)
    if not network_id then return nil end
    mod.waypoint_networks = mod.waypoint_networks or {}
    local net = mod.waypoint_networks[network_id]
    if not net then
      local s_idx = (surface and surface.valid and surface.index) or 1
      local f_name = ((type(force) == "table" or type(force) == "userdata") and force.name) or (type(force) == "string" and force) or "player"
      net = {
        id = network_id,
        surface_index = s_idx,
        force_name = f_name,
        owner_type = owner_type or "vehicle",
        owner_id = owner_id,
        owners = {},
        nodes = {},
        first_node_id = nil,
        last_node_id = nil,
        node_count = 0,
        is_closed_loop = false,
        next_uid = 0,
      }
      if owner_id then
        net.owners[owner_id] = true
      end
      local prefix, raw_num = string.match(tostring(network_id), "^([vc])_(%d+)$")
      if prefix == "v" and raw_num then
        net.owners[tonumber(raw_num)] = true
      elseif prefix == "c" and raw_num then
        local cid = tonumber(raw_num)
        local cdata = cid and mod.active_convoys and mod.active_convoys[cid]
        if cdata and cdata.vehicles then
          for _, vid in ipairs(cdata.vehicles) do
            net.owners[vid] = true
          end
        end
      end
      mod.waypoint_networks[network_id] = net
    end
    return net
  end

  local function has_active_network_owners(net, network_id, exclude_vid)
    if not net then return false end
    if net.owners then
      for oid in pairs(net.owners) do
        if oid == exclude_vid or not (mod.vehicles and mod.vehicles[oid]) then
          net.owners[oid] = nil
        end
      end
      if next(net.owners) ~= nil then
        return true
      end
    end
    local raw_cid = string.match(tostring(network_id), "^c_(%d+)$")
    if raw_cid then
      local cid = tonumber(raw_cid)
      local cdata = cid and mod.active_convoys and mod.active_convoys[cid]
      if cdata and cdata.vehicles then
        for _, vid in ipairs(cdata.vehicles) do
          if vid ~= exclude_vid and mod.vehicles and mod.vehicles[vid] then
            return true
          end
        end
      end
    end
    return false
  end

  common_path.master_network_has_owners = function(network_id)
    local net = network_id and mod.waypoint_networks and mod.waypoint_networks[network_id]
    return has_active_network_owners(net, network_id, nil)
  end

  common_path.master_retain_network = function(network_id, vehicle_id_or_list)
    local net = network_id and mod.waypoint_networks and mod.waypoint_networks[network_id]
    if not (net and vehicle_id_or_list) then return end
    net.owners = net.owners or {}
    if type(vehicle_id_or_list) == "table" then
      for _, vid in ipairs(vehicle_id_or_list) do
        if vid then net.owners[vid] = true end
      end
    else
      net.owners[vehicle_id_or_list] = true
    end
  end

  common_path.master_release_network = function(network_id, vehicle_id, force_destroy)
    if not (network_id and mod.waypoint_networks and mod.waypoint_networks[network_id]) then return false end
    local net = mod.waypoint_networks[network_id]
    if vehicle_id and net.owners then
      net.owners[vehicle_id] = nil
    end
    if has_active_network_owners(net, network_id, vehicle_id) then
      return false
    end
    if force_destroy == false then
      
    end
    common_path.master_destroy_network(network_id, nil, { force_destroy = true })
    return true
  end

  common_path.master_destroy_network = function(network_id, vehicle_id, options)
    if not (network_id and mod.waypoint_networks and mod.waypoint_networks[network_id]) then return end
    local net = mod.waypoint_networks[network_id]
    local force_flag = options and options.force_destroy
    if vehicle_id ~= nil then
      if net.owners then
        net.owners[vehicle_id] = nil
      end
    end
    if not force_flag and has_active_network_owners(net, network_id, vehicle_id) then
      return false
    end
    local destroyed_dot = false
    if net.nodes then
      
      local node_list = {}
      for node_id, node in pairs(net.nodes) do
        table.insert(node_list, { id = node_id, node = node })
      end
      for _, item in ipairs(node_list) do
        local node_id = item.id
        local node = item.node
        trigger_cleanup_hooks(network_id, node_id, node)
        if node.renders then
          if node.renders.dot_game or node.renders.dot_chart then
            destroyed_dot = true
          end
          safe_destroy(node.renders.dot_game)
          safe_destroy(node.renders.dot_chart)
          safe_destroy(node.renders.line_game)
          safe_destroy(node.renders.line_chart)
          if node.renders.edge_seg and common_path.master_destroy_path_segment then
            common_path.master_destroy_path_segment(node.renders.edge_seg)
          end
          node.renders = nil
        end
        net.nodes[node_id] = nil
      end
    end
    mod.waypoint_networks[network_id] = nil

    if destroyed_dot and next(mod.waypoint_networks) and common_path.master_refresh_network_visuals then
      local drawn_dot_keys = {}
      for rem_id in pairs(mod.waypoint_networks) do
        common_path.master_refresh_network_visuals(rem_id, false, drawn_dot_keys)
      end
    end

    
    if mod.vehicles then
      for _, vst in pairs(mod.vehicles) do
        if vst.target_waypoint and vst.target_waypoint.network_id == network_id then
          vst.target_waypoint = nil
          vst.target_waypoint_id = nil
        end
      end
    end
    if mod.active_convoys then
      for _, cdata in pairs(mod.active_convoys) do
        if cdata.target_waypoint and cdata.target_waypoint.network_id == network_id then
          cdata.target_waypoint = nil
          cdata.target_waypoint_id = nil
        end
      end
    end
  end

  
  
  
  local function resolve_node_dot_color(is_p, custom_color, force_id)
    local alpha_mult = (is_p and AD and AD.get_patrol_visual_alpha_mult) and AD.get_patrol_visual_alpha_mult(force_id) or 1.0

    if custom_color then
      if AD and AD.premultiply_color then
        return AD.premultiply_color(custom_color, alpha_mult, 0.85)
      end
      local a = (custom_color.a or 0.85) * alpha_mult
      return { r = custom_color.r * a, g = custom_color.g * a, b = custom_color.b * a, a = a }
    end

    if common_path.master_get_path_line_style then
      local style_color = common_path.master_get_path_line_style(is_p, nil, force_id)
      if style_color then
        return style_color
      end
    end

    local gs = (mod and mod.settings) or {}
    local base = gs.patrol_path_color or { r = 0.75, g = 0.25, b = 0.95 }
    if AD and AD.premultiply_color then
      return AD.premultiply_color(base, alpha_mult, 0.85)
    end
    local a = (base.a or 0.85) * alpha_mult
    return { r = base.r * a, g = base.g * a, b = base.b * a, a = a }
  end

  local function draw_node_dots(surf, f_name, pos, is_p, custom_color)
    if not (surf and surf.valid and pos and pos.x and pos.y and is_p) then
      return nil, nil
    end
    local color = resolve_node_dot_color(is_p, custom_color, f_name)
    local dot_game = rendering.draw_circle({
      surface = surf,
      forces = { f_name },
      color = color,
      radius = 0.80,
      filled = true,
      target = { x = pos.x, y = pos.y },
      draw_on_ground = true,
      render_mode = "game",
    })
    local dot_chart = rendering.draw_circle({
      surface = surf,
      forces = { f_name },
      color = color,
      radius = 1.25,
      filled = true,
      target = { x = pos.x, y = pos.y },
      draw_on_ground = true,
      render_mode = "chart",
    })
    return dot_game, dot_chart
  end

  local function make_dot_pos_key(surface_index, x, y)
    return tostring(surface_index or 1) .. ":" .. tostring(math.floor((x or 0) * 2 + 0.5)) .. ":" .. tostring(math.floor((y or 0) * 2 + 0.5))
  end

  local function has_existing_dot_near(surface_index, x, y, exclude_net_id)
    if not (mod.waypoint_networks and x and y) then return false end
    for nid, n in pairs(mod.waypoint_networks) do
      if nid ~= exclude_net_id and type(n) == "table" and n.nodes then
        for _, nd in pairs(n.nodes) do
          if nd and nd.renders and nd.renders.dot_game and nd.renders.dot_game.valid then
            local nd_surf = nd.surface_index or n.surface_index or 1
            if nd_surf == (surface_index or 1) then
              local dx = (nd.x or 0) - x
              local dy = (nd.y or 0) - y
              if (dx * dx + dy * dy) < 0.25 then
                return true
              end
            end
          end
        end
      end
    end
    return false
  end

  common_path.master_create_node = function(network_id, surface, force, pos, next_node_id, options)
    if not (network_id and pos and pos.x and pos.y) then return nil end
    local net = common_path.master_get_or_create_network(network_id, surface, force)
    if not net then return nil end

    options = options or {}
    local node_id = options.node_id
    if not node_id then
      net.next_uid = (net.next_uid or 0) + 1
      node_id = "wpt_" .. tostring(net.next_uid)
    end

    
    
    if net.nodes and net.nodes[node_id] then
      local existing = net.nodes[node_id]
      if math.abs(existing.x - pos.x) < 0.01 and math.abs(existing.y - pos.y) < 0.01 then
        return node_id, existing
      end
      
      if existing.renders then
        safe_destroy(existing.renders.dot_game)
        safe_destroy(existing.renders.dot_chart)
        safe_destroy(existing.renders.line_game)
        safe_destroy(existing.renders.line_chart)
        if existing.renders.edge_seg and common_path.master_destroy_path_segment then
          common_path.master_destroy_path_segment(existing.renders.edge_seg)
        end
        existing.renders = nil
      end
    end

    local surf = surface or (net.surface_index and game.surfaces[net.surface_index])
    local f_name = ((type(force) == "table" or type(force) == "userdata") and force.name) or (type(force) == "string" and force) or net.force_name or "player"

    local is_p = true
    if options.is_patrol ~= nil then
      is_p = (options.is_patrol == true)
    elseif options.persistent ~= nil then
      is_p = (options.persistent == true)
    end

    
    local dot_game = nil
    local dot_chart = nil
    local allow_patrol_vis = (not is_p) or (not AD or not AD.is_patrol_visual_allowed) or AD.is_patrol_visual_allowed(f_name)
    local s_idx_eff = (surf and surf.valid and surf.index) or net.surface_index or 1
    if surf and surf.valid and not options.skip_dot and is_p and allow_patrol_vis and not has_existing_dot_near(s_idx_eff, pos.x, pos.y, nil) then
      dot_game, dot_chart = draw_node_dots(surf, f_name, pos, is_p, options.color)
    end

    local node = {
      id = node_id,
      network_id = network_id,
      x = pos.x,
      y = pos.y,
      surface_index = (surf and surf.valid and surf.index) or net.surface_index,
      force_name = f_name,
      next_node_id = nil,
      prev_node_id = nil,
      renders = {
        dot_game = dot_game,
        dot_chart = dot_chart,
        line_game = nil,
        line_chart = nil,
      },
      options = {
        is_patrol = is_p,
        persistent = is_p,
        skip_dot = options.skip_dot,
        color = options.color,
        wait_seconds = (options and options.wait_seconds) or (pos and pos.wait_seconds),
      },
      is_loop_waypoint = is_p,
      persistent = is_p,
      wait_seconds = (options and options.wait_seconds) or (pos and pos.wait_seconds),
    }

    net.nodes[node_id] = node
    net.node_count = (net.node_count or 0) + 1

    if not net.first_node_id then
      net.first_node_id = node_id
    end
    net.last_node_id = node_id

    
    if next_node_id and net.nodes[next_node_id] then
      common_path.master_link_nodes(network_id, node_id, next_node_id, options)
    end

    return node_id, node
  end

  
  
  
  common_path.master_clear_node_edge_render = function(network_id, node_id, keep_fallback_flag)
    local net = mod.waypoint_networks and mod.waypoint_networks[network_id]
    local node = net and node_id and net.nodes and net.nodes[node_id]
    if not node then return false end
    if not keep_fallback_flag then
      node.has_fallback_edge = nil
    end
    if node.renders and node.renders.edge_seg then
      if common_path.master_destroy_path_segment then
        common_path.master_destroy_path_segment(node.renders.edge_seg)
      end
      node.renders.edge_seg = nil
      return true
    end
    return false
  end

  
  
  
  common_path.master_link_nodes = function(network_id, from_id, to_id, options)
    local net = mod.waypoint_networks and mod.waypoint_networks[network_id]
    if not (net and from_id and to_id and net.nodes[from_id] and net.nodes[to_id]) then
      return false
    end

    local from_node = net.nodes[from_id]
    local to_node = net.nodes[to_id]

    
    common_path.master_clear_node_edge_render(network_id, from_id)

    from_node.next_node_id = to_id
    to_node.prev_node_id = from_id
    from_node.has_fallback_edge = true

    local surf = game.surfaces[from_node.surface_index or net.surface_index]
    if surf and surf.valid and common_path.master_draw_path_segment then
      local is_p = (options and options.is_patrol ~= nil) and options.is_patrol or (from_node.options and from_node.options.is_patrol) or true
      local f_pos = { x = from_node.x, y = from_node.y }
      local t_pos = { x = to_node.x, y = to_node.y }
      local f_name = from_node.force_name or net.force_name or "player"

      from_node.renders = from_node.renders or {}
      from_node.renders.edge_seg = common_path.master_draw_path_segment(surf, f_name, f_pos, t_pos, is_p, {
        skip_dot = true,
        color = options and options.color,
        width = options and options.width,
        ttl = 0,
      })
    end

    if to_id == net.first_node_id then
      net.is_closed_loop = true
    end

    return true
  end

  
  
  
  common_path.master_refresh_network_visuals = function(network_id, force_hide, drawn_dot_keys)
    local net = mod.waypoint_networks and mod.waypoint_networks[network_id]
    if not (net and net.nodes) then return end

    local force_id = net.force_name or "player"
    local allow_patrol_vis = (not force_hide) and ((not AD or not AD.is_patrol_visual_allowed) or AD.is_patrol_visual_allowed(force_id))
    local surf = net.surface_index and game and game.surfaces and game.surfaces[net.surface_index]

    for node_id, node in pairs(net.nodes) do
      local is_p = (node.options and node.options.is_patrol) or (node.is_loop_waypoint == true)
      if is_p then
        node.renders = node.renders or {}
        if not allow_patrol_vis then
          safe_destroy(node.renders.dot_game)
          safe_destroy(node.renders.dot_chart)
          node.renders.dot_game = nil
          node.renders.dot_chart = nil
          common_path.master_clear_node_edge_render(network_id, node_id, true)
        else
          local node_surf = (node.surface_index and game and game.surfaces and game.surfaces[node.surface_index]) or surf
          local f_name = node.force_name or force_id
          if node_surf and node_surf.valid and not (node.options and node.options.skip_dot) then
            local pos_key = drawn_dot_keys and make_dot_pos_key(node_surf.index, node.x, node.y)
            if pos_key and drawn_dot_keys[pos_key] then
              safe_destroy(node.renders.dot_game)
              safe_destroy(node.renders.dot_chart)
              node.renders.dot_game = nil
              node.renders.dot_chart = nil
            else
              if pos_key then
                drawn_dot_keys[pos_key] = true
              end
              local has_dot = (node.renders.dot_game and node.renders.dot_game.valid) or (node.renders.dot_chart and node.renders.dot_chart.valid)
              if not has_dot then
                safe_destroy(node.renders.dot_game)
                safe_destroy(node.renders.dot_chart)
                node.renders.dot_game, node.renders.dot_chart = draw_node_dots(
                  node_surf, f_name, node, true, node.options and node.options.color
                )
              end
            end
          end

          if node.has_fallback_edge and node.next_node_id and net.nodes[node.next_node_id] and node_surf and node_surf.valid and common_path.master_draw_path_segment then
            local seg = node.renders.edge_seg
            local seg_valid = seg and ((seg.game and seg.game.valid) or (seg.chart and seg.chart.valid))
            if not seg_valid then
              local to_node = net.nodes[node.next_node_id]
              node.renders.edge_seg = common_path.master_draw_path_segment(
                node_surf, f_name, { x = node.x, y = node.y }, { x = to_node.x, y = to_node.y }, true,
                { skip_dot = true, color = node.options and node.options.color, ttl = 0 }
              )
            end
          elseif not node.has_fallback_edge and node.renders.edge_seg then
            common_path.master_clear_node_edge_render(network_id, node_id, false)
          end
        end
      end
    end
  end

  
  
  
  common_path.master_unlink_nodes = function(network_id, from_id)
    local net = mod.waypoint_networks and mod.waypoint_networks[network_id]
    if not (net and from_id and net.nodes[from_id]) then return false end

    local from_node = net.nodes[from_id]
    local to_id = from_node.next_node_id
    if to_id and net.nodes[to_id] then
      net.nodes[to_id].prev_node_id = nil
    end

    from_node.next_node_id = nil
    from_node.has_fallback_edge = nil
    common_path.master_clear_node_edge_render(network_id, from_id)

    if to_id == net.first_node_id then
      net.is_closed_loop = false
    end

    return true
  end

  
  
  
  common_path.master_delete_node = function(network_id, node_id, reconnect_strategy)
    local net = mod.waypoint_networks and mod.waypoint_networks[network_id]
    if not (net and node_id and net.nodes[node_id]) then return false end

    local node = net.nodes[node_id]

    
    trigger_cleanup_hooks(network_id, node_id, node)

    
    if node.renders then
      safe_destroy(node.renders.dot_game)
      safe_destroy(node.renders.dot_chart)
      safe_destroy(node.renders.line_game)
      safe_destroy(node.renders.line_chart)
      if node.renders.edge_seg and common_path.master_destroy_path_segment then
        common_path.master_destroy_path_segment(node.renders.edge_seg)
      end
      node.renders = nil
    end

    local prev_id = node.prev_node_id
    local next_id = node.next_node_id

    
    if reconnect_strategy == "bridge" and prev_id and next_id and net.nodes[prev_id] and net.nodes[next_id] then
      common_path.master_link_nodes(network_id, prev_id, next_id, node.options)
    else
      if prev_id and net.nodes[prev_id] then
        common_path.master_unlink_nodes(network_id, prev_id)
      end
      if next_id and net.nodes[next_id] then
        net.nodes[next_id].prev_node_id = nil
      end
    end

    
    if mod.vehicles then
      for vid, vst in pairs(mod.vehicles) do
        if vst.target_waypoint and vst.target_waypoint.network_id == network_id and vst.target_waypoint.node_id == node_id then
          if next_id and net.nodes[next_id] then
            common_path.master_bind_vehicle_target(vid, network_id, next_id)
          else
            vst.target_waypoint = nil
            vst.target_waypoint_id = nil
          end
        end
      end
    end
    if mod.active_convoys then
      for cid, cdata in pairs(mod.active_convoys) do
        if cdata.target_waypoint and cdata.target_waypoint.network_id == network_id and cdata.target_waypoint.node_id == node_id then
          if next_id and net.nodes[next_id] then
            common_path.master_bind_convoy_target(cid, network_id, next_id)
          else
            cdata.target_waypoint = nil
            cdata.target_waypoint_id = nil
          end
        end
      end
    end

    
    if net.first_node_id == node_id then
      net.first_node_id = next_id
    end
    if net.last_node_id == node_id then
      net.last_node_id = prev_id
    end

    net.nodes[node_id] = nil
    net.node_count = math.max(0, (net.node_count or 1) - 1)

    return true
  end

  
  
  
  common_path.master_find_node_near = function(network_id, pos, radius)
    local net = mod.waypoint_networks and mod.waypoint_networks[network_id]
    if not (net and net.nodes and pos and pos.x and pos.y) then return nil end
    local r = radius or 2.0
    local r_sq = r * r
    for node_id, node in pairs(net.nodes) do
      local dx = node.x - pos.x
      local dy = node.y - pos.y
      if (dx * dx + dy * dy) <= r_sq then
        return node_id, node
      end
    end
    return nil
  end

  
  
  
  common_path.master_bind_vehicle_target = function(vehicle_id, network_id, node_id)
    if not (vehicle_id and mod.vehicles and mod.vehicles[vehicle_id]) then return false end
    local net = mod.waypoint_networks and mod.waypoint_networks[network_id]
    if not (net and node_id and net.nodes[node_id]) then return false end

    local node = net.nodes[node_id]
    local vst = mod.vehicles[vehicle_id]
    common_path.master_retain_network(network_id, vehicle_id)
    vst.target_waypoint = {
      network_id = network_id,
      node_id = node_id,
      target_position = { x = node.x, y = node.y },
      arrival_distance = 2.0,
    }
    vst.target_waypoint_id = node_id
    return true
  end

  common_path.master_advance_vehicle_target = function(vehicle_id)
    if not (vehicle_id and mod.vehicles and mod.vehicles[vehicle_id]) then return nil end
    local vst = mod.vehicles[vehicle_id]
    if not (vst.target_waypoint and vst.target_waypoint.network_id and vst.target_waypoint.node_id) then
      return nil
    end

    local net = mod.waypoint_networks and mod.waypoint_networks[vst.target_waypoint.network_id]
    if not (net and net.nodes) then
      vst.target_waypoint = nil
      vst.target_waypoint_id = nil
      return nil
    end

    local cur_node = net.nodes[vst.target_waypoint.node_id]
    if not cur_node then
      vst.target_waypoint = nil
      vst.target_waypoint_id = nil
      return nil
    end

    local next_id = cur_node.next_node_id
    if (not next_id or not net.nodes[next_id]) and net.is_closed_loop and net.first_node_id then
      next_id = net.first_node_id
    end
    if next_id and net.nodes[next_id] then
      common_path.master_bind_vehicle_target(vehicle_id, net.id, next_id)
      return next_id, net.nodes[next_id]
    end

    
    vst.target_waypoint = nil
    vst.target_waypoint_id = nil
    return nil
  end

  common_path.master_get_vehicle_target_node = function(vehicle_id)
    if not (vehicle_id and mod.vehicles and mod.vehicles[vehicle_id]) then return nil end
    local vst = mod.vehicles[vehicle_id]
    if not (vst.target_waypoint and vst.target_waypoint.network_id and vst.target_waypoint.node_id) then
      return nil
    end
    local net = mod.waypoint_networks and mod.waypoint_networks[vst.target_waypoint.network_id]
    return vst.target_waypoint.node_id, (net and net.nodes and net.nodes[vst.target_waypoint.node_id])
  end

  
  
  
  common_path.master_bind_convoy_target = function(convoy_id, network_id, node_id)
    if not (convoy_id and mod.active_convoys and mod.active_convoys[convoy_id]) then return false end
    local net = mod.waypoint_networks and mod.waypoint_networks[network_id]
    if not (net and node_id and net.nodes[node_id]) then return false end

    local node = net.nodes[node_id]
    local cdata = mod.active_convoys[convoy_id]
    if cdata.vehicles then
      common_path.master_retain_network(network_id, cdata.vehicles)
    end
    cdata.target_waypoint = {
      network_id = network_id,
      node_id = node_id,
      target_position = { x = node.x, y = node.y },
      arrival_distance = 2.0,
    }
    cdata.target_waypoint_id = node_id
    return true
  end

  common_path.master_advance_convoy_target = function(convoy_id)
    if not (convoy_id and mod.active_convoys and mod.active_convoys[convoy_id]) then return nil end
    local cdata = mod.active_convoys[convoy_id]
    local net_id = (cdata.target_waypoint and cdata.target_waypoint.network_id) or ("c_" .. tostring(convoy_id))
    local cur_node_id = (cdata.target_waypoint and cdata.target_waypoint.node_id) or cdata.target_waypoint_id

    local net = mod.waypoint_networks and mod.waypoint_networks[net_id]
    if not (net and net.nodes) then
      cdata.target_waypoint = nil
      cdata.target_waypoint_id = nil
      return nil
    end

    local cur_node = cur_node_id and net.nodes[cur_node_id]
    local next_id = cur_node and cur_node.next_node_id
    if (not next_id or not net.nodes[next_id]) and net.is_closed_loop and net.first_node_id then
      next_id = net.first_node_id
    end
    if not next_id and not cur_node and net.first_node_id then
      next_id = net.first_node_id
    end

    if next_id and net.nodes[next_id] then
      common_path.master_bind_convoy_target(convoy_id, net.id, next_id)
      return next_id, net.nodes[next_id]
    end

    cdata.target_waypoint = nil
    cdata.target_waypoint_id = nil
    return nil
  end

  common_path.master_get_node = function(network_id, node_id)
    if not (network_id and node_id and mod.waypoint_networks) then return nil end
    local net = mod.waypoint_networks[network_id]
    return net and net.nodes and net.nodes[node_id]
  end

  
  common_path.master_migrate_vehicle_network = function(old_id, new_id, state)
    if not (old_id and new_id) or old_id == new_id then return false end
    local old_net_id = "v_" .. tostring(old_id)
    local new_net_id = "v_" .. tostring(new_id)

    if mod.waypoint_networks then
      local old_net = mod.waypoint_networks[old_net_id]
      if old_net then
        if mod.waypoint_networks[new_net_id] and mod.waypoint_networks[new_net_id] ~= old_net then
          common_path.master_destroy_network(new_net_id, nil, { force_destroy = true })
        end
        mod.waypoint_networks[new_net_id] = old_net
        mod.waypoint_networks[old_net_id] = nil
        old_net.id = new_net_id
        old_net.owner_id = new_id
        old_net.owners = old_net.owners or {}
        old_net.owners[old_id] = nil
        old_net.owners[new_id] = true
        if old_net.nodes then
          for _, node in pairs(old_net.nodes) do
            node.network_id = new_net_id
          end
        end
      end

      for _, net in pairs(mod.waypoint_networks) do
        if type(net) == "table" and net.owners and net.owners[old_id] then
          net.owners[old_id] = nil
          net.owners[new_id] = true
        end
      end
    end

    if state then
      if state.target_waypoint and state.target_waypoint.network_id == old_net_id then
        state.target_waypoint.network_id = new_net_id
      end
      for _, list in ipairs({ state.loop_waypoints, state.patrol_spots, state.waypoints_by_id }) do
        if list then
          for _, wpt in pairs(list) do
            if type(wpt) == "table" and (not wpt.network_id or wpt.network_id == old_net_id) then
              wpt.network_id = new_net_id
            end
          end
        end
      end
    end
    return true
  end

end
