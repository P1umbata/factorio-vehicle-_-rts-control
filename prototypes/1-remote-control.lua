




local NULLIUS = mods["nullius"]

                                  



local box_type        = "spidertron-remote-selected"
local filter_mode     = "whitelist"
local sel_mode        = {"entity-with-owner", "same-force", "avoid-rolling-stock"}


                                                        

local tech_order      = "autodrive-a-[control]"

local subgroup        = AUTODRIVE_SUBGROUP

local protos          = {}

local line_start = "\n  •   "

local remote_control_description = {
  "",
  "  •   ",
  {"item-description.autodrive-control-select"},
  line_start,
  {"item-description.autodrive-control-dispatch"},
  line_start,
  {"item-description.autodrive-control-follow"},
  line_start,
  {"item-description.autodrive-control-queue"},
  line_start,
  {"item-description.autodrive-control-loop"},
  line_start,
  {"item-description.autodrive-control-patrol-timer"},
  line_start,
  {"item-description.autodrive-control-quick-take"},
}

protos.item = {
  
  type                          = AD.remote_control_type,
  name                          = AD.remote_control_name,
  icon                          = AUTODRIVE_ICONPATH.."control.png",
  icon_size                     = 64,
  order                         = "c[autodrive-control]",
  flags                         = {"only-in-cursor", "spawnable", "not-stackable"},
  send_pre_selection_events     = true,
  subgroup                      = "other",
  stack_size                    = 1,
  factoriopedia_description     = {"factoriopedia-description.autodrive-control"},
  localised_description        = remote_control_description,
  
  
  
  

  
  
  
  
  
    
    
    
    
  
}
protos.item.select = {
  entity_filter_mode = "whitelist",
  mode = {"entity-with-owner", "same-force", "avoid-rolling-stock"},
  entity_type_filters = {"car", "spider-vehicle"},
  border_color = {r = 0.2, g = 0.9, b = 0.2},
  cursor_box_type = "spidertron-remote-selected",
}
protos.item.alt_select = table.deepcopy(protos.item.select)

protos.item.reverse_select = {
  mode = {"nothing"},
  border_color = {r = 0, g = 0, b = 0, a = 0},
  cursor_box_type = "not-allowed",
}
protos.item.alt_reverse_select = table.deepcopy(protos.item.reverse_select)
protos.item.super_forced_select = table.deepcopy(protos.item.select)


for i = 1, 9 do
  local num_item = table.deepcopy(protos.item)
  num_item.name = AD.remote_control_name .. "-" .. i
  num_item.icon = AUTODRIVE_ICONPATH .. "control-" .. i .. ".png"
  num_item.order = "c[autodrive-control]-" .. i
  num_item.hidden = true
  num_item.localised_name = {"item-name.autodrive-control-num", tostring(i)}
  protos["item_" .. i] = num_item
end



  
  
  
  
  
  
  
  
  
  
    
      
      
      
    
    
  
  
    
  
  


local remote_without_research = settings and settings.startup
  and settings.startup["autodrive-remote-without-research"]
  and settings.startup["autodrive-remote-without-research"].value == true


if not remote_without_research then
  protos.tech = {
    type = "technology",
    name = "autodriving",
    localised_name = {"technology-name.autodriving"},
    localised_description = {"technology-description.autodriving"},
    icon = AUTODRIVE_ICONPATH.."autodriving-tech.png",
    icon_size = 128,
    effects = {
      {
        type                = "nothing",
        icon                = AUTODRIVE_ICONPATH.."control.png",
        icon_size           = 64,
        effect_description  = {"technology-description.autodriving-effect"},
      },
    },
    prerequisites = {
      "automobilism",
    },
    unit = {
      count = 100,
      ingredients = {
        {"automation-science-pack", 1},
        {"logistic-science-pack", 1},
      },
      time = 30,
    },
    order = tech_order,
  }

  if NULLIUS then
    protos.tech.name = "nullius-"..protos.tech.name
    protos.tech.prerequisites =  { "nullius-personal-transportation-1" }
    protos.tech.unit = {
      count = 40,
      ingredients = {
        {"nullius-geology-pack", 1},
        {"nullius-climatology-pack", 1},
        {"nullius-mechanical-pack", 1},
      },
      time = 15
    }
  end
end


protos.shortcut = {
  type                  = "shortcut",
  name                  = AD.shortcut_name_remote_to_cursor,
  
  
  localised_name = {"controls.AD-give-remote-control"},
  localised_description = remote_control_description,
  action                = "lua",
  
    
    
    
  
  
  
  icon                  = AUTODRIVE_ICONPATH.."control.png",
  icon_size             = 64,
  small_icon            = AUTODRIVE_ICONPATH.."control.png",
  small_icon_size       = 64,

  associated_control_input = AD.custominput_name_remote_to_cursor,
  order                 = "b[personal-transport]-a[AD-remote-control]",
  technology_to_unlock  = (not remote_without_research) and (NULLIUS and "nullius-autodriving" or "autodriving") or nil,
  unavailable_until_unlocked = (not remote_without_research) or nil,
}


for o, object in pairs(protos) do
  data:extend({object})
end







if protos.tech then
  table.insert(AUTODRIVE_TECHS, protos.tech.name)
end




  




