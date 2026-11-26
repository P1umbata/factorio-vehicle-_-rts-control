


return function(driving)
  local convoy = {}
  driving.convoy = convoy

  
  require("scripts.driving.convoy.formation")(convoy)
  require("scripts.driving.convoy.routing")(convoy)
  require("scripts.driving.convoy.turnstile")(convoy)
  require("scripts.driving.convoy.overtake")(convoy)
  require("scripts.driving.convoy.speed_control")(convoy)
  require("scripts.driving.convoy.cruise_control")(convoy)

  
  
  
  
  
  
  
  
  
  convoy.tick_vehicle = function(state, vehicle)
    
    if state.convoy_status == "cruising" then
      local cdata = state.convoy_id and mod.active_convoys and mod.active_convoys[state.convoy_id]
      local has_active_queue = (cdata and ((cdata.order_queue and #cdata.order_queue > 0) or cdata.is_patrol or cdata.is_queue_order))
                            or state.is_patrol or state.is_queue_order
      if not has_active_queue then
        
        local has_throat_out = false
        if state.path then
          for _, pt in ipairs(state.path) do
            if pt.is_throat_out then
              has_throat_out = true
              break
            end
          end
        end
        
        if not has_throat_out and (state.departed and (game.tick - state.departed) > 60) then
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
