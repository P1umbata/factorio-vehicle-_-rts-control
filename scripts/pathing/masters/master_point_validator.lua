




local Collision = require("scripts.pathing.collision_helpers")

return function(common_path)

  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  common_path.master_validate_point = function(surface, pos, vehicle, state, options)
    if not (surface and surface.valid and pos and pos.x and pos.y) then
      return false
    end

    options = options or {}
    local mtype = options.mtype
    if not mtype and AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and vehicle and vehicle.valid then
      mtype = AD_vehicle.master_get_vehicle_movement_type(vehicle)
    end
    mtype = mtype or "ground"

    
    if mtype == "flying" or (not options.mtype and vehicle and vehicle.valid and AD_vehicle and AD_vehicle.is_flying_vehicle and AD_vehicle.is_flying_vehicle(vehicle)) then
      return true
    end

    
    local metrics = (AD_vehicle and AD_vehicle.master_get_vehicle_metrics and AD_vehicle.master_get_vehicle_metrics(vehicle, state))
    local base_buf = metrics and metrics.base_buf or 1.2
    local v_radius = metrics and metrics.radius or 1.0
    local auto_rocks = metrics and metrics.avoid_rocks
    local auto_trees = metrics and metrics.avoid_trees

    local avoid_rocks = (options.avoid_rocks ~= nil) and options.avoid_rocks or (auto_rocks ~= false)
    local avoid_trees = (options.avoid_trees ~= nil) and options.avoid_trees or (auto_trees ~= false)
    local clearance_radius = v_radius + base_buf

    
    local is_spider = (mtype == "spider" or (vehicle and vehicle.valid and vehicle.type == "spider-vehicle"))

    if is_spider then
      
      local tile = surface.get_tile(pos.x, pos.y)
      if not (tile and tile.valid) then return false end
      local tname = tile.name
      if tname == "out-of-map" or string.find(tname, "void") then
        return false
      end
    elseif mtype == "water" then
      
      local area = {{pos.x - v_radius, pos.y - v_radius}, {pos.x + v_radius, pos.y + v_radius}}
      local water_tiles = surface.count_tiles_filtered{area = area, collision_mask = "water_tile"}
      if water_tiles <= 0 then
        return false
      end
      
      local ground_tiles = surface.count_tiles_filtered{area = area, collision_mask = "ground_tile"}
      if ground_tiles > 0 then
        return false
      end
    elseif mtype == "ground" then
      
      local area = {{pos.x - clearance_radius, pos.y - clearance_radius}, {pos.x + clearance_radius, pos.y + clearance_radius}}
      local water_count = surface.count_tiles_filtered{area = area, collision_mask = "water_tile"}
      if water_count > 0 then
        return false
      end
      local tile = surface.get_tile(pos.x, pos.y)
      if not (tile and tile.valid) then return false end
      local tname = tile.name
      if tname == "out-of-map" or string.find(tname, "void") then
        return false
      end
    end

    
    if not options.ignore_entities then
      local search_radius = clearance_radius + 4.0
      local colliders = surface.find_entities_filtered{position = pos, radius = search_radius}
      local obs_opts = {
        selected_ids = options.selected_ids,
        mtype = mtype,
        avoid_rocks = avoid_rocks,
        avoid_trees = avoid_trees
      }

      for _, ent in ipairs(colliders) do
        if ent and ent.valid and (not vehicle or ent.unit_number ~= vehicle.unit_number) then
          if Collision.master_is_obstacle(ent, vehicle, obs_opts) then
            local e_box = ent.prototype and ent.prototype.collision_box or ent.collision_box
            local e_pos = ent.position
            local min_x = e_pos.x + (e_box and e_box.left_top.x or -0.5)
            local max_x = e_pos.x + (e_box and e_box.right_bottom.x or 0.5)
            local min_y = e_pos.y + (e_box and e_box.left_top.y or -0.5)
            local max_y = e_pos.y + (e_box and e_box.right_bottom.y or 0.5)

            local clamped_x = math.max(min_x, math.min(max_x, pos.x))
            local clamped_y = math.max(min_y, math.min(max_y, pos.y))
            local dx = pos.x - clamped_x
            local dy = pos.y - clamped_y
            local dist = math.sqrt(dx * dx + dy * dy)

            if dist < clearance_radius then
              return false
            end
          end
        end
      end
    end

    return true
  end

end
