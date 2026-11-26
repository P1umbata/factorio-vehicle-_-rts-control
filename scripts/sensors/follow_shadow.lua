




local follow_shadow = {}

local acceleration = defines.riding.acceleration
local direction = defines.riding.direction




follow_shadow.can_use_shadow_mode = function(follower_veh, leader_veh)
  if not (follower_veh and follower_veh.valid and leader_veh and leader_veh.valid) then
    return false
  end

  
  if follower_veh.name ~= leader_veh.name then
    return false
  end

  
  if follower_veh.surface ~= leader_veh.surface then
    return false
  end

  
  if follower_veh.get_driver() ~= nil then
    return false
  end

  return true
end




local function orientation_to_unit_vector(orient)
  local angle = (orient - 0.25) * 2 * math.pi
  return math.cos(angle), math.sin(angle)
end

local function vector_to_orientation(vx, vy)
  local angle = math.atan2(vy, vx)
  local orient = (angle / (2 * math.pi)) + 0.25
  return orient % 1.0
end

local function orientation_difference(current_orient, desired_orient)
  local diff = desired_orient - current_orient
  while diff > 0.5 do diff = diff - 1.0 end
  while diff < -0.5 do diff = diff + 1.0 end
  return diff
end




local function drive_shadow_car(state, follower_veh, leader_veh, slot_world_pos, slot_data)
  
  if state.aura_override_ticks and state.aura_override_ticks > 0 then
    return
  end

  local l_orient = leader_veh.orientation or 0

  
  
  
  local is_wing_turn = false
  local l_turn_side = slot_data and slot_data.leader_turn_side
  if not l_turn_side and leader_veh.type == "car" and leader_veh.riding_state then
    local r_dir = leader_veh.riding_state.direction
    if r_dir == defines.riding.direction.right then
      l_turn_side = "right"
    elseif r_dir == defines.riding.direction.left then
      l_turn_side = "left"
    end
  end

  if l_turn_side then
    local f_pos = follower_veh.position
    local v_dx = f_pos.x - leader_veh.position.x
    local v_dy = f_pos.y - leader_veh.position.y
    local l_ux, l_uy = orientation_to_unit_vector(l_orient)
    local cross = l_ux * v_dy - l_uy * v_dx
    local is_on_right = (cross > 0.5) or (slot_data and slot_data.wing == "right")
    local is_on_left = (cross < -0.5) or (slot_data and slot_data.wing == "left")
    local is_inner_wing = (l_turn_side == "right" and is_on_right) or (l_turn_side == "left" and is_on_left)
    local is_outer_wing = (l_turn_side == "right" and is_on_left) or (l_turn_side == "left" and is_on_right)
    local dist_to_leader = math.sqrt(v_dx * v_dx + v_dy * v_dy)
    local close_dist = math.min(10.0, (slot_data and slot_data.D_mid or 10.0))

    if (is_inner_wing or is_outer_wing) and dist_to_leader <= close_dist then
      is_wing_turn = true
    end
  end

  local l_speed = leader_veh.speed or 0
  local l_orient = leader_veh.orientation or 0
  local l_vx, l_vy = orientation_to_unit_vector(l_orient)
  l_vx = l_vx * l_speed
  l_vy = l_vy * l_speed

  local f_pos = follower_veh.position
  local dx = slot_world_pos.x - f_pos.x
  local dy = slot_world_pos.y - f_pos.y

  
  local LOOKAHEAD = 35.0
  local next_dx = dx + l_vx * LOOKAHEAD
  local next_dy = dy + l_vy * LOOKAHEAD

  local desired_vx = next_dx / LOOKAHEAD
  local desired_vy = next_dy / LOOKAHEAD
  local desired_speed = math.sqrt(desired_vx * desired_vx + desired_vy * desired_vy)

  
  local LOW_DESIRED_SPEED = 0.002
  if desired_speed < LOW_DESIRED_SPEED then
    local cur_spd = follower_veh.speed or 0
    local pedal = acceleration.nothing
    local turn = direction.straight

    if cur_spd > 0.001 then
      pedal = acceleration.braking
    else
      
      local proto = follower_veh.prototype
      if proto and (proto.tank_driving or (string.find(follower_veh.name, "tank") ~= nil)) then
        local f_orient = follower_veh.orientation or 0
        local l_orient = leader_veh.orientation or 0
        local diff = orientation_difference(f_orient, l_orient)
        if math.abs(diff) > 0.015 then
          turn = (diff > 0) and direction.right or direction.left
          pedal = acceleration.nothing
        end
      end
    end

    follower_veh.riding_state = {
      acceleration = pedal,
      direction = turn
    }
    state.riding_state = follower_veh.riding_state
    state.small_turn_ticks = nil
    state.short_acceleration_ticks = nil
    return
  end

  
  
  
  local dist_to_slot = math.sqrt(dx * dx + dy * dy)
  local base_cap = math.max(0.015, math.abs(l_speed) * 1.15)
  local GLOBAL_SHADOW_CAP = 0.35
  local ratio = math.min(1.0, math.max(0.0, (dist_to_slot - 2.0) / 18.0))
  local allowed_speed = base_cap + ratio * (GLOBAL_SHADOW_CAP - base_cap)
  if is_wing_turn then
    allowed_speed = math.min(allowed_speed, math.max(0.05, math.abs(l_speed) * 0.5))
  end
  desired_speed = math.min(desired_speed, allowed_speed)

  local desired_orient = vector_to_orientation(desired_vx, desired_vy)
  local f_orient = follower_veh.orientation or 0
  local diff = orientation_difference(f_orient, desired_orient)
  local abs_diff = math.abs(diff)

  local pedal = acceleration.nothing
  local turn = direction.straight
  local cur_speed = follower_veh.speed or 0

  if abs_diff > 0.25 then
    
    
    local proto = follower_veh.prototype
    local is_tank = proto and (proto.tank_driving or (string.find(follower_veh.name, "tank") ~= nil))
    if is_tank and math.abs(cur_speed) < 0.002 then
      pedal = acceleration.nothing
    else
      pedal = acceleration.braking
    end
    turn = (diff > 0) and direction.right or direction.left
  elseif abs_diff > 0.10 then
    
    pedal = acceleration.nothing
    turn = (diff > 0) and direction.right or direction.left
  else
    
    local proto = follower_veh.prototype
    local rot_rate = (proto and proto.rotation_speed) or 0.0035

    if abs_diff > rot_rate * 5 then
      turn = (diff > 0) and direction.right or direction.left
    elseif abs_diff > rot_rate then
      turn = (diff > 0) and direction.right or direction.left
      state.small_turn_ticks = math.min(5, math.max(1, math.floor(abs_diff / rot_rate)))
    end

    
    if desired_speed > cur_speed then
      if desired_speed < 0.05 then
        local accel_ticks = math.floor((desired_speed - cur_speed) / 0.01)
        if cur_speed == 0 and accel_ticks == 0 then
          accel_ticks = 1
        end
        if accel_ticks > 0 then
          pedal = acceleration.accelerating
          if accel_ticks < 5 then
            state.short_acceleration_ticks = accel_ticks
          end
        else
          pedal = acceleration.nothing
        end
      else
        pedal = acceleration.accelerating
      end
    elseif desired_speed < cur_speed - 0.002 then
      pedal = acceleration.braking
    else
      pedal = acceleration.nothing
    end
  end

  follower_veh.riding_state = {
    acceleration = pedal,
    direction = turn
  }
  state.riding_state = follower_veh.riding_state
