


return function(common_vehicle)

  
  local prototype_metrics_cache = {}
  local last_cached_setting_buf = nil

  
  
  
  
  
  
  common_vehicle.master_get_vehicle_metrics = function(vehicle_or_state, state, options)
    local ent = vehicle_or_state
    if type(vehicle_or_state) == "table" and not vehicle_or_state.object_name and vehicle_or_state.entity then
      ent = vehicle_or_state.entity
      state = state or vehicle_or_state
    end

    
    local setting_buf = (mod and mod.settings and mod.settings.obstacle_clearance_buffer)
                     or (settings and settings.global and settings.global["autodrive-obstacle-clearance-buffer"] and settings.global["autodrive-obstacle-clearance-buffer"].value)
                     or 2.0
    if setting_buf ~= last_cached_setting_buf then
      for k in pairs(prototype_metrics_cache) do
        prototype_metrics_cache[k] = nil
      end
      last_cached_setting_buf = setting_buf
    end

    local is_proto_obj = (type(ent) == "table" and ent.object_name == "LuaEntityPrototype")
    local pname = (type(vehicle_or_state) == "string" and vehicle_or_state)
               or (ent and ent.valid and ent.name)
               or "fallback"
    local cached = prototype_metrics_cache[pname]

    if not cached then
      local proto = (is_proto_obj and ent)
                 or (ent and ent.valid and ent.object_name == "LuaEntity" and ent.prototype)
                 or (prototypes.entity and prototypes.entity[pname])

      local fallback_box = { left_top = {x = -1.0, y = -1.5}, right_bottom = {x = 1.0, y = 1.5} }
      local c_box = (proto and proto.valid and proto.collision_box)
                 or (type(ent) == "table" and not ent.object_name and ent.collision_box)
                 or fallback_box
      if not (c_box and c_box.left_top and c_box.right_bottom) then
        c_box = fallback_box
      end

      local v_w = math.abs(c_box.right_bottom.x - c_box.left_top.x)
      local v_h = math.abs(c_box.right_bottom.y - c_box.left_top.y)
      local v_size = math.max(v_w, v_h)
      local base_buf = setting_buf

      local half_size = v_size * 0.5
      local half_extent = half_size + base_buf
      local expanded_box = {
        left_top = {
          x = -half_extent,
          y = -half_extent
        },
        right_bottom = {
          x = half_extent,
          y = half_extent
        }
      }

      local mtype = (common_vehicle.resolve_raw_movement_type and common_vehicle.resolve_raw_movement_type(ent, proto))
                 or (ent and ent.valid and common_vehicle.master_get_vehicle_movement_type and common_vehicle.master_get_vehicle_movement_type(ent))
                 or "ground"

      local is_spider = (mtype == "spider") or (ent and ent.valid and ent.type == "spider-vehicle") or (proto and proto.type == "spider-vehicle")
      local is_flying = (mtype == "flying")
      local is_water  = (mtype == "water")

      local weight = 1000.0
      local rot_speed = 0.015
      if proto then
        if proto.weight then weight = proto.weight end
        if proto.type == "car" and proto.rotation_speed then
          rot_speed = proto.rotation_speed
        elseif proto.type == "spider-vehicle" and proto.torso_rotation_speed then
          rot_speed = proto.torso_rotation_speed
        end
      end
      local rot_factor = math.min(1.0, rot_speed / 0.025)
      local tank_driving = (proto and proto.type == "car" and proto.tank_driving == true) or false
      local steering_mode = is_spider and "spider" or (tank_driving and "tank" or "car")
      local can_turn_in_place = (steering_mode ~= "car")
      local turn_rate_rad = rot_speed * 2.0 * math.pi

      local base_friction = 1.0
      if ent and ent.valid and ent.object_name == "LuaEntity" and ent.type == "car" then
        local f_mod = ent.friction_modifier
        if f_mod and f_mod > 0 and f_mod < 40.0 then
          base_friction = f_mod
        end
      end

      local avoid_rocks = true
      local avoid_trees = true

      if not (ent and ent.valid) then
        avoid_rocks = true
        avoid_trees = true
      elseif is_flying or is_spider or is_water then
        avoid_rocks = false
        avoid_trees = false
      elseif mtype == "amphibious" then
        avoid_rocks = true
        avoid_trees = true
      else 
        local is_tank = (pname == "tank") or (string.find(pname, "tank") ~= nil) or (weight >= 10000)
        if is_tank then
          avoid_trees = false
          avoid_rocks = true
        else
          avoid_rocks = true
          avoid_trees = true
        end
      end

      local is_tank = (pname == "tank") or (string.find(pname, "tank") ~= nil) or (weight >= 10000)
      local is_airplane = (string.find(pname, "raven2") ~= nil)

      local v_mask = proto and proto.valid and proto.collision_mask
      local mask_layers = v_mask and (v_mask.layers or v_mask)

      cached = {
        pname         = pname,
        mtype         = mtype,
        is_spider     = is_spider,
        is_flying     = is_flying,
        is_water      = is_water,
        is_tank       = is_tank,
        is_airplane   = is_airplane,
        tank_driving  = tank_driving,
        steering_mode = steering_mode,
        can_turn_in_place = can_turn_in_place,
        weight        = weight,
        rotation_speed= rot_speed,
        turn_rate_rad = turn_rate_rad,
        rot_factor    = rot_factor,
        base_friction = base_friction,
        width         = v_w,
        height        = v_h,
        size          = v_size,
        radius        = v_size * 0.5,
        base_buf      = base_buf,
        margin        = base_buf,
        collision_box = c_box,
        expanded_box  = expanded_box,
        avoid_rocks   = avoid_rocks,
        avoid_trees   = avoid_trees,
        collision_mask= v_mask,
        mask_layers   = mask_layers,
      }
      prototype_metrics_cache[pname] = cached
    end

    
    local metrics = cached
    if state and state.reduced_margin and state.reduced_margin ~= cached.base_buf then
      local custom_margin = state.reduced_margin
      local half_extent = (cached.size * 0.5) + custom_margin
      metrics = {
        width         = cached.width,
        height        = cached.height,
        size          = cached.size,
        radius        = cached.radius,
        base_buf      = cached.base_buf,
        margin        = custom_margin,
        collision_box = cached.collision_box,
        expanded_box  = {
          left_top     = { x = -half_extent, y = -half_extent },
          right_bottom = { x =  half_extent, y =  half_extent },
        },
        avoid_rocks   = cached.avoid_rocks,
        avoid_trees   = cached.avoid_trees,
        tank_driving  = cached.tank_driving,
        steering_mode = cached.steering_mode,
        can_turn_in_place = cached.can_turn_in_place,
        rotation_speed= cached.rotation_speed,
        turn_rate_rad = cached.turn_rate_rad,
        rot_factor    = cached.rot_factor,
        mtype         = cached.mtype,
        is_spider     = cached.is_spider,
        is_flying     = cached.is_flying,
        is_water      = cached.is_water,
        is_tank       = cached.is_tank,
        is_airplane   = cached.is_airplane,
        weight        = cached.weight,
        base_friction = cached.base_friction,
      }
    end

    if type(options) == "string" then
      if options == "radius" then return metrics.radius
      elseif options == "size" then return metrics.size
      elseif options == "width" or options == "w" then return metrics.width
      elseif options == "height" or options == "h" then return metrics.height
      elseif options == "box" or options == "expanded_box" then return metrics.expanded_box
      elseif options == "c_box" or options == "collision_box" then return metrics.collision_box
      elseif options == "buffer" or options == "base_buf" then return metrics.base_buf
      elseif options == "margin" then return metrics.margin
      end
    end

    return metrics
  end

  common_vehicle.prototype_metrics_cache = prototype_metrics_cache

  
  
  
  
  common_vehicle.master_get_prototype_data = function(vehicle_or_state, state)
    return common_vehicle.master_get_vehicle_metrics(vehicle_or_state, state)
  end

  
  common_vehicle.master_get_vehicle_buffer = function(vehicle_or_state, state)
    local m = common_vehicle.master_get_vehicle_metrics(vehicle_or_state, state)
    return m.base_buf, m.expanded_box, m.size, m.collision_box, m.avoid_rocks, m.avoid_trees
  end

  
  common_vehicle.get_vehicle_dimensions = function(vehicle)
    local m = common_vehicle.master_get_vehicle_metrics(vehicle)
    return m.width, m.height
  end

end
