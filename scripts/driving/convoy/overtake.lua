




return function(convoy)

  
  local ENABLE_CONVOY_OVERTAKE = false

  
  
  
  
  convoy.swap_chain_vehicles = function(state_b, state_a, convoy_data)
    if not ENABLE_CONVOY_OVERTAKE then return end
    if not (state_b and state_a and convoy_data and convoy_data.vehicles) then return end

    local idx_a = state_a.convoy_index
    local idx_b = state_b.convoy_index
    if not (idx_a and idx_b and idx_b == idx_a + 1) then return end

    local vid_a = state_a.id
    local vid_b = state_b.id

    convoy_data.vehicles[idx_a] = vid_b
    convoy_data.vehicles[idx_b] = vid_a

    state_b.convoy_index = idx_a
    state_a.convoy_index = idx_b

    state_b.convoy_front = (idx_a > 1) and convoy_data.vehicles[idx_a - 1] or nil
    state_b.convoy_rear = vid_a

    state_a.convoy_front = vid_b
    state_a.convoy_rear = (idx_b < #convoy_data.vehicles) and convoy_data.vehicles[idx_b + 1] or nil

    if idx_a > 1 then
      local prev_vid = convoy_data.vehicles[idx_a - 1]
      local prev_st = mod.vehicles and mod.vehicles[prev_vid]
      if prev_st then
        prev_st.convoy_rear = vid_b
      end
    end

    if idx_b < #convoy_data.vehicles then
      local next_vid = convoy_data.vehicles[idx_b + 1]
      local next_st = mod.vehicles and mod.vehicles[next_vid]
      if next_st then
        next_st.convoy_front = vid_a
      end
    end

    if idx_a == 1 then
      convoy_data.leader_id = vid_b
      state_b.convoy_front = nil
      AD.writeDebug("Convoy %s: Vehicle #%s overtook Leader #%s and became new Convoy Leader!",
                    {convoy_data.id, vid_b, vid_a})
    else
      AD.writeDebug("Convoy %s: Vehicle #%s overtook Vehicle #%s -> Swapped chain positions (%s <-> %s)",
                    {convoy_data.id, vid_b, vid_a, idx_a, idx_b})
    end
  end

  
  
  
  
  
  
  
  convoy.check_overtake = function(state, front_state, convoy_data, proj_forward, combined_half_len)
    if not ENABLE_CONVOY_OVERTAKE then
      return false
    end

    if proj_forward < -combined_half_len then
      convoy.swap_chain_vehicles(state, front_state, convoy_data)
      return true
    end

    return false
  end

end
