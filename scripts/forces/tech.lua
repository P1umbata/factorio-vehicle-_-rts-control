return function(common_force)
  
  
  
  common_force.is_remote_unlocked = function(force, f_data)
    if (mod and mod.settings and mod.settings.remote_without_research)
       or (settings and settings.startup and settings.startup["autodrive-remote-without-research"]
           and settings.startup["autodrive-remote-without-research"].value == true) then
      return true
    end

    force = force and AD.ascertain_force(force)
    if not (force and force.valid) then
      return false
    end

    f_data = f_data or (mod.force_data and mod.force_data[force.name])
    if f_data and f_data.researched and next(f_data.researched) then
      return true
    end

    local tech = force.technologies["autodriving"] or force.technologies["nullius-autodriving"]
    return (tech and tech.researched) and true or false
  end

  
  
  
  common_force.is_unlock_tech_researched = function(force, techs, flags)

    force = AD.ascertain_force(force)

    do
      local t = type(techs)
      local n = (t == "table") and next(techs)
      local tmp_techs = (t == "string" and { techs }) or
                        (n and AD.ascertain_technology(n) and techs)
      if n and not tmp_techs and not flags then
        flags = table.deepcopy(techs)
      end
      techs = tmp_techs or mod.prototypes.unlock_techs
    end

    local skip_init = flags and flags.skip_init
    if not skip_init then
      local passon_flags = {create_only = true}
      common_force.init_force_data(force, passon_flags)
    end
    local f_data = mod.force_data[force.name]

    local ret = false
    if f_data then
      f_data.researched = {}
      local f_tech
      for t, tech in pairs(techs) do
        f_tech = force.technologies[tech]
        if f_tech and f_tech.researched then
          f_data.researched[tech] = true
          ret = true
        else
          f_data.researched[tech] = nil
        end
      end

      if not ret then
        f_data.researched = nil
      end
    end

    return ret
  end

  
  
  
  common_force.unlock_tech_researched = function(tech)

    tech = AD.ascertain_technology(tech)

    local force = tech.force
    local f_data = mod.force_data[force.name]

    if f_data then
      f_data.researched = f_data.researched or {}
      f_data.researched[tech.name] = true

      local update_events
      if not f_data.enable_selectiontool then
        f_data.enable_selectiontool = true
        update_events = true
      end

      common_force.set_shortcut_available(force)

      if f_data.enable_selectiontool and not f_data.show_gui then
        f_data.show_gui = true
        update_events = true
      end

      if update_events then
        AD_events.helper.update_optional_events_list()
      end
    else
      common_force.init_force_data(force)
      f_data = mod.force_data[force.name]
    end

    if f_data and f_data.show_gui and AD_gui and AD_gui.initialize_guis then
      AD_gui.initialize_guis(force)
    end

  end

  common_force.unlock_tech_unresearched = function(tech)

    local force = tech and tech.force
    local f_data = mod.force_data[force.name]
    if not f_data then
      return
    end

    local update_events = f_data.enable_selectiontool or f_data.show_gui

    if f_data.researched and f_data.researched[tech.name] then
      f_data.researched[tech.name] = nil

      if not common_force.is_remote_unlocked(force, f_data) then
        f_data.researched = nil
        f_data.enable_selectiontool = nil
        f_data.show_gui = nil
        common_force.set_shortcut_available(force)
      elseif not next(f_data.researched) then
        f_data.researched = nil
      end

      if update_events then
        AD_events.helper.update_optional_events_list()
      end
    end

    if next(force.players) and not f_data.show_gui then
      AD_gui.remove_guis(force)
    end

  end
end
