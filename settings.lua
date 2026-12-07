AD = require('common')

data:extend({
  
  
  
  {
    type = "bool-setting",
    name = "autodrive-add-vehicle-grids",
    order = "[autodrive]-[0-startup]-a",
    setting_type = "startup",
    default_value = true,
  },
  {
    type = "bool-setting",
    name = "autodrive-remote-without-research",
    order = "[autodrive]-[0-startup]-b",
    setting_type = "startup",
    default_value = false,
  },

  
  
  
  {
    type = "bool-setting",
    name = "autodrive-render-names",
    order = "[autodrive]-[per-user]-a",
    setting_type = "runtime-per-user",
    default_value = false,
  },
  {
    type = "color-setting",
    name = "autodrive-render-color",
    order = "[autodrive]-[per-user]-b",
    setting_type = "runtime-per-user",
    default_value = {r = 1.000, g = 0.630, b = 0.259},
  },
  {
    type = "int-setting",
    name = "autodrive-follow-proximity",
    order = "[autodrive]-[per-user]-c",
    setting_type = "runtime-per-user",
    default_value = 20,
    minimum_value = 10,
    maximum_value = 1000,
  },

  
  
  
  {
    type = "int-setting",
    name = "autodrive-vehicle-max-speed",
    order = "[autodrive]-[1-gameplay]-a",
    setting_type = "runtime-global",
    default_value = 100,
    minimum_value = 20,
    maximum_value = 500,
  },
  {
    type = "int-setting",
    name = "autodrive-convoy-max-speed",
    order = "[autodrive]-[1-gameplay]-b",
    setting_type = "runtime-global",
    default_value = 100,
    minimum_value = 20,
    maximum_value = 500,
  },
  {
    type = "int-setting",
    name = "autodrive-convoy-distance",
    order = "[autodrive]-[1-gameplay]-c",
    setting_type = "runtime-global",
    default_value = 100,
    minimum_value = 10,
    maximum_value = 500,
  },
  {
    type = "int-setting",
    name = "autodrive-convoy-min-vehicles",
    order = "[autodrive]-[1-gameplay]-d",
    setting_type = "runtime-global",
    default_value = 2,
    minimum_value = 2,
    maximum_value = 100,
  },
  {
    type = "bool-setting",
    name = "autodrive-convoy-enable-spidertrons",
    order = "[autodrive]-[1-gameplay]-da",
    setting_type = "runtime-global",
    default_value = false,
  },
  {
    type = "bool-setting",
    name = "autodrive-convoy-enable-aircraft",
    order = "[autodrive]-[1-gameplay]-db",
    setting_type = "runtime-global",
    default_value = false,
  },
  {
    type = "double-setting",
    name = "autodrive-formation-spacing-mult",
    order = "[autodrive]-[1-gameplay]-e",
    setting_type = "runtime-global",
    default_value = 1.0,
    minimum_value = 0.0,
    maximum_value = 10.0,
  },
  {
    type = "double-setting",
    name = "autodrive-formation-spacing-padding",
    order = "[autodrive]-[1-gameplay]-f",
    setting_type = "runtime-global",
    default_value = 2.0,
    minimum_value = 0.0,
    maximum_value = 50.0,
  },
  {
    type = "double-setting",
    name = "autodrive-obstacle-clearance-buffer",
    order = "[autodrive]-[1-gameplay]-g",
    setting_type = "runtime-global",
    default_value = 2.0,
    minimum_value = 0.0,
    maximum_value = 100.0,
  },
  {
    type = "bool-setting",
    name = "autodrive-separation-enabled",
    order = "[autodrive]-[1-gameplay]-h",
    setting_type = "runtime-global",
    default_value = true,
  },

  
  
  
  {
    type = "bool-setting",
    name = "autodrive-path-show",
    order = "[autodrive]-[2-routes]-a",
    setting_type = "runtime-global",
    default_value = true,
  },
  {
    type = "bool-setting",
    name = "autodrive-follow-path-require-remote",
    order = "[autodrive]-[2-routes]-ab",
    setting_type = "runtime-global",
    default_value = true,
  },
  {
    type = "bool-setting",
    name = "autodrive-patrol-path-show",
    order = "[autodrive]-[2-routes]-b",
    setting_type = "runtime-global",
    default_value = true,
  },
  {
    type = "int-setting",
    name = "autodrive-patrol-path-transparency-without-remote",
    order = "[autodrive]-[2-routes]-ba",
    setting_type = "runtime-global",
    default_value = 70,
    minimum_value = 0,
    maximum_value = 100,
  },
  {
    type = "double-setting",
    name = "autodrive-path-line-thickness",
    order = "[autodrive]-[2-routes]-c",
    setting_type = "runtime-global",
    default_value = 2.0,
    minimum_value = 0.5,
    maximum_value = 20.0,
  },

  
  
  
  {
    type = "bool-setting",
    name = "autodrive-visual-show-selection-frame",
    order = "[autodrive]-[3-visuals]-a0",
    setting_type = "runtime-global",
    default_value = true,
  },
  {
    type = "bool-setting",
    name = "autodrive-visual-show-status-ring",
    order = "[autodrive]-[3-visuals]-a",
    setting_type = "runtime-global",
    default_value = false,
  },
  {
    type = "bool-setting",
    name = "autodrive-visual-show-stuck-arcs",
    order = "[autodrive]-[3-visuals]-b",
    setting_type = "runtime-global",
    default_value = false,
  },
  {
    type = "bool-setting",
    name = "autodrive-vehicle-recolor",
    order = "[autodrive]-[3-visuals]-c",
    setting_type = "runtime-global",
    default_value = false,
  },
  {
    type = "bool-setting",
    name = "autodrive-visual-show-scanner-safe",
    order = "[autodrive]-[3-visuals]-d",
    setting_type = "runtime-global",
    default_value = false,
  },
  {
    type = "bool-setting",
    name = "autodrive-visual-show-scanner-blocked",
    order = "[autodrive]-[3-visuals]-e",
    setting_type = "runtime-global",
    default_value = false,
  },
  {
    type = "bool-setting",
    name = "autodrive-visual-show-scanner-target",
    order = "[autodrive]-[3-visuals]-f",
    setting_type = "runtime-global",
    default_value = false,
  },

  
  
  
  {
    type = "color-setting",
    name = "autodrive-path-color",
    order = "[autodrive]-[4-colors]-a",
    setting_type = "runtime-global",
    default_value = {r = 0.15, g = 0.75, b = 0.30},
  },
  {
    type = "color-setting",
    name = "autodrive-patrol-path-color",
    order = "[autodrive]-[4-colors]-b",
    setting_type = "runtime-global",
    default_value = {r = 0.75, g = 0.25, b = 0.95},
  },
  {
    type = "color-setting",
    name = "autodrive-visual-stuck-arcs-color",
    order = "[autodrive]-[4-colors]-c",
    setting_type = "runtime-global",
    default_value = {r = 1.00, g = 0.50, b = 0.00},
  },
  {
    type = "color-setting",
    name = "autodrive-visual-scanner-safe-color",
    order = "[autodrive]-[4-colors]-e",
    setting_type = "runtime-global",
    default_value = {r = 0.20, g = 0.65, b = 0.80},
  },
  {
    type = "color-setting",
    name = "autodrive-visual-scanner-blocked-color",
    order = "[autodrive]-[4-colors]-f",
    setting_type = "runtime-global",
    default_value = {r = 0.75, g = 0.20, b = 0.20},
  },
  {
    type = "color-setting",
    name = "autodrive-visual-scanner-target-color",
    order = "[autodrive]-[4-colors]-g",
    setting_type = "runtime-global",
    default_value = {r = 0.20, g = 0.85, b = 0.35},
  },
  {
    type = "color-setting",
    name = "autodrive-visual-order-reticle-color",
    order = "[autodrive]-[4-colors]-h",
    setting_type = "runtime-global",
    default_value = {r = 0.15, g = 0.60, b = 0.30, a = 0.65},
  },
})
