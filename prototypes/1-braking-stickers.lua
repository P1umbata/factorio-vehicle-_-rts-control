


local function make_braking_sticker(name, speed_mod, friction_mod)
  return {
    type = "sticker",
    name = name,
    flags = { "not-on-map" },
    hidden = true,
    duration_in_ticks = 180,
    target_movement_modifier = speed_mod,
    vehicle_speed_modifier = speed_mod,
    vehicle_friction_modifier = friction_mod,
  }
end

data:extend({
  make_braking_sticker(AD.brake_sticker_r1_name, 0.55, 2.0),
  make_braking_sticker(AD.brake_sticker_r2_name, 0.30, 5.0),
  make_braking_sticker(AD.brake_sticker_r3_name, 0.14, 12.0),
})
