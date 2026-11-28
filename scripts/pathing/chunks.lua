return function(common_path)
  
  common_path.add_chunk_request = function(surface, position)

    surface = AD.ascertain_surface(surface)

    position = AD.normalize_position(position)

    local s = surface.index
    local x, y = position.x, position.y

    local enable_event = not(mod.generate_chunks and next(mod.generate_chunks))

    
    surface.request_to_generate_chunks(position)

    
    local create_tables = true
    common_path.get_chunk_data(s, x, y, create_tables)

    
    
    local event_id = "on_chunk_generated"
    if enable_event then
      AD_events.helper.add_optional_event(event_id, AD_events[event_id])
end

  end

  
  common_path.remove_chunk_request = function(surface_index, x, y)

    local s = surface_index

    local chunks = mod.generate_chunks

    if chunks and common_path.get_chunk_data(s, x, y) then
      chunks[s][x][y] = nil

      if not next(chunks[s][x]) then
        chunks[s][x] = nil
      end
      if not next(chunks[s]) then
        chunks[s] = nil
      end
end

    if not (chunks and next(chunks)) then
      mod.generate_chunks = nil

      AD_events.helper.disable_optional_events("on_chunk_generated")
    end

  end

  
  common_path.remove_vehicle_from_chunk_requests = function(state)

    local vehicle = state.entity

    if not (state.path_when_chunk and state.path_when_chunk.position and
                                      state.path_when_chunk.surface_index) then
      return
    end

    local chunk_pos = state.path_when_chunk.position

    local s = state.path_when_chunk.surface_index
    local x, y = chunk_pos.x, chunk_pos.y
    local c_data = mod.generate_chunks and common_path.get_chunk_data(s, x, y)

    local index = AD.table_contains(c_data, state.id)

    
    if index then
      c_data[index] = nil

      if not next(c_data) then
        common_path.remove_chunk_request(s, x, y)
      end
    end

    
    state.path_when_chunk = nil

  end
end