end




local function drive_shadow_spider(state, follower_veh, leader_veh, slot_world_pos)
  local l_speed = leader_veh.speed or 0
  local f_pos = follower_veh.position
  local dx = slot_world_pos.x - f_pos.x
  local dy = slot_world_pos.y - f_pos.y
  local dist_sq = dx * dx + dy * dy

  
  if dist_sq < 0.6 and math.abs(l_speed) < 0.001 then
    if follower_veh.autopilot_destination then
      follower_veh.autopilot_destination = nil
    end
    return
  end

  
  local l_orient = leader_veh.orientation or 0
  local l_vx, l_vy = orientation_to_unit_vector(l_orient)
  l_vx = l_vx * l_speed
  l_vy = l_vy * l_speed

  local SPIDER_LOOKAHEAD = 12.0
  local target_x = slot_world_pos.x + l_vx * SPIDER_LOOKAHEAD
  local target_y = slot_world_pos.y + l_vy * SPIDER_LOOKAHEAD

  follower_veh.autopilot_destination = { x = target_x, y = target_y }
end




follow_shadow.drive = function(state, follower_veh, leader_veh, slot_world_pos, slot_data)
  if not (follower_veh and follower_veh.valid and leader_veh and leader_veh.valid and slot_world_pos) then
    return
  end

  
  local DRIVE_FREQ = 1
  local tick_offset = (state.id or follower_veh.unit_number or 0)
  if (game.tick + tick_offset) % DRIVE_FREQ ~= 0 then
    return
  end

  if follower_veh.type == "spider-vehicle" then
    drive_shadow_spider(state, follower_veh, leader_veh, slot_world_pos)
  else
    drive_shadow_car(state, follower_veh, leader_veh, slot_world_pos, slot_data)
  end
end

return follow_shadow

