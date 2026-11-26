return function(common_vehicle)
  
  
  
  common_vehicle.add_vehicle_selected_rendering = function(vehicle_or_state)
    AD.entered_function({vehicle_or_state})

    AD.assert(vehicle_or_state, {"LuaEntity", "table"}, "vehicle or vehicle state")

    local vehicle, state
    if vehicle_or_state.object_name == "LuaEntity" then
      vehicle = vehicle_or_state
      state = vehicle.valid and mod.vehicles[vehicle.unit_number]
    else
      state = vehicle_or_state
      vehicle = state.entity
    end

    if state and vehicle and vehicle.valid then
      local old = AD.ascertain_rendering(state.selected)
      if old and old.valid then
        old.destroy()
      end
      if common_vehicle.store_orig_color and not (mod.vehicles_orig_color and mod.vehicles_orig_color[vehicle.unit_number]) then
        common_vehicle.store_orig_color(vehicle)
      end
      if mod.controlled_vehicles and vehicle.unit_number then
        mod.controlled_vehicles[vehicle.unit_number] = true
      end
      state.selected = true
      if common_vehicle.reset_color then
        common_vehicle.reset_color(vehicle)
      end
    end

    AD.entered_function("leave")
    return true
  end

  common_vehicle.remove_vehicle_selected_rendering = function(vehicle)
    AD.entered_function({vehicle})

    AD.assert(vehicle, "LuaEntity")

    local state = vehicle.valid and mod.vehicles[vehicle.unit_number]
    if not state then
      AD.entered_function(AD.EMPTY_TAB, "leave", "no state")
      return
    end

    local selected = state.selected and AD.ascertain_rendering(state.selected)
    if selected and selected.valid then
      selected.destroy()
    end
    state.selected = nil

    if common_vehicle.reset_color then
      common_vehicle.reset_color(vehicle)
    end

    AD.entered_function("leave")
  end

  
  
  
  common_vehicle.clear_autopilot_destinations = function(state)
    AD.entered_function({state})

    if not state then return end
    local vehicle = state.entity

    if vehicle and vehicle.valid and (vehicle.type == "spider-vehicle" or common_vehicle.is_spider_vehicle(state)) then
      vehicle.autopilot_destination = nil
      if vehicle.stop_spider then
        vehicle.stop_spider()
      end
    end

    AD.entered_function("leave")
  end

  
  
  
  
  common_vehicle.sync_spider_autopilot = function(state, vehicle)
    if not state then return end
    vehicle = vehicle or state.entity
    if not (vehicle and vehicle.valid) then return end
    if not (vehicle.type == "spider-vehicle" or state.is_spider) then return end

    
    local is_waypoint_waiting = (state.waypoint_wait_until_tick and state.waypoint_wait_until_tick > game.tick)
                             or (state.convoy_id and mod.active_convoys and mod.active_convoys[state.convoy_id] and mod.active_convoys[state.convoy_id].waypoint_wait_until_tick and mod.active_convoys[state.convoy_id].waypoint_wait_until_tick > game.tick)
    if is_waypoint_waiting or (state.drive_mode == "convoy" and state.convoy_status == "waiting_launch_turn") then
      vehicle.autopilot_destination = nil
      if vehicle.stop_spider then
        vehicle.stop_spider()
      end
      return
    end

    
    if state.drive_mode == "convoy" and state.convoy_status == "cruising" then
      local is_flying = (common_vehicle.is_flying_vehicle and common_vehicle.is_flying_vehicle(vehicle))
      if not is_flying and state.convoy_front then
        local front_state = mod.vehicles and mod.vehicles[state.convoy_front]
        local front_entity = front_state and front_state.entity
        if front_entity and front_entity.valid and front_entity.surface == vehicle.surface and front_state.convoy_status == "cruising" then
          local my_r = AD_calc and AD_calc.get_aura_radius and AD_calc.get_aura_radius(vehicle) or 2.0
          local front_r = AD_calc and AD_calc.get_aura_radius and AD_calc.get_aura_radius(front_entity) or 2.0
          local safe_gap = my_r + front_r + 1.5
          local dist_to_front = math.sqrt((front_entity.position.x - vehicle.position.x)^2 + (front_entity.position.y - vehicle.position.y)^2)

          local is_front_stopped = false
          if front_entity.type == "spider-vehicle" or (front_state and front_state.is_spider) then
            is_front_stopped = (not front_entity.autopilot_destination) or (front_state.convoy_status == "waiting_launch_turn")
          else
            is_front_stopped = math.abs(front_entity.speed or 0) < 0.02
          end

          local should_stop = false
          if state.convoy_headway_wait then
            if is_front_stopped or dist_to_front <= (safe_gap + 0.8) then
              should_stop = true
            else
              state.convoy_headway_wait = nil
            end
          else
            if dist_to_front <= safe_gap or (is_front_stopped and dist_to_front <= (safe_gap + 1.0)) then
              should_stop = true
              state.convoy_headway_wait = true
            end
          end

          if should_stop then
            while vehicle.autopilot_destinations and #vehicle.autopilot_destinations > 0 do
              vehicle.autopilot_destination = nil
            end
            if vehicle.stop_spider then
              vehicle.stop_spider()
            end
            return
          end
        end
      end
    else
      state.convoy_headway_wait = nil
    end

    
    if state.path and #state.path > 0 and state.path[1] and state.path[1].position then
      local target = state.path[1].position
      local cur = vehicle.autopilot_destination
      
      if (not cur) or (vehicle.autopilot_destinations and #vehicle.autopilot_destinations > 1) or
         (math.abs(cur.x - target.x) > 0.05 or math.abs(cur.y - target.y) > 0.05) then
        vehicle.autopilot_destination = target
      end
    else
      local is_awaiting_path = state.path_request or state.is_awaiting_engine_path or state.is_rescue_routing
      if not is_awaiting_path then
        if vehicle.autopilot_destination or (vehicle.autopilot_destinations and #vehicle.autopilot_destinations > 0) then
          vehicle.autopilot_destination = nil
        end
      end
    end
  end

  common_vehicle.notify = function(state, msg)
    
    return
  end

  
  
  
  common_vehicle.show_floating_text = function(vehicle_or_state, text, color)
    local vehicle = vehicle_or_state
    if type(vehicle_or_state) == "table" and not vehicle_or_state.object_name and vehicle_or_state.entity then
      vehicle = vehicle_or_state.entity
    end
    if not (vehicle and vehicle.valid and vehicle.surface and vehicle.surface.valid) then return end

    local surface = vehicle.surface
    local pos = { x = vehicle.position.x, y = vehicle.position.y - 1.0 }
    local col = color or { r = 1.0, g = 0.25, b = 0.25 }

    if game and game.connected_players then
      for _, player in pairs(game.connected_players) do
        if player and player.valid and player.surface and player.surface.index == surface.index then
          pcall(function()
            player.create_local_flying_text{
              text = text,
              position = pos,
              surface = surface,
              color = col,
              time_to_live = 120
            }
          end)
        end
      end
    end
  end

  
  
  
  common_vehicle.restore_renderings = function(vehicle, custom_name_id)
    AD.entered_function({vehicle, custom_name_id})

    AD.assert(vehicle, {"LuaEntity", "number"}, "vehicle or unit_number")
    AD.assert(custom_name_id, {"LuaRenderObject", "number", "nil"}, "rendering ID or nil")

    local v_id = (type(vehicle) == "number") and vehicle or
                  vehicle.valid and vehicle.unit_number

    local state, named
    if v_id then
      state = mod.vehicles[v_id]
      named = mod.named_vehicles.by_id[v_id]
    end

    local render_object

    if state and state.selected then
      render_object = AD.ascertain_rendering(state.selected)
      if render_object and render_object.valid then
        render_object.destroy()
      end
      state.selected = true
    end

    if named then
      if custom_name_id then
        named.render_text_id = custom_name_id
      else
        render_object = AD.ascertain_rendering(named.render_text_id)
        if not (render_object and render_object.valid) then
          render_object = common_vehicle.add_vehicle_name_rendering(
                                  named.named_by, vehicle, named.name)
          named.render_text_id = render_object and render_object.valid and render_object.id
        end
      end
    end

    AD.entered_function(AD.EMPTY_TAB, "leave")
  end
end
