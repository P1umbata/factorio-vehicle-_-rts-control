

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end



mod = storage


if not (mod.path_renderings) then
  mod.path_renderings = {}
  local renderings = mod.path_renderings

  local normal, chart
  local color = {r = 0.7, g = 0.7, b = 0.3 }

  local segment_data = {
    color = color,
    width = 2,
    gap_length = 0.6,
    dash_length = 0.4,
    
    
    
    
    draw_on_ground = true,
    render_mode = "chart",
  }
  local pointer_data = {
    color = color,
    radius = 0.25,
    filled = true,
    
    
    
    draw_on_ground = true,
    render_mode = "chart",
  }

  local surface, forces, target, pointer

  for id, state in pairs(mod.vehicles or AD.EMPTY_TAB) do

    if state.entity and state.entity.valid then
      surface = state.entity.surface
      forces = { state.entity.force }
      target = state.goal

      
      if state.segments or state.pointer then
        renderings[id] = {}

        segment_data.surface = surface
        segment_data.forces = forces

        
        

        for s, segment in pairs(state.segments) do
          segment = AD.ascertain_rendering(segment)
          if segment and segment.valid then
            normal = segment
            segment_data.from = normal.from
            segment_data.to = normal.to
            chart = rendering.draw_line(segment_data)
            table.insert(renderings[id], {game = normal, chart = chart})
          end
        end
        state.segments = nil

        pointer = AD.ascertain_rendering(state.pointer)
        if pointer and pointer.valid then
          pointer_data.surface = surface
          pointer_data.forces = forces
          pointer_data.target = target

          renderings[id].pointer = {
            game = pointer,
            chart = rendering.draw_circle(pointer_data),
          }

end

      end
    end
  end
end


