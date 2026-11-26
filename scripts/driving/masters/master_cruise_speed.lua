






return function(driving)

  driving.master_calculate_cruise_speed = function(distance, leader_speed, max_speed, d_min, d_mid, d_max, cap_max, cap_cruise)
    d_min = d_min or 3.0
    d_mid = d_mid or 6.5
    d_max = d_max or (d_mid + 6.0)

    max_speed = max_speed or 0.0
    if cap_max and cap_max > 0 then
      max_speed = math.min(max_speed, cap_max)
    end

    
    if distance <= d_min then
      return 0.0
    end

    
    if distance <= d_mid then
      if leader_speed and leader_speed > 0 then
        local target = leader_speed
        if cap_cruise and cap_cruise > 0 then
          target = math.min(target, cap_cruise)
        end
        return math.min(target, max_speed)
      elseif leader_speed == 0 then
        
        return 0.0
      else
        local cruise_speed = max_speed * 0.80
        if cap_cruise and cap_cruise > 0 then
          cruise_speed = math.min(cruise_speed, cap_cruise)
        end
        return cruise_speed
      end
    end

    
    return max_speed
  end

end

