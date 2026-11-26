


return function(convoy)

  convoy.kmh_to_tiles_per_tick = function(kmh)
    return (kmh or 0) / 216.0
  end

  convoy.tiles_per_tick_to_kmh = function(speed)
    return (speed or 0) * 216.0
  end

  local cached_limits_tick = nil
  local cached_limits = nil

  convoy.get_convoy_speed_limits = function()
    local max_kmh = (mod.settings and mod.settings.convoy_max_speed) or 100.0
    local cap_tiles = (mod.settings and mod.settings.convoy_max_speed_tiles) or (max_kmh / 216.0)
    return {
      max_cruising_kmh = max_kmh,
      cap_100kmh = cap_tiles,
      cap_80kmh  = cap_tiles * 0.80,
    }
  end

  convoy.cap_speed_kmh = function(speed, max_kmh)
    local default_tiles = (mod.settings and mod.settings.convoy_max_speed_tiles)
                       or (((mod.settings and mod.settings.convoy_max_speed) or 100.0) / 216.0)
    local cap = max_kmh and (max_kmh / 216.0) or default_tiles
    return math.min(speed or 0, cap)
  end

end
