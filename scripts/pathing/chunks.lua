return function(common_path)
  
  common_path.add_chunk_request = function(surface, position)
    AD.entered_function({surface, position})

    surface = AD.ascertain_surface(surface)
    if not (surface and surface.valid) then
      AD.arg_err(surface, "surface specification")
    end

    position = AD.normalize_position(position)
    if not (position.x and position.y) then
      AD.arg_err(position, "chunk position")
    end

    local s = surface.index
    local x, y = position.x, position.y

    local enable_event = not(mod.generate_chunks and next(mod.generate_chunks))

    
    surface.request_to_generate_chunks(position)

    
    AD.writeDebug("Initializing table in mod.generate_chunks!")
    local create_tables = true
    common_path.get_chunk_data(s, x, y, create_tables)

    
    
    local event_id = "on_chunk_generated"
    AD.writeDebugNewBlock("Activate handler for %s?", {event_id})
    if enable_event then
      AD.writeDebug("Yes!")
      AD_events.helper.add_optional_event(event_id, AD_events[event_id])
    else
      AD.writeDebug("No: there already are chunk requests!")
    end

    AD.entered_function("leave")
  end

  
  common_path.remove_chunk_request = function(surface_index, x, y)
    AD.entered_function({surface_index, x, y})

    local s = surface_index

    AD.writeDebugNewBlock("Remove chunk[%s][%s][%s]?", {s, x, y})
    local chunks = mod.generate_chunks

    if chunks and common_path.get_chunk_data(s, x, y) then
      AD.writeDebug("Yes!")
      chunks[s][x][y] = nil

      if not next(chunks[s][x]) then
        AD.writeDebug("Removing chunks[%s][%s]!", {s, x})
        chunks[s][x] = nil
      end
      if not next(chunks[s]) then
        AD.writeDebug("Removing chunks[%s]!", {s})
        chunks[s] = nil
      end
    else
      AD.writeDebug("No: chunk is not in list!")
    end

    AD.writeDebugNewBlock("Do we have pending chunk requests?")
    if chunks and next(chunks) then
      AD.writeDebug("Yes!")
    else
      AD.writeDebug("No: removing mod.generate_chunks!")
      mod.generate_chunks = nil

      AD.writeDebugNewBlock("Disabling handler for event on_chunk_generated!")
      AD_events.helper.disable_optional_events("on_chunk_generated")
    end

    AD.entered_function("leave")
  end

  
  common_path.remove_vehicle_from_chunk_requests = function(state)
    AD.entered_function({state})

    AD.assert(state, "table", "vehicle state")

    local vehicle = state.entity

    if not (state.path_when_chunk and state.path_when_chunk.position and
                                      state.path_when_chunk.surface_index) then
      AD.entered_function(AD.EMPTY_TAB, "leave", "no path_when_chunk data")
      return
    end

    local chunk_pos = state.path_when_chunk.position

    local s = state.path_when_chunk.surface_index
    local x, y = chunk_pos.x, chunk_pos.y
    local c_data = mod.generate_chunks and common_path.get_chunk_data(s, x, y)

    local index = AD.table_contains(c_data, state.id)

    
    AD.writeDebugNewBlock("Is a chunk request registered for %s?",
                          {AD.argprint(vehicle)})
    if index then
      AD.writeDebug("Yes: removing vehicle %s from list!", {c_data[index]})
      c_data[index] = nil

      if not next(c_data) then
        AD.writeDebugNewBlock("No vehicles waiting for chunk! Removing [%s][%s][%s]!",
                              {s, x, y})
        common_path.remove_chunk_request(s, x, y)
      end
    end

    
    AD.writeDebugNewBlock("Removing state.path_when_chunk!")
    state.path_when_chunk = nil

    AD.entered_function("leave")
  end
end
