return function(common_path)
  
  
  
  

  local DEFAULT_TICK_BUDGET = 3
  local QUEUE_TIMEOUT_TICKS = 300 

  
  
  
  common_path.enqueue_engine_request = function(state, ctx, path_args, mode, extra_data)
    local vehicle = (ctx and ctx.vehicle) or (state and state.entity)
    local surface = (ctx and ctx.surface) or (vehicle and vehicle.valid and vehicle.surface) or (path_args and path_args.surface)
    if not (path_args and surface and surface.valid) then
      return nil
    end

    mod.path_engine_queue = mod.path_engine_queue or {}
    mod.queued_engine_vehicles = mod.queued_engine_vehicles or {}

        local vid = (state and state.id) or (vehicle and vehicle.valid and vehicle.unit_number) or (extra_data and (extra_data.vehicle_id or extra_data.convoy_id)) or ("req_" .. game.tick .. "_" .. math.random(1000, 9999))
    local request_mode = mode or "standard"
    if request_mode == "convoy_extension" then
      vid = "convoy_ext_" .. tostring((extra_data and extra_data.convoy_id) or vid) .. "_" .. tostring((extra_data and extra_data.order and extra_data.order.target_idx) or math.random(1000, 9999))
    elseif request_mode == "path_extension" then
      vid = "path_ext_" .. tostring(vid) .. "_" .. tostring((extra_data and extra_data.waypoint_idx) or math.random(1000, 9999))
    end

    
    local entry = {
      vehicle_id       = vid,
      order_generation = (state and state.order_generation) or (extra_data and extra_data.order_generation),
      registered_tick  = game.tick,
      timeout_tick     = game.tick + QUEUE_TIMEOUT_TICKS,
      path_args        = path_args,
      mode             = request_mode,
      goal             = (ctx and ctx.goal) or (state and state.goal) or path_args.goal,
      retry_count      = 0,
      extra_data       = extra_data,
      surface          = surface,
      vehicle          = vehicle,
      state            = state,
    }

    
    if mod.queued_engine_vehicles[vid] then
      for i = 1, #mod.path_engine_queue do
        if mod.path_engine_queue[i].vehicle_id == vid then
          mod.path_engine_queue[i] = entry
          break
        end
      end
    else
      table.insert(mod.path_engine_queue, entry)
      mod.queued_engine_vehicles[vid] = true
    end

    
    if request_mode == "convoy_trunk" then
      local cid = extra_data and extra_data.convoy_id
      local cdata = cid and mod.active_convoys and mod.active_convoys[cid]
      if cdata then cdata.status = "waiting_master_path" end
    elseif request_mode == "convoy_extension" then
      local cid = extra_data and extra_data.convoy_id
      local cdata = cid and mod.active_convoys and mod.active_convoys[cid]
      if cdata then cdata.waiting_extension_path = true end
    elseif request_mode == "path_extension" then
      if state then state.is_awaiting_extension_path = true end
    elseif request_mode == "convoy_entry" then
      if state then
        state.is_awaiting_queue = true
        state.is_awaiting_engine_path = true
        state.is_driving = false
        if common_path.remove_path_rendering then
          common_path.remove_path_rendering(state)
        end
        state.path = nil
        if not state.is_spider then
          AD_vehicle.brake(state)
        end
      end
    elseif request_mode == "convoy_exit" then
      if state then state.is_awaiting_queue = true end
    else
      
      if state then
        state.is_awaiting_engine_path = true
        state.is_awaiting_queue = true
        state.status = "waiting_path"
        state.goal = (ctx and ctx.goal) or path_args.goal
        state.arrived = nil
        state.cleanup_after_tick = nil
        state.path = nil

        if common_path.remove_path_rendering then
          common_path.remove_path_rendering(state)
        end

        mod.vehicles = mod.vehicles or {}
        mod.vehicles[vid] = state

        if common_path.render_target then
          common_path.render_target(state)
        end

        AD_vehicle.notify(state, {"AUTODRIVE-messages.pathing"})

        if AD_sensors and AD_sensors.thought and AD_sensors.thought.request_state then
          AD_sensors.thought.request_state(state, "repath", 60)
        end

        if not state.is_spider then
          AD_vehicle.brake(state)
        end

        
        if common_path.advance_group_launch_queue then
          common_path.advance_group_launch_queue(state)
        end
      end
    end

    
    if not (mod.enable_optional_events and mod.enable_optional_events.on_tick) then
      if AD_events and AD_events.helper and AD_events.helper.enable_optional_events then
        AD_events.helper.enable_optional_events({"on_tick"})
      end
    end

    return state or entry
  end

  
  
  
  common_path.cancel_queued_engine_request = function(vehicle_id)
    if not vehicle_id then return end

    local v_str = tostring(vehicle_id)
    local pat_ext_prefix = "path_ext_" .. v_str .. "_"
    local con_ext_prefix = "convoy_ext_" .. v_str .. "_"

    if mod.queued_engine_vehicles then
      mod.queued_engine_vehicles[vehicle_id] = nil
      mod.queued_engine_vehicles[v_str] = nil
    end

    if mod.path_engine_queue then
      for i = #mod.path_engine_queue, 1, -1 do
        local entry = mod.path_engine_queue[i]
        local matches = false
        if entry.vehicle_id == vehicle_id or tostring(entry.vehicle_id) == v_str then
          matches = true
        elseif type(entry.vehicle_id) == "string" and (entry.vehicle_id:find(pat_ext_prefix, 1, true) or entry.vehicle_id:find(con_ext_prefix, 1, true)) then
          matches = true
        elseif entry.extra_data and (entry.extra_data.vehicle_id == vehicle_id or tostring(entry.extra_data.vehicle_id) == v_str or entry.extra_data.convoy_id == vehicle_id or tostring(entry.extra_data.convoy_id) == v_str) then
          matches = true
        elseif entry.state and (entry.state.id == vehicle_id or tostring(entry.state.id) == v_str) then
          matches = true
        elseif entry.vehicle and entry.vehicle.valid and (entry.vehicle.unit_number == vehicle_id or tostring(entry.vehicle.unit_number) == v_str) then
          matches = true
        end

        if matches then
          if mod.queued_engine_vehicles and entry.vehicle_id then
            mod.queued_engine_vehicles[entry.vehicle_id] = nil
          end
          table.remove(mod.path_engine_queue, i)
        end
      end
    end

    local state = mod.vehicles and mod.vehicles[vehicle_id]
    if state and state.is_awaiting_queue then
      state.is_awaiting_queue = nil
      if state.status == "waiting_path" then
        state.status = nil
      end
      if not state.path_request then
        state.is_awaiting_engine_path = nil
      end
    end
  end

  
  
  
  local function clear_queued_state_flags(item, state)
    if state then
      state.is_awaiting_queue = nil
      state.is_awaiting_engine_path = nil
      state.is_awaiting_extension_path = nil
      if state.status == "waiting_path" then
        state.status = nil
      end
    end
    if item and item.mode == "convoy_extension" then
      local cid = (item.extra_data and item.extra_data.convoy_id) or item.convoy_id
      local cdata = cid and mod.active_convoys and mod.active_convoys[cid]
      if cdata then
        cdata.waiting_extension_path = nil
      end
    end
  end

  local function handle_queued_request_failure(item, state)
    if item.mode == "standard" or item.mode == "spider" then
      clear_queued_state_flags(item, state)
      if state and common_path.handle_path_failure_with_rescue then
        common_path.handle_path_failure_with_rescue(state)
      end
    elseif item.mode == "convoy_trunk" then
      local cid = (item.extra_data and item.extra_data.convoy_id) or item.convoy_id
      if cid and AD_driving and AD_driving.convoy and AD_driving.convoy.abort_convoy_to_standard then
        AD_driving.convoy.abort_convoy_to_standard(cid)
      end
    elseif item.mode == "convoy_extension" or item.mode == "path_extension" or item.mode == "convoy_entry" or item.mode == "convoy_exit" then
      clear_queued_state_flags(item, state)
    end
  end

  
  local function resolve_live_dispatch_entity(item, state)
    if item.mode == "convoy_trunk" or item.mode == "convoy_extension" then
      local cid = (item.extra_data and item.extra_data.convoy_id) or item.convoy_id
      local cdata = cid and mod.active_convoys and mod.active_convoys[cid]
      if not cdata then
        return nil, false
      end
      local ign = item.path_args and item.path_args.entity_to_ignore
      if ign and ign.valid then
        return ign, true
      end
      local lead_st = cdata.leader_id and mod.vehicles and mod.vehicles[cdata.leader_id]
      if lead_st and lead_st.entity and lead_st.entity.valid then
        return lead_st.entity, true
      end
      if cdata.vehicles then
        for _, member_id in ipairs(cdata.vehicles) do
          local m_st = mod.vehicles and mod.vehicles[member_id]
          if m_st and m_st.entity and m_st.entity.valid then
            return m_st.entity, true
          end
        end
      end
      return nil, false
    end

    local live_ent = nil
    if state and state.entity and state.entity.valid then
      live_ent = state.entity
    elseif item.vehicle and item.vehicle.valid then
      live_ent = item.vehicle
    elseif item.path_args and item.path_args.entity_to_ignore and item.path_args.entity_to_ignore.valid then
      live_ent = item.path_args.entity_to_ignore
    end
    if not (live_ent and live_ent.valid) then
      return nil, false
    end
    return live_ent, true
  end

  common_path.process_engine_path_queue = function(budget)
    local remaining_budget = budget or DEFAULT_TICK_BUDGET
    if not (mod.path_engine_queue and #mod.path_engine_queue > 0) then
      return
    end

    while remaining_budget > 0 and #mod.path_engine_queue > 0 do
      local item = table.remove(mod.path_engine_queue, 1)
      local vid = item.vehicle_id

      if mod.queued_engine_vehicles then
        mod.queued_engine_vehicles[vid] = nil
      end

      local state = item.state or (mod.vehicles and mod.vehicles[vid])
      local live_ent, entity_ok = resolve_live_dispatch_entity(item, state)
      local item_surf = (item.surface and item.surface.valid) and item.surface or nil
      if entity_ok and item_surf and live_ent and live_ent.valid and live_ent.surface ~= item_surf then
        entity_ok = false
      end
      local surf = (live_ent and live_ent.valid and live_ent.surface) or item_surf

      
      local is_stale = false
      if state and state.pending_stop ~= nil then
        is_stale = true
      elseif state and item.order_generation and state.order_generation and item.order_generation ~= state.order_generation then
        is_stale = true
      elseif (item.mode == "standard" or item.mode == "spider") and state and not state.is_awaiting_queue and not state.is_awaiting_engine_path then
        is_stale = true
      end

      if is_stale then
      elseif not (entity_ok and surf and surf.valid and item.path_args) then
        
        clear_queued_state_flags(item, state)
      elseif game.tick > item.timeout_tick then
        handle_queued_request_failure(item, state)
      else
        
        item.path_args.entity_to_ignore = (live_ent and live_ent.valid) and live_ent or nil
        local req_force = item.path_args.force
        if type(req_force) == "userdata" and not req_force.valid then
          item.path_args.force = (live_ent and live_ent.valid and live_ent.force) or nil
        end

        
        local req_id = surf.request_path(item.path_args)
        if req_id then
          remaining_budget = remaining_budget - 1
          if item.mode == "convoy_trunk" then
            mod.convoy_trunk_requests = mod.convoy_trunk_requests or {}
            local cid = (item.extra_data and item.extra_data.convoy_id) or item.convoy_id
            mod.convoy_trunk_requests[req_id] = cid
            local cdata = mod.active_convoys and mod.active_convoys[cid]
            if cdata then cdata.trunk_request_id = req_id end
          elseif item.mode == "convoy_entry" then
            mod.convoy_entry_requests = mod.convoy_entry_requests or {}
            mod.convoy_entry_requests[req_id] = item.extra_data
            if state then state.is_awaiting_queue = nil end
          elseif item.mode == "convoy_exit" then
            mod.convoy_exit_requests = mod.convoy_exit_requests or {}
            mod.convoy_exit_requests[req_id] = item.extra_data
            if state then state.is_awaiting_queue = nil end
          elseif item.mode == "convoy_extension" then
            mod.convoy_extension_requests = mod.convoy_extension_requests or {}
            mod.convoy_extension_requests[req_id] = item.extra_data
          elseif item.mode == "path_extension" then
            mod.path_extension_requests = mod.path_extension_requests or {}
            mod.path_extension_requests[req_id] = item.extra_data
            if state then state.is_awaiting_queue = nil end
          else
            
            if state then
              state.is_awaiting_queue = nil
              state.path_request = req_id
              state.path_request_tick = game.tick
              state.is_awaiting_engine_path = true
              state.goal = item.goal
            end
            mod.path_requests = mod.path_requests or {}
            mod.path_requests[req_id] = vid
            mod.path_request_modes = mod.path_request_modes or {}
            mod.path_request_modes[req_id] = item.mode
            mod.path_request_generations = mod.path_request_generations or {}
            mod.path_request_generations[req_id] = item.order_generation or (state and state.order_generation)
          end
        else
          
          if (item.retry_count or 0) < 3 then
            item.retry_count = (item.retry_count or 0) + 1
            table.insert(mod.path_engine_queue, item)
            if mod.queued_engine_vehicles then
              mod.queued_engine_vehicles[vid] = true
            end
            remaining_budget = remaining_budget - 1
          else
            handle_queued_request_failure(item, state)
          end
        end
      end
    end
  end

end
