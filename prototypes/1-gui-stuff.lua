AD.entered_file()







local CORE_ICONPATH = "__core__/graphics/icons/mip/"




local sprites = {
  
  {
    type = 'sprite',
    name = 'autodrive-control',
    filename = AUTODRIVE_ICONPATH..'control.png',
    priority = 'extra-high-no-scale',
    flags = { 'no-crop', },
    height = 64,
    width = 64,
  },

  
  {
    type = 'sprite',
    name = 'autodrive-inactive',
    filename = AUTODRIVE_ICONPATH..'inactive.png',
    priority = 'extra-high-no-scale',
    flags = { 'no-crop', },
    height = 64,
    width = 64,
    scale = .5,
  },


  
  {
    type = 'sprite',
    name = 'autodrive-camera-on',
    filename = AUTODRIVE_ICONPATH..'camera-on.png',
    priority = 'extra-high-no-scale',
    flags = { 'no-crop', },
    height = 64,
    width = 64,
    scale = .5,
  },
  {
    type = 'sprite',
    name = 'autodrive-camera-off',
    filename = AUTODRIVE_ICONPATH..'camera-off.png',
    priority = 'extra-high-no-scale',
    flags = { 'no-crop', },
    height = 64,
    width = 64,
    scale = .5,
  },

  
  {
    type = 'sprite',
    name = 'autodrive-mapview-on',
    filename = AUTODRIVE_ICONPATH..'mapview-on.png',
    priority = 'extra-high-no-scale',
    flags = { 'no-crop', },
    height = 64,
    width = 64,
    scale = .5,
  },
  {
    type = 'sprite',
    name = 'autodrive-mapview-off',
    filename = AUTODRIVE_ICONPATH..'mapview-off.png',
    priority = 'extra-high-no-scale',
    flags = { 'no-crop', },
    height = 64,
    width = 64,
    scale = .5,
  },

  
  {
    type = 'sprite',
    name = 'autodrive-panel-show',
    filename = CORE_ICONPATH..'expand.png',
    priority = 'extra-high-no-scale',
    flags = { 'no-crop', },
    
    
    
    size = 32
  },
  {
    type = 'sprite',
    name = 'autodrive-panel-hide',
    filename = CORE_ICONPATH..'collapse.png',
    priority = 'extra-high-no-scale',
    flags = { 'no-crop', },
    
    
    
    size = 32
  },

}

for s, sprite in pairs(sprites) do
  data:extend({sprite})
  AD.created_msg(sprite)
end




local styles = {}


styles.autodrive_button_off = {
  type = "button_style",
  parent = "shortcut_bar_button",
  padding = 4,
}

styles.autodrive_button_on = {
  type = "button_style",
  parent = "shortcut_bar_button_green",
  padding = 4,
}

styles.autodrive_button_red = {
  type = "button_style",
  parent = "shortcut_bar_button_red",
  padding = 4,
}

styles.AD_toggle_button = {
  type = "button_style",
  parent = "mod_gui_button",
  padding = 4,
}


styles.AD_highlighted_value_textfield = {
  type                  = "textbox_style",
  parent                = "highlighted_value_textfield",
  
  
  font                  = "default",
  font_color            = {},
}

styles.AD_stretchable_textfield = {
  type                  = "textbox_style",
  parent                = "stretchable_textfield",
  disabled_font         = "default-bold",
  disabled_font_color   = {1, 1, 1, 1},
}


styles.AD_inner_frame = {
    type = "frame_style",
    parent = "inside_shallow_frame_with_padding",
    vertically_stretchable = "on",
    horizontal_align = "center",
    vertical_align = "center",
}

styles.AD_panel_title = {
    type = "frame_style",
    parent = "inside_shallow_frame_with_padding",
    vertically_stretchable = "on",
    horizontal_align = "center",
    vertical_align = "center",
    drag_by_title = false,
}



for s_name, s_data in pairs(styles) do
  data.raw['gui-style'].default[s_name] = s_data
  AD.writeDebug("Added button style %s", {s_name})
end




local default_v_size = 3.0
local default_scale = (default_v_size * 32) / 64

local preview_slot = {
  type = "simple-entity",
  name = "autodrive-formation-preview-slot",
  icon = AUTODRIVE_ICONPATH .. "preview-slot.png",
  icon_size = 64,
  flags = {
    "not-on-map",
    "placeable-off-grid",
    "not-repairable",
    "not-blueprintable",
    "not-deconstructable",
  },
  collision_mask = {layers = {}},
  selectable_in_game = false,
  picture = {
    filename = AUTODRIVE_ICONPATH .. "preview-slot.png",
    priority = "extra-high-no-scale",
    width = 64,
    height = 64,
    scale = default_scale,
  },
}

local preview_leader = {
  type = "simple-entity",
  name = "autodrive-formation-preview-leader",
  icon = AUTODRIVE_ICONPATH .. "preview-leader.png",
  icon_size = 64,
  flags = {
    "not-on-map",
    "placeable-off-grid",
    "not-repairable",
    "not-blueprintable",
    "not-deconstructable",
  },
  collision_mask = {layers = {}},
  selectable_in_game = false,
  picture = {
    filename = AUTODRIVE_ICONPATH .. "preview-leader.png",
    priority = "extra-high-no-scale",
    width = 64,
    height = 64,
    scale = default_scale,
  },
}

data:extend({preview_slot, preview_leader})



AD.entered_file("leave")
