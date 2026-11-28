










local Geometry = require("scripts.vehicles.movement.aura_geometry")
local Validator = require("scripts.vehicle_groups.validator")

local TWO_PI = 2 * math.pi
local INF = math.huge


local MARGIN = 0.7              
local RELEASE_MARGIN = 0.4      
local CONTACT_MARGIN = 0.3      
local SCAN_INTERVAL = 6         
local SCAN_BASE = 12            
local SCAN_MAX = 64
local INDEX_MARGIN = 48         
local NEAR_KEEP = 2.5           
local FAR_SKIP2 = 14 * 14       
local CLOSING_TICKS = 90        
local COMFORT_BUFFER = 0.9      
local YIELDER_BUFFER = 0.25     
local ASSIST_MAX = 0.018        
local COMFORT_DECEL = 0.004     
local SIDE_SWITCH_SPEED = 0.08  
local SQUEEZE_MARGIN = 0.35     
local REPROBE_TICKS = 10        
local SWITCH_TICKS = 6          
local RELEASE_TICKS = 8         
local BIAS_RISE = 0.012         
local BIAS_FALL = 0.006         
local IMPATIENT_TICKS = 75      
local SETTLE_TICKS = 40         
local SETTLE_ANYWAY_TICKS = 150 
local STRICT_TICKS = 20         
local REVERSE_AFTER = 20        
local REVERSE_TICKS = 40        
local REVERSE_ROOM = 1.5        
local REVERSE_AGAIN = 90        
local WATCHDOG_TICKS = 240      
local ROUTE_LIMBO_TICKS = 360   
local GIVE_UP_TICKS = 420       
local PROBE_TTL = 30            
local CREEP = 0.03              
local SLACK = 0.15              
local SLOW = 0.03               
local PASSING_ALONG = -0.8      
local DEBUG = false


