





local mod_settings = {
  
  
  
  SpidertronWeaponSwitcher = {
    
    
    ["sws-show-alternate-items"] = {
      type = "bool-setting",
      allowed_values = {true},
      forced_value = true,
      default_value = true,
    },
  },

  
  
  
  NoEquipmentGrid = {
    
    ["neg-car-setting"] = {
      type = "bool-setting",
      allowed_values = {false},
      forced_value = false,
      default_value = false,
    },
    
    ["neg-spider-vehicle-setting"] = {
      type = "bool-setting",
      allowed_values = {false},
      forced_value = false,
      default_value = false,
    },
  },
}






local setting

for m_name, m_settings in pairs(mod_settings) do
  
  if mods[m_name] then

    for s_name, s_data in pairs(m_settings) do
      setting = data.raw[s_data.type][s_name]

      
      if setting then
        
        if s_data.hidden ~= nil then
          setting.hidden = s_data.hidden
        else
          setting.hidden = true
        end
        setting.allowed_values = s_data.allowed_values
        setting.forced_value = s_data.forced_value
        setting.default_value = s_data.default_value

      
      
end
    end

  
end

end


