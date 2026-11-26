


local calc = {}

local abs = math.abs
local sqrt = math.sqrt
local min = math.min
local max = math.max


calc.get_distance = function(pos_a, pos_b)
  if not (pos_a and pos_b) then return 0 end
  local ax = pos_a.x or pos_a[1] or 0
  local ay = pos_a.y or pos_a[2] or 0
  local bx = pos_b.x or pos_b[1] or 0
  local by = pos_b.y or pos_b[2] or 0
  local dx = ax - bx
  local dy = ay - by
  return sqrt(dx * dx + dy * dy)
end


calc.distance_exceeds = function(pos_a, pos_b, max_distance)
  return calc.get_distance(pos_a, pos_b) > max_distance
end


calc.angle = function(posA, posB)
  local x1 = posA.x or posA[1] or 0
  local y1 = posA.y or posA[2] or 0
  local x2 = posB.x or posB[1] or 0
  local y2 = posB.y or posB[2] or 0
  return (math.atan2(y2 - y1, x2 - x1) * 180 / math.pi) + 90
end


calc.relative_direction = function(state, pos)
  if not (state and state.entity and state.entity.valid and pos) then return 0 end
  local angle = calc.angle(state.entity.position, pos)
  local orient = state.entity.orientation or 0
  return abs(orient - angle / 360)
end


calc.box_size = function(box)
  if not box then return 0 end
  local lt = box.left_top or box[1] or { x = 0, y = 0 }
  local rb = box.right_bottom or box[2] or { x = 0, y = 0 }
  local ltx = lt.x or lt[1] or 0
  local lty = lt.y or lt[2] or 0
  local rbx = rb.x or rb[1] or 0
  local rby = rb.y or rb[2] or 0
  local w = abs(rbx - ltx)
  local h = abs(rby - lty)
  return max(w, h)
end


calc.box_width = function(box)
  if not box then return 0 end
  local lt = box.left_top or box[1] or { x = 0, y = 0 }
  local rb = box.right_bottom or box[2] or { x = 0, y = 0 }
  local ltx = lt.x or lt[1] or 0
  local lty = lt.y or lt[2] or 0
  local rbx = rb.x or rb[1] or 0
  local rby = rb.y or rb[2] or 0
  local w = abs(rbx - ltx)
  local h = abs(rby - lty)
  return min(w, h)
end


calc.collision_box = function(state, mul)
  if not (state and state.entity and state.entity.valid) then
    return { left_top = { x = -1.5, y = -1.5 }, right_bottom = { x = 1.5, y = 1.5 } }
  end
  if not mul then
    mul = (state.clearance and state.clearance ~= 1 and AD_vehicle and AD_vehicle.get_state_clearance and AD_vehicle.get_state_clearance(state)) or 1
  end
  local v = state.entity
  local proto_data = mod and mod.prototypes and mod.prototypes.vehicles and mod.prototypes.vehicles.map and mod.prototypes.vehicles.map[v.type] and mod.prototypes.vehicles.map[v.type][v.name]
  local c_box = proto_data and proto_data.collision_box or v.prototype and v.prototype.collision_box or v.collision_box
  local size = (proto_data and proto_data.collision_box_size or calc.box_size(c_box)) * mul
  local lt = { x = -size / 2, y = -size / 2 }
  local rb = { x = size / 2, y = size / 2 }
  return { left_top = lt, right_bottom = rb }
end


calc.get_aura_radius = function(entity)
  if not entity then return 1.5 end
  local box = entity.prototype and entity.prototype.collision_box or entity.collision_box or entity
  if not (box and (box.left_top or box[1])) then return 1.5 end
  local lt = box.left_top or box[1]
  local rb = box.right_bottom or box[2]
  local ltx = lt.x or lt[1] or 0
  local lty = lt.y or lt[2] or 0
  local rbx = rb.x or rb[1] or 0
  local rby = rb.y or rb[2] or 0
  local w = abs(rbx - ltx)
  local h = abs(rby - lty)
  local half_diag = sqrt((w / 2)^2 + (h / 2)^2)
  return half_diag + 0.5
end


calc.cap_speed = function(speed, max_speed)
  if not speed then return 0 end
  max_speed = abs(max_speed or speed)
  return max(max_speed * -1, min(max_speed, speed))
end

return calc