local OFFSETS = {}
for _, k in ipairs({0.5, 1, 2, 3, 4, 5, 6, 8}) do
  OFFSETS[#OFFSETS + 1] = k / 24
  OFFSETS[#OFFSETS + 1] = -k / 24
end


local dims = {}
local function dims_of(entity, state)
  local name = entity.name
  local d = dims[name]
  if not d then
    local m = AD_vehicle and AD_vehicle.master_get_vehicle_metrics and AD_vehicle.master_get_vehicle_metrics(entity, state)
    local w = m and m.width
    local l = m and m.height
    if not (w and l) then
      local cb = entity.prototype.collision_box
      w = math.abs(cb.right_bottom.x - cb.left_top.x)
      l = math.abs(cb.right_bottom.y - cb.left_top.y)
    end
    local hw, hl = w / 2, l / 2
    local mtype = (m and m.mtype)
      or (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(entity))
      or "ground"
    d = {hw = hw, hl = hl, w = w, l = l, r = math.sqrt(hw * hw + hl * hl), mtype = mtype}
    dims[name] = d
  end
  return d
end

local function is_incompatible_mtype(a, b)
  return (a == "ground" and b == "water") or (a == "water" and b == "ground")
end


local enabled_tick, enabled = -1, true
local function is_enabled(tick)
  if mod and mod.settings and mod.settings.separation_enabled ~= nil then
    return mod.settings.separation_enabled
  end
  if enabled_tick ~= tick then
    local s = settings and settings.global and settings.global["autodrive-separation-enabled"]
    enabled_tick, enabled = tick, (not s or s.value) and true or false
  end
  return enabled
end

local function is_escort(state)
  return (state.follow or state.follow_vehicle_id or state.follow_player_index
    or state.drive_mode == "follow_player" or state.drive_mode == "follow_vehicle") and true or false
end

local function is_flying_or_spider(entity_or_state)
  return AD_vehicle and AD_vehicle.is_flying_or_spider and AD_vehicle.is_flying_or_spider(entity_or_state) or false
end

local function is_excluded_proxy(entity)
  return AD_vehicle and AD_vehicle.is_excluded_vehicle and AD_vehicle.is_excluded_vehicle(entity) or false
end

local function shrink(extra, clearance)
  if clearance >= extra then return extra end
  local e = clearance - SLACK
  local floor = clearance - 0.02
  if floor > 0 then floor = 0 end
  if e < floor then e = floor end
  return e
end


local function time_to_hit(px, py, vx, vy, n, extra)
  local strict = n.strict
  if n.boxed then
    local rx, ry = px - n.x, py - n.y
    local lx = rx * n.sx + ry * n.sy
    local ly = rx * n.fx + ry * n.fy
    local rvx, rvy = vx - n.vx, vy - n.vy
    local lvx = rvx * n.sx + rvy * n.sy
    local lvy = rvx * n.fx + rvy * n.fy
    local clearance = math.max(math.abs(lx) - n.box_x, math.abs(ly) - n.box_y)
    if strict and clearance < extra then
      if -(lx * lvx + ly * lvy) > 1e-6 then return 0 end
      return INF
    end
    extra = shrink(extra, clearance)
    local ex, ey = n.box_x + extra, n.box_y + extra
    if ex <= 0 or ey <= 0 then return INF end
    local t_in, t_out = -INF, INF
    if math.abs(lvx) < 1e-9 then
      if math.abs(lx) >= ex then return INF end
    else
      local a, b = (-ex - lx) / lvx, (ex - lx) / lvx
      if a > b then a, b = b, a end
      if a > t_in then t_in = a end
      if b < t_out then t_out = b end
    end
    if math.abs(lvy) < 1e-9 then
      if math.abs(ly) >= ey then return INF end
    else
      local a, b = (-ey - ly) / lvy, (ey - ly) / lvy
      if a > b then a, b = b, a end
      if a > t_in then t_in = a end
      if b < t_out then t_out = b end
    end
    if t_in > t_out or t_out < 0 then return INF end
    return t_in > 0 and t_in or 0
  end

  local dx, dy = n.x - px, n.y - py
  local rvx, rvy = vx - n.vx, vy - n.vy
  local closing = dx * rvx + dy * rvy
  if closing <= 0 then return INF end
  local dist2 = dx * dx + dy * dy
  local clearance = math.sqrt(dist2) - n.reach
  if strict and clearance < extra then return 0 end
  extra = shrink(extra, clearance)
  local reach = n.reach + extra
  if reach <= 0 then return INF end
  local c = dist2 - reach * reach
  local a = rvx * rvx + rvy * rvy
  if a < 1e-10 then return INF end
  local disc = closing * closing - a * c
  if disc < 0 then return INF end
  return (closing - math.sqrt(disc)) / a
end


local function covers(n, x, y, extra)
  local rx, ry = x - n.x, y - n.y
  if n.parked then
    return math.abs(rx * n.sx + ry * n.sy) < n.box_x + extra and math.abs(rx * n.fx + ry * n.fy) < n.box_y + extra
  end
  local reach = n.reach + extra
  return rx * rx + ry * ry < reach * reach
end


local snap_tick, snap = -1, {}
local turn_watch, turn_watch_tick = {}, {}
local function snapshot(entity, id, tick, name)
  if snap_tick ~= tick then snap_tick, snap = tick, {} end
  local rec = snap[id]
  if rec == nil then
    if entity.valid then
      local p, o, s = entity.position, entity.orientation, entity.speed or 0
      local a = o * TWO_PI
      local fx, fy = math.sin(a), -math.cos(a)
      local ns = mod.vehicles and mod.vehicles[id]
      local d = (name and dims[name]) or dims_of(entity, ns)
      local driven = (ns and ns.path and #ns.path > 0 and not ns.arrived) and true or false
      local abs_speed = math.abs(s)
      rec = {
        id = id, x = p.x, y = p.y, o = o, s = s, abs_speed = abs_speed,
        vx = fx * s, vy = fy * s,
        fx = fx, fy = fy, sx = -fy, sy = fx,
        hw = d.hw, hl = d.hl, w = d.w, l = d.l, r = d.r,
        mtype = d.mtype or "ground",
        driven = driven,
        parked = (not driven) and abs_speed < 0.01,
        state = ns,
      }
    else
      rec = false
    end
    snap[id] = rec
  end
  return rec
end

local function moved_itself(id, tick, orientation, speed)
  if snap_tick ~= tick then return end
  local rec = snap[id]
  if not rec then return end
  if orientation then
    local a = orientation * TWO_PI
    local fx, fy = math.sin(a), -math.cos(a)
    rec.o, rec.fx, rec.fy, rec.sx, rec.sy = orientation, fx, fy, -fy, fx
  end
  if speed then
    rec.s, rec.abs_speed = speed, math.abs(speed)
  end
  rec.vx, rec.vy = rec.fx * rec.s, rec.fy * rec.s
end


local SECTOR_SIZE = 64
local SECTOR_GC_INTERVAL = 1800
local SECTOR_TTL = 600
local ignored_names = {}

local function scan_sector(surface, sec, sx, sy, tick)
  local x1, y1 = sx * SECTOR_SIZE, sy * SECTOR_SIZE
  local x2, y2 = x1 + SECTOR_SIZE, y1 + SECTOR_SIZE
  local found = surface.find_entities_filtered{area = {{x1, y1}, {x2, y2}}, type = "car"}
  local ents, ids, names, forces = {}, {}, {}, {}
  local k = 0
  for i = 1, #found do
    local e = found[i]
    local name = e.name
    local ignored = ignored_names[name]
    if ignored == nil then
      ignored = is_flying_or_spider(e) or is_excluded_proxy(e)
      ignored_names[name] = ignored
      if not ignored then
        dims_of(e)
      end
    end
    if not ignored then
      k = k + 1
      ents[k], ids[k], names[k], forces[k] = e, e.unit_number, name, e.force_index
    end
  end
  sec.ents, sec.ids, sec.names, sec.forces = ents, ids, names, forces
  sec.tick = tick
end

local function scan(sep, vehicle, pos, stop_dist, my_id, tick)
  if sep.near and sep.near_ids and type(sep.scan_tick) == "number" and tick >= sep.scan_tick and (tick - sep.scan_tick) < SCAN_INTERVAL then return end
  sep.scan_tick = tick
  local radius = math.min(SCAN_MAX, SCAN_BASE + stop_dist)
  local near, ids = {}, {}

  local all = mod.sep_index
  if not all then
    all = {}
    mod.sep_index = all
  end
  local surface_index = vehicle.surface_index
  local surf_idx = all[surface_index]
  if not surf_idx or not surf_idx.sectors then
    surf_idx = { sectors = {}, last_gc_tick = tick }
    all[surface_index] = surf_idx
  elseif type(surf_idx.last_gc_tick) ~= "number" or tick < surf_idx.last_gc_tick or (tick - surf_idx.last_gc_tick) >= SECTOR_GC_INTERVAL then
    surf_idx.last_gc_tick = tick
    local sectors = surf_idx.sectors
    for skey, sec in pairs(sectors) do
      if type(sec.tick) ~= "number" or tick < sec.tick or (tick - sec.tick) > SECTOR_TTL then
        sectors[skey] = nil
      end
    end
  end

  local reach_r = radius + 3
  local min_sx = math.floor((pos.x - reach_r) / SECTOR_SIZE)
  local max_sx = math.floor((pos.x + reach_r) / SECTOR_SIZE)
  local min_sy = math.floor((pos.y - reach_r) / SECTOR_SIZE)
  local max_sy = math.floor((pos.y + reach_r) / SECTOR_SIZE)
  local sectors = surf_idx.sectors
  local surface = vehicle.surface
  local my_force_idx = vehicle.force_index
  local my_force_obj = game.forces[my_force_idx]
  local reach2 = reach_r * reach_r
  local seen = nil

  for sy = min_sy, max_sy do
    for sx = min_sx, max_sx do
      local skey = (sy + 100000) * 200001 + (sx + 100000)
      local sec = sectors[skey]
      if not sec then
        sec = { tick = -1000 }
        sectors[skey] = sec
      end
      if type(sec.tick) ~= "number" or tick < sec.tick or (tick - sec.tick) >= SCAN_INTERVAL then
        scan_sector(surface, sec, sx, sy, tick)
      end
      local all_ids = sec.ids
      if all_ids and #all_ids > 0 then
        local all_ents, all_names, all_forces = sec.ents, sec.names, sec.forces
        for i = 1, #all_ids do
          local id = all_ids[i]
          if id ~= my_id and (not seen or not seen[id]) then
            seen = seen or {}
            seen[id] = true
            local rec = snapshot(all_ents[i], id, tick, all_names[i])
            if rec then
              local dx, dy = rec.x - pos.x, rec.y - pos.y
              if dx * dx + dy * dy <= reach2 then
                local their_force = all_forces[i]
                if their_force == my_force_idx or not my_force_obj.is_enemy(game.forces[their_force]) then
                  near[#near + 1] = all_ents[i]
                  ids[#ids + 1] = id
                end
              end
            end
          end
        end
      end
    end
  end
  sep.near, sep.near_ids = near, ids
end


local function observe(sep, state, my_id, my_d, px, py, my_vx, my_vy, my_speed, tick)
  local list = {}
  local close = nil
  local near, ids = sep.near, sep.near_ids
  local impatient = sep.impatient
  local in_convoy = state.drive_mode == "convoy" and state.convoy_id ~= nil
  local my_long = math.max(my_d.hl, my_d.hw)
  local my_r = my_d.r
  local my_mtype = my_d.mtype or "ground"
  local hard_stop = my_speed * my_speed / (2 * ASSIST_MAX)
  if snap_tick ~= tick then snap_tick, snap = tick, {} end
  local readings = snap
  for i = 1, #near do
    local id = ids[i]
    local rec = readings[id]
    if rec == nil then rec = snapshot(near[i], id, tick) end
    local dx, dy, dist2, closing
    if rec and is_incompatible_mtype(my_mtype, rec.mtype or "ground") then
      rec = false
    end
    if rec then
      dx, dy = rec.x - px, rec.y - py
      dist2 = dx * dx + dy * dy
      closing = dx * (my_vx - rec.vx) + dy * (my_vy - rec.vy)
      if dist2 > FAR_SKIP2 and closing <= 0 then rec = false end
    end
    if rec then
      local driven = rec.driven
      local same_convoy = false
      if in_convoy and driven then
        local ns = rec.state
        same_convoy = ns.drive_mode == "convoy" and state.convoy_id == ns.convoy_id
      end
      local reach = same_convoy and (my_long + math.max(rec.hl, rec.hw)) or (my_r + rec.r)

      local is_impatient = (impatient and impatient[id] and impatient[id] > tick) and true or false
      local yields = driven and id > my_id and not is_impatient

      local along = nil
      local ns_speed = rec.abs_speed
      if ns_speed > SLOW and my_speed > SLOW then
        along = (rec.vx * my_vx + rec.vy * my_vy) / (ns_speed * my_speed)
      end
      local avoid
      if same_convoy or yields then
        avoid = false
      else
        avoid = true
        if driven and not is_impatient and along then
          avoid = along < -0.5
        end
      end

      local boxed = rec.parked or (along ~= nil and along < PASSING_ALONG)

      local keep = avoid
      if not keep then
        local near_by = reach + NEAR_KEEP + hard_stop
        if dist2 <= near_by * near_by then
          keep = true
        else
          if closing > 0 then
            local dist = math.sqrt(dist2)
            keep = (dist - reach) <= (closing / dist) * CLOSING_TICKS + NEAR_KEEP
          end
        end
      end
      if keep then
        list[#list + 1] = {
          id = id, x = rec.x, y = rec.y, o = rec.o,
          vx = rec.vx, vy = rec.vy, fx = rec.fx, fy = rec.fy, sx = rec.sx, sy = rec.sy,
          w = rec.w, l = rec.l, r = rec.r,
          driven = driven, parked = rec.parked,
          same_convoy = same_convoy, reach = reach, yields = yields, avoid = avoid, boxed = boxed,
          box_x = rec.hw + my_r, box_y = rec.hl + my_r,
          strict = (sep.strict_id == id and sep.strict_until and sep.strict_until > tick) and true or false,
        }
      end
      local turn_reach = my_r + rec.r + 0.15
      if dist2 < turn_reach * turn_reach then
        close = close or {}
        close[#close + 1] = rec
      end
    end
  end
  return list, close
end


local function free_run(px, py, dx, dy, v, list, extra, limit, t0)
  local best, who = limit, nil
  local vx, vy = dx * v, dy * v
  for i = 1, #list do
    local n = list[i]
    if n.avoid then
      local nx, ny = n.x, n.y
      if t0 and t0 > 0 and not n.parked then
        n.x, n.y = nx + n.vx * t0, ny + n.vy * t0
      end
      local dist = time_to_hit(px, py, vx, vy, n, extra) * v
      n.x, n.y = nx, ny
      if dist < best then best, who = dist, n end
    end
  end
  return best, who
end


local function get_obstacle_profile(vehicle, state, mtype)
  local pdata = AD_vehicle and AD_vehicle.master_get_prototype_data and AD_vehicle.master_get_prototype_data(vehicle, state)
  local resolved_mtype = mtype or (pdata and pdata.mtype)
    or (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle))
    or "ground"
  local avoid_rocks, avoid_trees
  if pdata then
    avoid_rocks, avoid_trees = pdata.avoid_rocks, pdata.avoid_trees
  elseif AD_vehicle and AD_vehicle.master_get_vehicle_buffer then
    local _, _, _, _, rocks, trees = AD_vehicle.master_get_vehicle_buffer(vehicle, state)
    avoid_rocks, avoid_trees = rocks, trees
  end
  return resolved_mtype, avoid_rocks, avoid_trees, pdata and pdata.mask_layers
end


local function is_tile_area_blocked(surface, px, py, clearance_r, mtype, v_mask_layers)
  if mtype ~= "water" then
    if AD_collision and AD_collision.is_water_tile_near then
      return AD_collision.is_water_tile_near(surface, px, py, clearance_r)
    elseif AD_collision and AD_collision.is_water_tile then
      return AD_collision.is_water_tile(surface, { x = px, y = py })
    end
    return false
  end

  if not (AD_collision and AD_collision.master_is_tile_impassable) then
    if AD_collision and AD_collision.is_water_tile then
      return not AD_collision.is_water_tile(surface, { x = px, y = py })
    end
    return false
  end

  local r_int = math.ceil(clearance_r)
  local r_sq = clearance_r * clearance_r
  for dy = -r_int, r_int do
    for dx = -r_int, r_int do
      if (dx * dx + dy * dy) <= r_sq then
        local tile = surface.get_tile(math.floor(px + dx), math.floor(py + dy))
        if AD_collision.master_is_tile_impassable(tile, mtype, v_mask_layers) then
          return true
        end
        local tinfo = AD_collision.master_get_tile_info and AD_collision.master_get_tile_info(tile)
        if tinfo and tinfo.is_lava then
          return true
        end
      end
    end
  end
  return false
end


local function scan_static_corridor(vehicle, state, pos, dir_x, dir_y, start_offset, dist, clearance_r, find_first, mtype)
  if dist <= 0.05 then return true, nil end
  local surface = vehicle.surface
  local sx = pos.x + dir_x * start_offset
  local sy = pos.y + dir_y * start_offset
  local ex = sx + dir_x * dist
  local ey = sy + dir_y * dist
  local resolved_mtype, avoid_rocks, avoid_trees, v_mask_layers = get_obstacle_profile(vehicle, state, mtype)
  local opts = {
    mtype = resolved_mtype,
    ignore_vehicles = true,
    avoid_rocks = avoid_rocks,
    avoid_trees = avoid_trees,
    v_mask_layers = v_mask_layers,
  }
  local margin = clearance_r + 1.5
  local area_min_x = math.min(sx, ex) - margin
  local area_max_x = math.max(sx, ex) + margin
  local area_min_y = math.min(sy, ey) - margin
  local area_max_y = math.max(sy, ey) + margin

  local filter_types = AD_collision and AD_collision.get_non_obstacle_filter_types and AD_collision.get_non_obstacle_filter_types(true)
  local found
  if filter_types and #filter_types > 0 then
    found = surface.find_entities_filtered{
      area = { { area_min_x, area_min_y }, { area_max_x, area_max_y } },
      type = filter_types,
      invert = true,
    }
  else
    found = surface.find_entities_filtered{
      area = { { area_min_x, area_min_y }, { area_max_x, area_max_y } }
    }
  end

  local obs_boxes = {}
  for i = 1, #found do
    local ent = found[i]
    if ent.valid and ent.type ~= "car" and ent.type ~= "spider-vehicle"
       and AD_collision and AD_collision.master_is_obstacle(ent, vehicle, opts) then
      local min_x, max_x, min_y, max_y = AD_collision.master_get_entity_world_bbox(ent)
      if min_x then
        obs_boxes[#obs_boxes + 1] = { min_x = min_x, max_x = max_x, min_y = min_y, max_y = max_y }
      end
    end
  end

  local steps = math.max(1, math.ceil(dist / 0.5))
  local need_tile_steps = true
  local tile_mask = (resolved_mtype == "ground") and "water_tile"
                 or ((resolved_mtype == "water") and "ground_tile" or nil)
  if tile_mask then
    local t_min_x = math.min(sx, ex) - clearance_r
    local t_max_x = math.max(sx, ex) + clearance_r
    local t_min_y = math.min(sy, ey) - clearance_r
    local t_max_y = math.max(sy, ey) + clearance_r
    local ok, t_count = pcall(surface.count_tiles_filtered, {
      area = { { t_min_x, t_min_y }, { t_max_x, t_max_y } },
      collision_mask = tile_mask,
      limit = 1
    })
    if ok and t_count == 0 then
      local first_x = sx + (ex - sx) / steps
      local first_y = sy + (ey - sy) / steps
      if is_tile_area_blocked(surface, first_x, first_y, clearance_r, resolved_mtype, v_mask_layers) then
        return false, find_first and (dist / steps) or nil
      end
      if steps > 1 and is_tile_area_blocked(surface, ex, ey, clearance_r, resolved_mtype, v_mask_layers) then
        return false, find_first and dist or nil
      end
      need_tile_steps = false
    end
  end

  if #obs_boxes == 0 and not need_tile_steps then
    return true, nil
  end

  local dist_coords = AD_collision and AD_collision.dist_to_bbox_coords
  for s = 1, steps do
    local r = s / steps
    local px = sx + (ex - sx) * r
    local py = sy + (ey - sy) * r
    local hit_dist = find_first and (dist * r) or nil
    if need_tile_steps and is_tile_area_blocked(surface, px, py, clearance_r, resolved_mtype, v_mask_layers) then
      return false, hit_dist
    end
    for i = 1, #obs_boxes do
      local ob = obs_boxes[i]
      if dist_coords(px, py, ob.min_x, ob.max_x, ob.min_y, ob.max_y) < clearance_r then
        return false, hit_dist
      end
    end
  end
  return true, nil
end


local function corridor_clear(vehicle, state, pos, dir_x, dir_y, dist, my_r, mtype)
  if dist <= 0.05 then return true end
  local end_pt = { x = pos.x + dir_x * dist, y = pos.y + dir_y * dist }
  if AD_path and AD_path.master_validate_direct_path then
    return AD_path.master_validate_direct_path(
      { { position = pos }, { position = end_pt } },
      vehicle, state, nil, nil, nil,
      { ignore_all_vehicles = true, is_departure = true }
    )
  end
  local ok = scan_static_corridor(vehicle, state, pos, dir_x, dir_y, 0, dist, my_r, false, mtype)
  return ok
end

local CORRIDOR_CACHE_TTL = 8
local OBS_CACHE_TTL = 6

local function get_cached_static_check(sep, cache_field, gc_field, vehicle, state, pos, cx, cy, check_dist, my_r, mtype, tick, force_recheck, use_raycast)
  local cache = sep[cache_field]
  if not cache or (tick - (sep[gc_field] or 0)) >= 60 then
    cache = {}
    sep[cache_field] = cache
    sep[gc_field] = tick
  end
  local ang = math.atan2(cy, cx)
  local bin = math.floor(((ang % TWO_PI) / TWO_PI) * 48 + 0.5) % 48
  if not force_recheck then
    local entry = cache[bin]
    if entry and (tick - entry.tick) < CORRIDOR_CACHE_TTL then
      local dx, dy = pos.x - entry.x, pos.y - entry.y
      if (dx * dx + dy * dy) <= 0.25 then
        if (entry.ok and check_dist <= entry.dist + 0.35) or (not entry.ok and check_dist >= entry.dist - 0.35) then
          return entry.ok
        end
      end
    end
  end
  local ok = use_raycast
    and corridor_clear(vehicle, state, pos, cx, cy, check_dist, my_r, mtype)
    or scan_static_corridor(vehicle, state, pos, cx, cy, 0, check_dist, my_r, false, mtype)
  cache[bin] = { tick = tick, x = pos.x, y = pos.y, dist = check_dist, ok = ok }
  return ok
end

local function hull(pos, d, orientation, margin)
  return Geometry.get_obb(pos, d.w, d.l, orientation, margin)
end


local function unpin(state, vehicle, pos, my_d, list, my_id, mtype)
  for i = 1, #list do
    local n = list[i]
    local dx, dy = n.x - pos.x, n.y - pos.y
    if dx * dx + dy * dy < (my_d.r + n.r) ^ 2 then
      local mine = hull(pos, my_d, vehicle.orientation, 0)
      local theirs = hull({x = n.x, y = n.y}, n, n.o, 0)
      local hit, depth, axis = Geometry.check_obb_intersection(mine, theirs)
      if hit and depth > 0.02 and (not n.driven or n.id < my_id) then
        local ax, ay
        if axis and (axis.x ~= 0 or axis.y ~= 0) then
          ax, ay = -axis.x, -axis.y
        else
          local len = math.sqrt(dx * dx + dy * dy)
          if len > 0.001 then ax, ay = -dx / len, -dy / len else ax, ay = 1, 0 end
        end
        local step = math.min(0.08, depth + 0.02)
        local target = {x = pos.x + ax * step, y = pos.y + ay * step}
        if Validator.is_valid_aura_shift(vehicle.surface, target, vehicle, n.id, mtype or my_d.mtype or "ground") then
          vehicle.teleport(target)
          state.sep.unpinned_tick = game.tick
          return true
        end
      end
    end
  end
  return false
end


local function settle(state, vehicle)
  state.has_reached_final_segment = true
  if AD_driving and AD_driving.master_hold_vehicle_stop then
    AD_driving.master_hold_vehicle_stop(state, vehicle, true)
  end
  local guard = 0
  while state.path and #state.path > 0 and guard < 500 do
    guard = guard + 1
    if AD_path and AD_path.remove_path_segment then
      AD_path.remove_path_segment(state)
    else
      table.remove(state.path, 1)
    end
  end
  state.path_index = nil
  local sep = state.sep
  if sep then
    sep.hold_since, sep.hold_by, sep.bias, sep.swerve, sep.pick = nil, nil, 0, nil, nil
    sep.want, sep.want_since, sep.clear_since, sep.cap = nil, nil, nil, nil
  end
end

local function relax(sep)
  local bias = sep.bias or 0
  if bias > BIAS_FALL then
    bias = bias - BIAS_FALL
  elseif bias < -BIAS_FALL then
    bias = bias + BIAS_FALL
  else
    bias = 0
  end
  sep.bias = bias
  sep.swerve, sep.pick, sep.want, sep.want_since, sep.clear_since = nil, nil, nil, nil, nil
  sep.hold_since, sep.hold_by = nil, nil
end


local function preserve_queued_legs_on_repath(state, vehicle)
  if not (state.path and #state.path > 0) then return end
  local queue_targets = {}
  for i = 1, #state.path do
    local seg = state.path[i]
    if seg and seg.is_queue_waypoint then
      local pos = seg.position or seg
      if pos and pos.x and pos.y then
        queue_targets[#queue_targets + 1] = { x = pos.x, y = pos.y }
      end
    end
  end
  if #queue_targets == 0 then return end

  local cur_goal = state.goal
  local last_q = queue_targets[#queue_targets]
  if cur_goal and cur_goal.x and cur_goal.y then
    local dx = cur_goal.x - last_q.x
    local dy = cur_goal.y - last_q.y
    if (dx * dx + dy * dy) > 0.25 then
      queue_targets[#queue_targets + 1] = { x = cur_goal.x, y = cur_goal.y }
    end
  end

  local first_target = queue_targets[1]
  state.goal = first_target
  state.last_target_goal = first_target
  state.active_destination = first_target

  if #queue_targets > 1 then
    local new_pending = {}
    local surf = vehicle and vehicle.valid and vehicle.surface
    for idx = 2, #queue_targets do
      local tgt = queue_targets[idx]
      new_pending[#new_pending + 1] = {
        goal = tgt,
        target = tgt,
        surface = surf,
      }
    end
    if state.pending_extensions and #state.pending_extensions > 0 then
      for idx = 1, #state.pending_extensions do
        new_pending[#new_pending + 1] = state.pending_extensions[idx]
      end
    end
    state.pending_extensions = new_pending
  end
end

return function(driving)
  local Sep = {}
  driving.separation = Sep

  
  
  
  
  Sep.update = function(state, vehicle, waypoint, range)
    local sep = state.sep
    if not sep then
      sep = {bias = 0}
      state.sep = sep
    end
    local tick = game.tick
    sep.cap = nil
    sep.tick = tick

    local pdata = AD_vehicle and AD_vehicle.master_get_prototype_data and AD_vehicle.master_get_prototype_data(vehicle, state)
    local mtype = (pdata and pdata.mtype) or (AD_vehicle and AD_vehicle.master_get_vehicle_movement_type and AD_vehicle.master_get_vehicle_movement_type(vehicle)) or "ground"
    local is_takeoff = state.is_taking_off or (vehicle.name and vehicle.name:find("raven2") ~= nil)

    if not is_enabled(tick) or state.is_spider or is_flying_or_spider(state) or (mtype ~= "ground" and mtype ~= "water") or is_takeoff then
      sep.bias = 0
      sep.hold_since, sep.hold_by, sep.swerve, sep.pick = nil, nil, nil, nil
      return nil
    end

    local my_id = state.id or vehicle.unit_number
    sep.id = my_id
    local me = snapshot(vehicle, my_id, tick)
    if not me then return nil end
    local pos = {x = me.x, y = me.y}
    local speed = me.s
    local abs_speed = me.abs_speed
    local my_d = me
    local my_r = me.r

    local decel = sep.decel
    if not decel or (tick - (sep.decel_tick or 0)) >= 30 then
      decel = (driving.master_get_vehicle_deceleration and driving.master_get_vehicle_deceleration(vehicle, state)) or 0.0016
      if decel < COMFORT_DECEL then decel = COMFORT_DECEL end
      sep.decel, sep.decel_tick = decel, tick
    end
    local stop_dist = abs_speed * abs_speed / (2 * decel)

    scan(sep, vehicle, pos, stop_dist, my_id, tick)
    if not sep.near or #sep.near == 0 then
      relax(sep)
      return nil
    end

    if sep.impatient then
      for id, expires in pairs(sep.impatient) do
        if expires <= tick then sep.impatient[id] = nil end
      end
      if not next(sep.impatient) then sep.impatient = nil end
    end

    local hx, hy = me.fx, me.fy
    local list, close = observe(sep, state, my_id, my_d, pos.x, pos.y, hx * speed, hy * speed, abs_speed, tick)
    turn_watch[my_id] = close
    turn_watch_tick[my_id] = tick
    if #list == 0 then
      relax(sep)
      return nil
    end

    if unpin(state, vehicle, pos, my_d, list, my_id, mtype) then
      sep.cap = 0
      return nil
    end

    
    local wx, wy = waypoint.x - pos.x, waypoint.y - pos.y
    local wlen = math.sqrt(wx * wx + wy * wy)
    local chosen = 0
    local no_way = false
    local squeeze = nil
    local terrain_ahead = false
    if wlen > 0.05 then
      wx, wy = wx / wlen, wy / wlen
      local eval_speed = math.max(abs_speed, 0.1)
      local look = math.max(10, math.min(40, stop_dist + 8))
      local need0 = math.min(look, wlen)

      local margin0 = sep.swerve and (MARGIN + RELEASE_MARGIN) or MARGIN
      local run0, who0 = free_run(pos.x, pos.y, wx, wy, eval_speed, list, margin0, need0)
      local blocked = run0 < need0

      
      
      local sits_on_it = false
      if blocked and who0 and covers(who0, waypoint.x, waypoint.y, MARGIN) then
        if state.path and #state.path > 1 then
          local seg = state.path[1]
          local plain = type(seg) == "table" and not (
            seg.is_loop_waypoint or seg.waypoint_id or seg.waypoint_idx or seg.target_idx
            or seg.is_throat_out or seg.is_patrol_approach
            or seg.is_queue_waypoint or seg.node_id or seg.is_patrol or seg.is_loop_leg or seg.is_trunk
          )
          if plain and wlen < who0.reach + MARGIN + 3 and AD_path and AD_path.remove_path_segment then
            AD_path.remove_path_segment(state)
            return "skipped"
          end
          sits_on_it = not plain
        else
          sits_on_it = true
        end
      end

      if blocked and not sits_on_it then
        sep.clear_since = nil
        sep.swerve = true
        local base = math.atan2(wy, wx)
        local dev_look = math.max(6, 2 * (who0 and who0.reach or 2 * my_r) + 3)
        local bad = sep.bad
        local best_k = nil
        local current_free = false
        local side = sep.pick and (OFFSETS[sep.pick] > 0 and 1 or -1) or nil
        local passes = 1
        if side and abs_speed <= SIDE_SWITCH_SPEED then passes = 2 end
        for pass = 1, passes do
          if best_k then break end
          for k = 1, #OFFSETS do
            local same_side = (not side) or ((OFFSETS[k] > 0 and 1 or -1) == side)
            if ((pass == 1) == same_side or not side) and not (bad and bad[k] and bad[k] > tick) then
              local a = base + OFFSETS[k] * TWO_PI
              local cx, cy = math.cos(a), math.sin(a)
              local run = free_run(pos.x, pos.y, cx, cy, eval_speed, list, MARGIN, dev_look)
              if run >= dev_look then
                local ok = true
                local recheck = k == sep.pick and (tick - (sep.probe_tick or 0)) >= REPROBE_TICKS
                if k ~= sep.pick or recheck then
                  local reach = math.min(dev_look, 2 * my_r + 1)
                  local far = reach + math.min(8, stop_dist) + 2
                  local check_dist = math.min(far, math.max(reach, wlen + 1))
                  ok = get_cached_static_check(sep, "corridor_cache", "corridor_cache_gc", vehicle, state, pos, cx, cy, check_dist, my_r, mtype, tick, recheck, true)
                  if recheck then sep.probe_tick = tick end
                  if not ok then
                    bad = bad or {}
                    bad[k] = tick + PROBE_TTL
                    sep.bad = bad
                    if k == sep.pick then terrain_ahead = true end
                  end
                end
                if ok then
                  if k == sep.pick then current_free = true end
                  if not best_k then best_k = k end
                  if current_free or k > (sep.pick or 0) then break end
                end
              end
            end
          end
        end

        if not best_k and not current_free then
          if free_run(pos.x, pos.y, wx, wy, eval_speed, list, SQUEEZE_MARGIN, need0) >= need0 then
            squeeze = "straight"
          else
            for k = 1, #OFFSETS do
              local same_side = (not side) or ((OFFSETS[k] > 0 and 1 or -1) == side)
              if (same_side or passes == 2) and not (bad and bad[k] and bad[k] > tick) then
                local a = base + OFFSETS[k] * TWO_PI
                local cx, cy = math.cos(a), math.sin(a)
                if free_run(pos.x, pos.y, cx, cy, eval_speed, list, SQUEEZE_MARGIN, dev_look) >= dev_look then
                  local reach = math.min(dev_look, 2 * my_r + 1)
                  local check_dist = math.min(reach + 4, math.max(reach, wlen + 1))
                  if get_cached_static_check(sep, "squeeze_cache", "squeeze_cache_gc", vehicle, state, pos, cx, cy, check_dist, my_r, mtype, tick, false, false) then
                    best_k = k
                    squeeze = "round"
                    break
                  else
                    bad = bad or {}
                    bad[k] = tick + PROBE_TTL
                    sep.bad = bad
                  end
                end
              end
            end
          end
        end
        if not best_k and not current_free and not squeeze then no_way = true end

        local pick = sep.pick
        if squeeze == "straight" then
          pick = nil
          sep.want, sep.want_since = nil, nil
        elseif not pick or not current_free then
          local pick_bad = pick and bad and bad[pick] and bad[pick] > tick
          pick = best_k or (not pick_bad and pick or nil)
          sep.want, sep.want_since = nil, nil
        elseif best_k and best_k ~= pick then
          if sep.want ~= best_k then
            sep.want, sep.want_since = best_k, tick
          elseif tick - sep.want_since >= SWITCH_TICKS then
            pick = best_k
            sep.want, sep.want_since = nil, nil
          end
        else
          sep.want, sep.want_since = nil, nil
        end
        sep.pick = pick
        chosen = pick and OFFSETS[pick] or 0

        if DEBUG and sep.dbg ~= pick then
          sep.dbg = pick
          log(string.format("[sep] t=%d id=%d (%.1f,%.1f) blocked by %s run0=%.2f/%.2f pick=%s",
            tick, my_id, pos.x, pos.y, tostring(who0 and who0.id), run0, need0, tostring(chosen)))
        end
      elseif sep.swerve and not sits_on_it then
        sep.clear_since = sep.clear_since or tick
        if tick - sep.clear_since >= RELEASE_TICKS then
          sep.swerve, sep.pick, sep.want, sep.want_since, sep.clear_since = nil, nil, nil, nil, nil
        else
          chosen = sep.pick and OFFSETS[sep.pick] or 0
        end
      else
        sep.swerve, sep.pick, sep.want, sep.want_since, sep.clear_since = nil, nil, nil, nil, nil
      end
    end

    local bias = sep.bias or 0
    local toward_zero = math.abs(chosen) < math.abs(bias) and chosen * bias >= 0
    local step = toward_zero and BIAS_FALL or BIAS_RISE
    if chosen > bias + step then
      bias = bias + step
    elseif chosen < bias - step then
      bias = bias - step
    else
      bias = chosen
    end
    sep.bias = bias

    
    local mx, my = hx, hy
    if speed < -0.005 then mx, my = -hx, -hy end
    local probe_speed = math.max(abs_speed, 0.05)
    local pvx, pvy = mx * probe_speed, my * probe_speed
    local run, who = stop_dist + COMFORT_BUFFER + 6, nil
    local hard_run, hard_who = INF, nil

    if wlen > 0.05 then
      local aim = math.atan2(wy, wx) + bias * TWO_PI
      local ax, ay = math.cos(aim), math.sin(aim)
      if ax * mx + ay * my < 0.995 then
        local avx, avy = ax * probe_speed, ay * probe_speed
        for i = 1, #list do
          local n = list[i]
          if (n.x - pos.x) * ax + (n.y - pos.y) * ay > -0.5 then
            local buffer = n.yields and YIELDER_BUFFER or COMFORT_BUFFER
            local dist = time_to_hit(pos.x, pos.y, avx, avy, n, CONTACT_MARGIN) * probe_speed - buffer
            if dist < 0.6 then dist = 0.6 end
            if dist < run then run, who = dist, n end
          end
        end
      end
    end

    for i = 1, #list do
      local n = list[i]
      if (n.x - pos.x) * mx + (n.y - pos.y) * my > -0.5 then
        local buffer = n.yields and YIELDER_BUFFER or COMFORT_BUFFER
        local dist = time_to_hit(pos.x, pos.y, pvx, pvy, n, CONTACT_MARGIN) * probe_speed - buffer
        if dist < run then run, who = dist, n end
        if not n.parked and (n.vx ~= 0 or n.vy ~= 0) then
          local vx0, vy0 = n.vx, n.vy
          n.vx, n.vy = 0, 0
          local still = time_to_hit(pos.x, pos.y, pvx, pvy, n, CONTACT_MARGIN) * probe_speed - YIELDER_BUFFER
          n.vx, n.vy = vx0, vy0
          if still < hard_run then hard_run, hard_who = still, n end
        end
      end
    end

    if hard_who then
      local hard_cap = hard_run > 0 and math.sqrt(2 * ASSIST_MAX * hard_run) or 0
      local soft_cap = (who and run > 0) and math.sqrt(2 * decel * run) or (who and 0 or INF)
      if hard_cap < soft_cap then
        run, who = hard_cap * hard_cap / (2 * decel), hard_who
      end
    end

    local obs_cap = nil
    if (sep.swerve or math.abs(bias) > 0.005) and wlen > 0.05 and speed >= -0.005 then
      local obs_look = math.min(stop_dist + COMFORT_BUFFER + 2, math.max(4, wlen + 1))
      local obs_cache = sep.obs_cache
      local obs_ang = math.atan2(my, mx)
      local obs_bin = math.floor(((obs_ang % TWO_PI) / TWO_PI) * 48 + 0.5) % 48
      local obs_ok, obs_hit_d
      if obs_cache and obs_cache.bin == obs_bin and (tick - obs_cache.tick) < OBS_CACHE_TTL
         and ((pos.x - obs_cache.x)^2 + (pos.y - obs_cache.y)^2) <= 0.0625
         and ((obs_cache.ok and obs_look <= obs_cache.dist + 0.25) or (not obs_cache.ok and obs_look >= (obs_cache.hit_d or 0))) then
        obs_ok, obs_hit_d = obs_cache.ok, obs_cache.hit_d
      else
        obs_ok, obs_hit_d = scan_static_corridor(vehicle, state, pos, mx, my, my_d.hl, obs_look, my_d.hw + 0.15, true, mtype)
        sep.obs_cache = { bin = obs_bin, tick = tick, x = pos.x, y = pos.y, dist = obs_look, ok = obs_ok, hit_d = obs_hit_d }
      end
      if not obs_ok then
        terrain_ahead = true
        if sep.pick then
          sep.bad = sep.bad or {}
          sep.bad[sep.pick] = tick + PROBE_TTL
          sep.pick = nil
        end
        if obs_hit_d then
          local obs_run = math.max(0, obs_hit_d - COMFORT_BUFFER)
          if obs_run < stop_dist + COMFORT_BUFFER then
            local cap_val = obs_run > 0 and math.sqrt(2 * decel * obs_run) or 0
            if cap_val < CREEP then cap_val = 0 end
            obs_cap = cap_val
          end
        end
      end
    end

    local held_by = nil
    local reaim = math.abs(chosen - bias)
    local turn_cap = nil
    if no_way or terrain_ahead or reaim > 1 / 6 then
      turn_cap = 0.06
    elseif reaim > 1 / 12 or squeeze then
      turn_cap = 0.12
    end
    local steer_cap = turn_cap
    if obs_cap and (not steer_cap or obs_cap < steer_cap) then
      steer_cap = obs_cap
    end
    if steer_cap and abs_speed > steer_cap + 0.01 then
      abs_speed = math.max(steer_cap, abs_speed - ASSIST_MAX)
      speed = speed >= 0 and abs_speed or -abs_speed
      vehicle.speed = speed
      moved_itself(my_id, tick, nil, speed)
    end

    if who then
      local cap = run > 0 and math.sqrt(2 * decel * run) or 0
      if cap < CREEP then
        cap = 0
        held_by = who
      end
      if steer_cap and steer_cap < cap then cap = steer_cap end
      sep.cap = cap
      if abs_speed > cap + 0.01 then
        local room = (who == hard_who and hard_run < run) and hard_run or run
        local need = abs_speed * abs_speed / (2 * math.max(room + 0.2, 0.05))
        if need > decel then
          local slower = math.max(0, abs_speed - math.min(ASSIST_MAX, need))
          local buffer = who.yields and YIELDER_BUFFER or COMFORT_BUFFER
          if room + buffer <= abs_speed * 2 then slower = 0 end
          vehicle.speed = speed >= 0 and slower or -slower
          moved_itself(my_id, tick, nil, speed >= 0 and slower or -slower)
        end
      elseif cap == 0 and abs_speed > 0 then
        vehicle.speed = 0
        moved_itself(my_id, tick, nil, 0)
      end
    elseif steer_cap then
      sep.cap = steer_cap
    end

    
    if held_by then
      if sep.hold_by ~= held_by.id or not sep.hold_since then
        sep.hold_by = held_by.id
        sep.hold_since = tick
      end
      local waited = tick - sep.hold_since

      if waited >= REVERSE_AFTER and sep.turn_blocked and tick - sep.turn_blocked <= 2
         and (not sep.reverse_tick or tick - sep.reverse_tick >= REVERSE_AGAIN)
         and not (state.aura_override_ticks and state.aura_override_ticks > 0) then
        local bvx, bvy = -hx * 0.05, -hy * 0.05
        local room = REVERSE_ROOM + 1
        for i = 1, #list do
          local n = list[i]
          local d = time_to_hit(pos.x, pos.y, bvx, bvy, n, CONTACT_MARGIN) * 0.05
          if d < room then room = d end
        end
        if room >= REVERSE_ROOM
           and scan_static_corridor(vehicle, state, pos, -hx, -hy, my_d.hl, REVERSE_ROOM + 0.5, my_d.hw + 0.15, false, mtype) then
          sep.reverse_tick = tick
          sep.hold_since, sep.hold_by = nil, nil
          state.aura_override_ticks = REVERSE_TICKS
          state.riding_state = {
            acceleration = defines.riding.acceleration.reversing,
            direction = defines.riding.direction.straight,
          }
          if DEBUG then log(string.format("[sep] t=%d id=%d wedged, backing out", tick, my_id)) end
          return "reversing"
        end
      end

      local goal = (state.drive_mode == "convoy" and state.convoy_slot) or state.goal
      local has_queued_in_path = false
      if state.path and #state.path > 1 then
        for idx = 1, #state.path - 1 do
          if state.path[idx] and state.path[idx].is_queue_waypoint then
            has_queued_in_path = true
            break
          end
        end
      end
      local is_last_order = not state.is_patrol and not is_escort(state)
        and not (state.order_queue and #state.order_queue > 0)
        and not (state.pending_extensions and #state.pending_extensions > 0)
        and not state.is_awaiting_extension_path
        and not state.is_awaiting_engine_path
        and not has_queued_in_path
        and not state.is_rescue_routing

      local near_goal = false
      if goal and is_last_order then
        local gx, gy = goal.x - pos.x, goal.y - pos.y
        local settle_radius = 2 * held_by.reach + 1
        near_goal = gx * gx + gy * gy <= settle_radius * settle_radius
      end

      if near_goal then
        if (held_by.parked and waited >= SETTLE_TICKS and (covers(held_by, goal.x, goal.y, MARGIN) or not sep.pick))
           or waited >= SETTLE_ANYWAY_TICKS then
          settle(state, vehicle)
          return "parked"
        end
      else
        if not sep.pick and waited >= STRICT_TICKS then
          sep.strict_id = held_by.id
          sep.strict_until = tick + 120
        end
        if held_by.driven and not held_by.same_convoy
           and (waited >= IMPATIENT_TICKS or (not sep.pick and waited >= STRICT_TICKS)) then
          sep.impatient = sep.impatient or {}
          sep.impatient[held_by.id] = tick + 600
        end
      end
    else
      sep.hold_since, sep.hold_by = nil, nil
    end

    
    local goal = (state.drive_mode == "convoy" and state.convoy_slot) or state.goal
    if goal and (sep.swerve or held_by) and not state.is_rescue_routing and not is_escort(state) then
      if sep.wd_goal_x ~= goal.x or sep.wd_goal_y ~= goal.y then
        sep.wd_goal_x, sep.wd_goal_y = goal.x, goal.y
        sep.wd_tick, sep.wd_best, sep.wd_repaths = nil, nil, 0
      end
      local gx, gy = goal.x - pos.x, goal.y - pos.y
      local to_goal = math.sqrt(gx * gx + gy * gy)
      if not sep.wd_tick or to_goal < sep.wd_best - 1 then
        sep.wd_tick, sep.wd_best = tick, to_goal
      elseif tick - sep.wd_tick >= WATCHDOG_TICKS then
        sep.wd_tick, sep.wd_best = nil, nil
        sep.wd_repaths = (sep.wd_repaths or 0) + 1
        if DEBUG then log(string.format("[sep] WATCHDOG t=%d id=%d at (%.1f,%.1f) to_goal=%.1f repaths=%d", tick, my_id, pos.x, pos.y, to_goal, sep.wd_repaths)) end
        sep.swerve, sep.pick, sep.want, sep.want_since, sep.clear_since = nil, nil, nil, nil, nil
        sep.hold_since, sep.hold_by, sep.strict_id, sep.bias = nil, nil, nil, 0
        if sep.wd_repaths <= 2 and not state.is_patrol and state.drive_mode ~= "convoy"
           and not state.is_awaiting_extension_path and not state.is_awaiting_engine_path then
          if driving.master_hold_vehicle_stop then driving.master_hold_vehicle_stop(state, vehicle, true) end
          preserve_queued_legs_on_repath(state, vehicle)
          if AD_path and AD_path.remove_path_rendering then AD_path.remove_path_rendering(state) end
          if AD_path and AD_path.render_target then AD_path.render_target(state) end
          state.path = nil
          state.path_index = nil
          state.skip_direct_path = true
          state.repath_after_tick = tick + 5
          sep.repath_tick, sep.repath_x, sep.repath_y = tick, pos.x, pos.y
          return "repath"
        elseif not state.is_patrol and state.drive_mode ~= "convoy"
               and not state.is_awaiting_extension_path and not state.is_awaiting_engine_path then
          settle(state, vehicle)
          if AD_vehicle and AD_vehicle.notify then
            AD_vehicle.notify(state, {"AUTODRIVE-messages.no-space"})
          end
          return "parked"
        end
      end
    else
      sep.wd_tick, sep.wd_best = nil, nil
    end

    return nil
  end

  
  
  
  Sep.shift_into_vehicle = function(vehicle, target)
    local my_d = dims_of(vehicle)
    local my_mtype = my_d.mtype or "ground"
    local found = vehicle.surface.find_entities_filtered{position = target, radius = my_d.r + 4, type = "car"}
    local my_id = vehicle.unit_number
    local now, after
    for i = 1, #found do
      local e = found[i]
      if e.valid and e.unit_number ~= my_id and not is_flying_or_spider(e) and not is_excluded_proxy(e) then
        local their_d = dims_of(e)
        if not is_incompatible_mtype(my_mtype, their_d.mtype or "ground") then
          after = after or hull(target, my_d, vehicle.orientation, 0.05)
          local theirs = hull(e.position, their_d, e.orientation, 0.05)
          local hit_after, depth_after = Geometry.check_obb_intersection(after, theirs)
          if hit_after then
            now = now or hull(vehicle.position, my_d, vehicle.orientation, 0.05)
            local hit_now, depth_now = Geometry.check_obb_intersection(now, theirs)
            if not hit_now or depth_after > depth_now then return true end
          end
        end
      end
    end
    return false
  end

  
  
  
  Sep.check_route_limbo = function(state, vehicle)
    local sep = state.sep
    if not (sep and sep.repath_tick) then return false end
    local pos = vehicle.position
    local dx, dy = pos.x - (sep.repath_x or pos.x), pos.y - (sep.repath_y or pos.y)
    if dx * dx + dy * dy > 4 then
      sep.repath_tick = nil
      return false
    end
    local waited = game.tick - sep.repath_tick
    local abandoned = waited > 60 and not state.goal and not state.path and not state.path_request
      and not state.is_awaiting_engine_path and not state.is_awaiting_extension_path and not state.repath_after_tick
    if waited < ROUTE_LIMBO_TICKS and not abandoned then return false end
    if DEBUG then log("[sep] no usable route came, ending the order of " .. tostring(state.id)) end
    sep.repath_tick = nil
    if AD_vehicle and AD_vehicle.clear_vehicle_orders then
      AD_vehicle.clear_vehicle_orders(state, { brake = true })
    else
      state.goal = nil
      state.last_target_goal = nil
      state.path = nil
      state.path_index = nil
      state.repath_after_tick = nil
      state.path_request = nil
      state.is_awaiting_engine_path = nil
      state.is_awaiting_extension_path = nil
      state.pending_extensions = nil
      state.target_waypoint = nil
      state.target_waypoint_id = nil
      state.is_queue_order = nil
      if AD_path and AD_path.remove_path_rendering then AD_path.remove_path_rendering(state) end
      if AD_path and AD_path.remove_target_rendering then AD_path.remove_target_rendering(state) end
      if AD_vehicle and AD_vehicle.brake then AD_vehicle.brake(state, {allow_other_direction = true}) end
    end
    state.arrived = game.tick
    state.is_driving = nil
    if AD_vehicle and AD_vehicle.mark_stop_moving then AD_vehicle.mark_stop_moving(vehicle) end
    if AD_vehicle and AD_vehicle.notify then AD_vehicle.notify(state, {"AUTODRIVE-messages.no-space"}) end
    return true
  end

  
  
  
  Sep.is_waiting = function(state)
    local sep = state and state.sep
    if not (sep and sep.hold_since and sep.tick) then return false end
    local tick = game.tick
    if tick - sep.tick > 2 then return false end
    if is_escort(state) then return true end
    return (tick - sep.hold_since) < GIVE_UP_TICKS
  end

  
  
  
  
  Sep.has_given_up = function(state)
    local sep = state and state.sep
    if not (sep and sep.hold_since and sep.tick) then return false end
    local tick = game.tick
    if tick - sep.tick > 2 then return false end
    if is_escort(state) then return false end
    return (tick - sep.hold_since) >= GIVE_UP_TICKS
  end

  
  
  
  Sep.turned = function(state, orientation)
    local sep = state.sep
    if sep and sep.id then moved_itself(sep.id, game.tick, orientation, nil) end
  end

  
  
  
  Sep.can_turn_to = function(state, vehicle, orientation)
    local sep = state.sep
    local tick = game.tick
    if not (sep and sep.near and sep.near_ids and sep.id and sep.tick == tick) then return true end
    local me = snapshot(vehicle, sep.id, tick)
    if not me then return true end
    local close = turn_watch_tick[sep.id] == tick and turn_watch[sep.id] or nil
    if not close then return true end
    local pos, my_d = me, me
    local now, after
    for i = 1, #close do
      local rec = close[i]
      if rec then
        local dx, dy = rec.x - pos.x, rec.y - pos.y
        local reach = my_d.r + rec.r + 0.15
        if dx * dx + dy * dy < reach * reach then
          now = now or hull(pos, my_d, me.o, 0.05)
          after = after or hull(pos, my_d, orientation, 0.05)
          local theirs = hull(rec, rec, rec.o, 0.05)
          local hit_after, depth_after = Geometry.check_obb_intersection(after, theirs)
          if hit_after then
            local hit_now, depth_now = Geometry.check_obb_intersection(now, theirs)
            if not hit_now or depth_after > depth_now then
              sep.turn_blocked = tick
              return false
            end
          end
        end
      end
    end
    return true
  end
end
