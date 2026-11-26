





return function(common_vehicle)

  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  
  local function execute_settings_transfer(player, source, destination)
    AD.entered_function({player, source, destination})

    if not (player and player.valid and source and source.valid and destination and destination.valid) then
      AD.entered_function(AD.EMPTY_TAB, "leave", "Invalid player, source, or destination")
      return false
    end

    
    local is_source_v = (common_vehicle.is_autodrive_vehicle and common_vehicle.is_autodrive_vehicle(source)) or
                        (source.type == "car" or source.type == "spider-vehicle" or source.type == "locomotive" or
                         source.type == "cargo-wagon" or source.type == "fluid-wagon" or source.type == "artillery-wagon")
    local is_dest_v = (common_vehicle.is_autodrive_vehicle and common_vehicle.is_autodrive_vehicle(destination)) or
                      (destination.type == "car" or destination.type == "spider-vehicle" or destination.type == "locomotive" or
                       destination.type == "cargo-wagon" or destination.type == "fluid-wagon" or destination.type == "artillery-wagon")

    if not (is_source_v and is_dest_v) then
      AD.entered_function(AD.EMPTY_TAB, "leave", "Entities are not vehicles")
      return false
    end

    
    if source.force ~= destination.force or destination.force ~= player.force then
      AD.entered_function(AD.EMPTY_TAB, "leave", "Forces do not match")
      return false
    end

    
    local current_tick = game.tick
    local src_id = source.unit_number or tostring(source)
    local dst_id = destination.unit_number or tostring(destination)
    mod.last_settings_transfer = mod.last_settings_transfer or {}
    local last = mod.last_settings_transfer[player.index]
    if last and last.tick == current_tick and last.source == src_id and last.destination == dst_id then
      AD.entered_function(AD.EMPTY_TAB, "leave", "Duplicate transfer skipped in same tick")
      return false
    end
    mod.last_settings_transfer[player.index] = {
      tick = current_tick,
      source = src_id,
      destination = dst_id,
    }

    local pasted_any = false

    
    if remote.interfaces["better_vehicle_auto_shooting"] and remote.interfaces["better_vehicle_auto_shooting"]["transfer_settings"] then
      pcall(function()
        if remote.call("better_vehicle_auto_shooting", "transfer_settings", player, source, destination) then
          pasted_any = true
        end
      end)
    end

    
    if pasted_any then
      if player.create_local_flying_text then
        player.create_local_flying_text{
          text = {"AUTODRIVE-messages.settings-pasted"},
          position = destination.position,
        }
      end

      pcall(function()
        player.play_sound{path = "utility/entity_settings_pasted"}
      end)

      
      if mod.vehicles and destination.unit_number and mod.vehicles[destination.unit_number] and AD_gui and AD_gui.update_guis then
        AD_gui.update_guis(mod.vehicles[destination.unit_number])
      end
    end

    AD.entered_function("leave")
    return pasted_any
  end

  common_vehicle.execute_settings_transfer = execute_settings_transfer

  common_vehicle.on_entity_settings_pasted = function(event)
    AD.entered_function({event})

    local player = game.get_player(event.player_index)
    local source = event.source
    local destination = event.destination

    if player and player.valid and source and source.valid and destination and destination.valid then
      mod.player_copied_vehicle = mod.player_copied_vehicle or {}
      mod.player_copied_vehicle[player.index] = source

      execute_settings_transfer(player, source, destination)
    end

    AD.entered_function("leave")
  end
end
