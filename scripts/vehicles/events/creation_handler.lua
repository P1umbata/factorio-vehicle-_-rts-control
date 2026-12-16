return function(common_vehicle)
  
  
  
  common_vehicle.on_built_entity = function(event)

    local vehicle = event.entity
    common_vehicle.store_grid(vehicle)

  end

  
  
  
  common_vehicle.on_entity_replaced = function(event)

    local old_id = event.old_entity_unit_number or (event.old_entity and event.old_entity.valid and event.old_entity.unit_number)
    local old_state = old_id and mod.vehicles[old_id]
    local new_entity = event.new_entity or event.entity
    local is_new_valid_vehicle = new_entity and new_entity.valid and AD_vehicle.is_autodrive_vehicle(new_entity)

    if not is_new_valid_vehicle then
      
      if old_state then
        AD_vehicle.remove_vehicle(old_state, {dying = true})
      elseif old_id then
        if mod.named_vehicles and mod.named_vehicles.by_id and mod.named_vehicles.by_id[old_id] then
          AD_vehicle.remove_vehicle_name(old_id, {keep_gui = true}, script.mod_name)
        end
        if mod.vehicles_orig_color and mod.vehicles_orig_color[old_id] then
          mod.vehicles_orig_color[old_id] = nil
        end
        if mod.controlled_vehicles and old_id and mod.controlled_vehicles[old_id] then
          mod.controlled_vehicles[old_id] = nil
        end
        for _, f_data in pairs(mod.force_data or AD.EMPTY_TAB) do
          if f_data.vehicles and f_data.vehicles[old_id] then
            f_data.vehicles[old_id] = nil
          end
        end
      end
      return
    end

    local new_id = event.new_entity_unit_number or new_entity.unit_number

    
    local new_name = old_id and mod.named_vehicles.by_id[old_id] and
                                mod.named_vehicles.by_id[old_id].name
    if new_name then
      local player = mod.named_vehicles.by_id[old_id].named_by
      local args = {
        player = player,
        vehicle = new_entity,
        new_name = new_name,
      }
      local passon_flags = {
        restore = true,
      }
      AD_vehicle.edit_vehicle_name(args, passon_flags, script.mod_name)
    end

    
    local v_colors = mod.vehicles_orig_color
    local new_color = v_colors[old_id] and v_colors[old_id].color and
                        util.table.deepcopy(v_colors[old_id].color)

    v_colors[new_id] = {
      entity = new_entity,
      color = new_color or util.table.deepcopy(new_entity.color)
    }
    v_colors[old_id] = nil

    if mod.controlled_vehicles and old_id and mod.controlled_vehicles[old_id] then
      mod.controlled_vehicles[old_id] = nil
      mod.controlled_vehicles[new_id] = true
    end

    
    AD_gui.swap_vehicle_on_guis(old_id, new_entity)

    
    if old_state and new_entity and new_entity.valid then
      if old_id and old_id ~= new_id and AD_path and AD_path.cancel_active_path_requests then
        AD_path.cancel_active_path_requests(old_state)
      end

      local new_state = old_state
      new_state.id = new_id
      new_state.entity = new_entity
      new_state.entity_name = new_entity.name
      new_state.last_position = new_entity.position
      new_state.last_surface = new_entity.surface
      new_state.last_force = new_entity.force
      mod.vehicles[new_id] = new_state
      if old_id and old_id ~= new_id then
        mod.vehicles[old_id] = nil

        if AD_path and AD_path.master_migrate_vehicle_network then
          AD_path.master_migrate_vehicle_network(old_id, new_id, new_state)
        end
        if AD_path and AD_path.migrate_vehicle_point_owners then
          AD_path.migrate_vehicle_point_owners(new_state, old_id, new_id)
        end

        
        local cdata = new_state.convoy_id and mod.active_convoys and mod.active_convoys[new_state.convoy_id]
        if cdata then
          if cdata.leader_id == old_id then cdata.leader_id = new_id end
          for _, arr in ipairs({ cdata.vehicles, cdata.launch_queue }) do
            if arr then
              for idx, v in ipairs(arr) do
                if v == old_id then arr[idx] = new_id end
              end
            end
          end
          for _, map in ipairs({ cdata.cleared_vehicles, cdata.arrived_vehicles }) do
            if map and map[old_id] ~= nil then
              map[new_id] = map[old_id]
              map[old_id] = nil
            end
          end
          for _, m_vid in ipairs(cdata.vehicles or {}) do
            local mst = mod.vehicles and mod.vehicles[m_vid]
            if mst then
              if mst.convoy_leader == old_id then mst.convoy_leader = new_id end
              if mst.convoy_front == old_id then mst.convoy_front = new_id end
              if mst.convoy_rear == old_id then mst.convoy_rear = new_id end
              if mst.yield_to_vehicle_id == old_id then mst.yield_to_vehicle_id = new_id end
            end
          end
        end

        
        if new_state.escort_followers then
          for f_id in pairs(new_state.escort_followers) do
            local fst = mod.vehicles and mod.vehicles[f_id]
            if fst and fst.follow_vehicle_id == old_id then
              fst.follow_vehicle_id = new_id
            end
          end
        end
        if new_state.follow_vehicle_id then
          local lst = mod.vehicles and mod.vehicles[new_state.follow_vehicle_id]
          if lst and lst.escort_followers and lst.escort_followers[old_id] then
            lst.escort_followers[old_id] = nil
            lst.escort_followers[new_id] = true
          end
        end
      end

      local force = new_entity.force
      local f_data = force and mod.force_data and mod.force_data[force.name]
      if f_data and f_data.vehicles then
        f_data.vehicles[new_id] = new_entity
        f_data.vehicles[old_id] = nil
      end

      
      for _, p_data in pairs(mod.player_data or AD.EMPTY_TAB) do
        if p_data.last_selected_units and p_data.last_selected_units[old_id] then
          p_data.last_selected_units[old_id] = nil
          p_data.last_selected_units[new_id] = new_entity
        end
      end

      
      local function reset_patrol_legs_for_reroute(st)
        st.pending_extensions = nil
        st.is_awaiting_extension_path = nil
        st.is_replenishing_patrol = nil
        if st.patrol_leg_nodes then
          for _, leg_nodes in pairs(st.patrol_leg_nodes) do
            if AD_path and AD_path.release_path_points then
              AD_path.release_path_points(leg_nodes, new_id, false, { release_patrol = true })
            end
          end
          st.patrol_leg_nodes = nil
        end
      end

      new_state.turn_profile_cache = nil
      new_state.landing_spot_check = nil
      new_state.fuel_speed_dirty = true
      new_state.fixed_lookahead_dirty = true

      local has_active_path = (new_state.path and #new_state.path > 0)
      local is_flying = AD_vehicle and AD_vehicle.is_flying_vehicle and AD_vehicle.is_flying_vehicle(new_entity)

      local function pop_front_waypoint(st, vid)
        local popped = table.remove(st.path, 1)
        if popped and AD_path and AD_path.release_path_point then
          AD_path.release_path_point(popped, vid)
        end
      end

      local function restore_locked_goal_segment(st)
        local g = st and st.goal
        local gpos = g and (g.position or g)
        if not (st and gpos and gpos.x and gpos.y) then return end
        st.path = { { position = { x = gpos.x, y = gpos.y } } }
        st.repath_after_tick = nil
        if AD_path and AD_path.sync_path_renderings then
          AD_path.sync_path_renderings(st)
        end
      end

      if is_flying then
        new_state.movement_type = "flying"
        new_state.is_flying = true
        new_state.is_taking_off = nil

        if has_active_path and new_state.goal and not new_state.arrived then
          
          if new_state.runway_end and #new_state.path > 1 then
            local r_end = new_state.runway_end
            local max_chk = math.min(4, #new_state.path - 1)
            local trim_until = 0
            for idx = 1, max_chk do
              local pt = new_state.path[idx]
              local ppos = pt and (pt.position or pt)
              if ppos and math.abs(ppos.x - r_end.x) < 0.25 and math.abs(ppos.y - r_end.y) < 0.25 then
                trim_until = idx
                break
              end
            end
            for _ = 1, trim_until do
              pop_front_waypoint(new_state, new_id)
            end
          end
          new_state.runway_end = nil
          new_state.repath_after_tick = nil
          if AD_path and AD_path.sync_path_renderings then
            AD_path.sync_path_renderings(new_state)
          end
        else
          new_state.runway_end = nil
          if new_state.locked_airplane_route then
            if new_state.goal and not new_state.arrived and not new_state.has_reached_final_segment then
              restore_locked_goal_segment(new_state)
            end
          else
            if new_state.is_patrol then
              reset_patrol_legs_for_reroute(new_state)
            end
            if new_state.goal and not new_state.arrived and AD_path and AD_path.request_path_flying then
              AD_path.request_path_flying(new_state)
            end
          end
        end
      else
        new_state.movement_type = (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(new_entity)) or "ground"
        new_state.is_flying = false
        if not new_state.is_taking_off then
          new_state.runway_end = nil
        end

        if has_active_path and new_state.goal and not new_state.arrived then
          new_state.repath_after_tick = nil
          
          if not new_state.is_taking_off then
            new_state.landing_start = nil
            local vpos = new_entity.position
            if vpos then
              while #new_state.path > 1 do
                local p1 = new_state.path[1] and (new_state.path[1].position or new_state.path[1])
                local p2 = new_state.path[2] and (new_state.path[2].position or new_state.path[2])
                if not (p1 and p2) then break end
                local sx = p2.x - p1.x
                local sy = p2.y - p1.y
                local vx = vpos.x - p1.x
                local vy = vpos.y - p1.y
                local seg_sq = sx * sx + sy * sy
                if seg_sq > 0.01 and (vx * sx + vy * sy) > 0 and (vx * vx + vy * vy) < seg_sq then
                  pop_front_waypoint(new_state, new_id)
                else
                  break
                end
              end
            end
          end
          if AD_path and AD_path.sync_path_renderings then
            AD_path.sync_path_renderings(new_state)
          end
        else
          if new_state.locked_airplane_route then
            if new_state.goal and not new_state.arrived and not new_state.has_reached_final_segment then
              restore_locked_goal_segment(new_state)
            end
          else
            if new_state.is_patrol then
              reset_patrol_legs_for_reroute(new_state)
            end
            if new_state.goal and not new_state.arrived and not new_state.has_reached_final_segment then
              if AD_path and AD_path.replace_vehicle_path then
                AD_path.replace_vehicle_path(new_state, {})
              else
                new_state.path = nil
              end
              if AD_path and AD_path.request_path then
                local bbox = AD_path.master_get_expanded_bounding_box and AD_path.master_get_expanded_bounding_box(new_entity, new_state)
                AD_path.request_path(new_state, bbox)
              end
            end
          end
        end
      end
    end

    
    for s, state in pairs(mod.vehicles) do
      if state.bounce and state.bounce.hit_at_side_by == old_id then
        state.bounce.hit_at_side_by = new_id
      end
    end

    for v, v_data in pairs(mod.bouncing_other or AD.EMPTY_TAB) do
      if v_data.bounce and v_data.bounce.hit_at_side_by == old_id then
        v_data.bounce.hit_at_side_by = new_id
      end
    end

  end
end
