


return function(driving)
  local convoy = {}
  driving.convoy = convoy

  convoy.has_path_flag = function(state, flag_key)
    local path = state and state.path
    if not path then return false end
    local n = #path
    if n == 0 then return false end

    local cache = state._path_flag_cache
    if cache and cache.ref == path and cache[flag_key] ~= nil then
      local cached_val = cache[flag_key]
      if (not cached_val and n <= cache.len) or (n == cache.len and path[1] == cache.first) then
        return cached_val
      end
    end

    local found = false
    for i = 1, n do
      local pt = path[i]
      if pt and pt[flag_key] then
        found = true
        break
      end
    end

    if not cache or cache.ref ~= path or n ~= cache.len or path[1] ~= cache.first then
      cache = { ref = path, len = n, first = path[1] }
      state._path_flag_cache = cache
    end
    cache[flag_key] = found
    return found
  end

  
  require("scripts.driving.convoy.formation")(convoy)
  require("scripts.driving.convoy.routing")(convoy)
  require("scripts.driving.convoy.turnstile")(convoy)
  require("scripts.driving.convoy.overtake")(convoy)

  
  
  
  
  
  
  
  
  
  convoy.tick_vehicle = function(state, vehicle)
    
    if state.convoy_status == "cruising" then
      local cdata = state.convoy_id and mod.active_convoys and mod.active_convoys[state.convoy_id]
      local has_active_queue = (cdata and ((cdata.order_queue and #cdata.order_queue > 0) or cdata.is_patrol or cdata.is_queue_order))
                            or state.is_patrol or state.is_queue_order
      if not has_active_queue then
        
        if (state.departed and (game.tick - state.departed) > 60) and not convoy.has_path_flag(state, "is_throat_out") then
          state.drive_mode = "goto_point"
          state.convoy_id = nil
          state.convoy_status = nil
          state.yield_to_vehicle_id = nil
          state.departure_tick = nil
        end
      end
    end

    
    if convoy.check_launch_release then
      convoy.check_launch_release(state, vehicle)
    end
  end

  return convoy
end
