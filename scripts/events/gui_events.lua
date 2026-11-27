return function(common_events)
  local helper = common_events.helper

  
  
  
  common_events.on_gui_click = function(event)
    AD.entered_event(event)

    local elem = event.element
    if (elem and elem.valid and elem.tags and elem.tags.is_global_tab) or (elem and elem.valid and AD.prefixed(elem.name, AD.gui_prefix)) then
      AD_gui.on_gui_click(event)
    else
      AD.writeDebug("Nothing to do for %s!", {AD.argprint(event.element)})
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_gui_switch_state_changed = function(event)
    AD.entered_event(event)


    if not AD.prefixed(event.element.name, AD.gui_prefix) then
      AD.entered_event(event, "leave", "nothing to do for "..AD.argprint(event.element))
      return
    end

    AD_gui.on_gui_switch_state_changed(event)
    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_gui_value_changed = function(event)
    AD.entered_event(event)

    local elem = event.element
    if elem and elem.valid and AD_gui_vehicles and AD_gui_vehicles.on_gui_value_changed then
      AD_gui_vehicles.on_gui_value_changed(event)
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  
  common_events.on_gui_checked_state_changed = function(event)
    AD.entered_event(event)


    if not AD.prefixed(event.element.name, AD.gui_prefix) then
      AD.entered_event(event, "leave", "nothing to do for "..AD.argprint(event.element))
      return
    end

    if AD.prefixed(event.element.name, AD.gui_vehicles_prefix) then
      AD_gui_vehicles.on_gui_checked_state_changed(event)
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_gui_text_changed = function(event)
    AD.entered_event(event)

    local elem = event.element
    local element = elem and elem.valid and elem.name

    if elem and elem.valid and elem.tags and elem.tags.is_global_tab then
      if AD_gui_vehicles and AD_gui_vehicles.on_gui_text_changed then
        AD_gui_vehicles.on_gui_text_changed(event)
      end
      AD.entered_event(event, "leave")
      return
    end

    if not (element and AD.prefixed(element, AD.gui_prefix)) then
      AD.entered_event(event, "leave", "Nothing to do for "..AD.argprint(element).."!")
      return
    end

    if AD.prefixed(element, AD.gui_vehicles_prefix) then
      AD_gui_vehicles.on_gui_text_changed(event)
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_gui_confirmed = function(event)
    AD.entered_event(event)

    local element = event.element.name

    if not AD.prefixed(element, AD.gui_prefix) then
      local reason = string.format("Nothing to do for %s!", AD.argprint(event.element) or "nil")
      AD.entered_event(event, "leave", reason)
      return
    end

    if AD.prefixed(element, AD.gui_vehicles_prefix) then
      AD.writeDebugNewBlock("Textfield on main GUI has been confirmed!")
      AD_gui_vehicles.on_gui_confirmed(event)
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_gui_elem_changed = function(event)
    AD.entered_event(event)

    local elem = event.element
    local element = elem and elem.valid and elem.name

    if elem and elem.valid and elem.tags and elem.tags.is_global_tab then
      if AD_gui_vehicles and AD_gui_vehicles.on_gui_elem_changed then
        AD_gui_vehicles.on_gui_elem_changed(event)
      end
      AD.entered_event(event, "leave")
      return
    end

    if not (element and AD.prefixed(element, AD.gui_prefix)) then
      local reason = string.format("Nothing to do for %s!", AD.argprint(event.element) or "nil")
      AD.entered_event(event, "leave", reason)
      return
    end



    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_gui_selected_tab_changed = function(event)
    AD.entered_event(event)

    local elem = event.element
    if elem and elem.valid and elem.name == "AD_vehicles_tabbed_pane" then
      if AD_gui_vehicles and AD_gui_vehicles.on_gui_selected_tab_changed then
        AD_gui_vehicles.on_gui_selected_tab_changed(event)
      end
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  
  common_events.on_gui_opened = function(event)
    AD.entered_event(event)

    if event.entity and event.entity.valid and event.entity.name == AD.waypoint_marker_name then
      local player = AD.ascertain_player(event.player_index)
      if player and player.valid then
        player.opened = nil
      end
      if AD_path and AD_path.increment_marker_wait then
        AD_path.increment_marker_wait(event.entity, player)
      end
      AD.entered_event(event, "leave")
      return
    end

    local element = event.element
    AD.show("element", element)
    if element and element.valid and AD.prefixed(element.name, AD.gui_prefix) then
      AD_gui.on_gui_opened(event)
    else
      AD.writeDebug("Nothing to do for %s!", {AD.argprint(element)})
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_gui_closed = function(event)
    AD.entered_event(event)

    local element = event.element
    AD.show("element", element)
    if element and element.valid and AD.prefixed(element.name, AD.gui_prefix) then
      AD_gui.on_gui_closed(event)
    else
      local reason = string.format("Nothing to do for %s!", AD.argprint(element) or "nil")
      AD.entered_event(event, "leave", reason)
      return
    end

    AD.entered_event(event, "leave")
  end

  
  
  
  common_events.on_gui_location_changed = function(event)
    AD.entered_event(event)

    local elem = event.element
    if elem and elem.valid and AD_gui_vehicles and AD_gui_vehicles.on_gui_location_changed then
      AD_gui_vehicles.on_gui_location_changed(event)
    end

    AD.entered_event(event, "leave")
  end
end
