return function(common_events)
  local helper = common_events.helper

  
  
  
  common_events.on_gui_click = function(event)

    local elem = event.element
    if (elem and elem.valid and elem.tags and elem.tags.is_global_tab) or (elem and elem.valid and AD.prefixed(elem.name, AD.gui_prefix)) then
      AD_gui.on_gui_click(event)
end

  end

  
  
  
  common_events.on_gui_switch_state_changed = function(event)

    if not AD.prefixed(event.element.name, AD.gui_prefix) then
      return
    end

    AD_gui.on_gui_switch_state_changed(event)
  end

  
  
  
  common_events.on_gui_value_changed = function(event)

    local elem = event.element
    if elem and elem.valid and AD_gui_vehicles and AD_gui_vehicles.on_gui_value_changed then
      AD_gui_vehicles.on_gui_value_changed(event)
    end

  end

  
  
  
  
  common_events.on_gui_checked_state_changed = function(event)

    if not AD.prefixed(event.element.name, AD.gui_prefix) then
      return
    end

    if AD.prefixed(event.element.name, AD.gui_vehicles_prefix) then
      AD_gui_vehicles.on_gui_checked_state_changed(event)
    end

  end

  
  
  
  common_events.on_gui_text_changed = function(event)

    local elem = event.element
    local element = elem and elem.valid and elem.name

    if elem and elem.valid and elem.tags and elem.tags.is_global_tab then
      if AD_gui_vehicles and AD_gui_vehicles.on_gui_text_changed then
        AD_gui_vehicles.on_gui_text_changed(event)
      end
      return
    end

    if not (element and AD.prefixed(element, AD.gui_prefix)) then
      return
    end

    if AD.prefixed(element, AD.gui_vehicles_prefix) then
      AD_gui_vehicles.on_gui_text_changed(event)
    end

  end

  
  
  
  common_events.on_gui_confirmed = function(event)

    local element = event.element.name

    if not AD.prefixed(element, AD.gui_prefix) then
      return
    end

    if AD.prefixed(element, AD.gui_vehicles_prefix) then
      AD_gui_vehicles.on_gui_confirmed(event)
    end

  end

  
  
  
  common_events.on_gui_elem_changed = function(event)

    local elem = event.element
    local element = elem and elem.valid and elem.name

    if elem and elem.valid and elem.tags and elem.tags.is_global_tab then
      if AD_gui_vehicles and AD_gui_vehicles.on_gui_elem_changed then
        AD_gui_vehicles.on_gui_elem_changed(event)
      end
      return
    end

    if not (element and AD.prefixed(element, AD.gui_prefix)) then
      return
    end

  end

  
  
  
  common_events.on_gui_selected_tab_changed = function(event)

    local elem = event.element
    if elem and elem.valid and elem.name == "AD_vehicles_tabbed_pane" then
      if AD_gui_vehicles and AD_gui_vehicles.on_gui_selected_tab_changed then
        AD_gui_vehicles.on_gui_selected_tab_changed(event)
      end
    end

  end

  
  
  
  
  common_events.on_gui_opened = function(event)

    if event.entity and event.entity.valid and event.entity.name == AD.waypoint_marker_name then
      local player = AD.ascertain_player(event.player_index)
      if player and player.valid then
        player.opened = nil
      end
      if AD_path and AD_path.increment_marker_wait then
        AD_path.increment_marker_wait(event.entity, player)
      end
      return
    end

    local element = event.element
    if element and element.valid and AD.prefixed(element.name, AD.gui_prefix) then
      AD_gui.on_gui_opened(event)
    end

  end

  
  
  
  common_events.on_gui_closed = function(event)

    local element = event.element
    if element and element.valid and AD.prefixed(element.name, AD.gui_prefix) then
      AD_gui.on_gui_closed(event)
    else
      return
    end

  end

  
  
  
  common_events.on_gui_location_changed = function(event)

    local elem = event.element
    if elem and elem.valid and AD_gui_vehicles and AD_gui_vehicles.on_gui_location_changed then
      AD_gui_vehicles.on_gui_location_changed(event)
    end

  end
end
