

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end


AD.entered_file()

mod = storage



AD.writeDebugNewBlock("Does mod.path_renderings exist?")
if mod.path_renderings then
  AD.writeDebug("Yes: nothing to do")
else
  AD.writeDebug("No: creating it!")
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

  AD.writeDebugNewBlock("Checking vehicle states for path segments!")
  for id, state in pairs(mod.vehicles or AD.EMPTY_TAB) do
AD.show("state.segments ("..id..")", state.segments)

    if state.entity and state.entity.valid then
      surface = state.entity.surface
      forces = { state.entity.force }
      target = state.goal

      
      if state.segments or state.pointer then
        AD.writeDebugNewBlock("Initializing mod.path_renderings[%s]!", {id})
        renderings[id] = {}

        AD.writeDebugNewBlock("Adjusting pass_on.surface and pass_on.force!")
        segment_data.surface = surface
        segment_data.forces = forces

        
        

        AD.writeDebugNewBlock("Trying to move renderings of path segments!")
        for s, segment in pairs(state.segments) do
AD.show(s, segment)
          segment = AD.ascertain_rendering(segment)
AD.show("segment", segment)
          if segment and segment.valid then
            normal = segment
AD.show("normal", normal)
            segment_data.from = normal.from
            segment_data.to = normal.to
AD.show("segment_data", segment_data)
            chart = rendering.draw_line(segment_data)
AD.show("chart", chart)
            table.insert(renderings[id], {game = normal, chart = chart})
          end
        end
        state.segments = nil

        AD.writeDebugNewBlock("Try to move rendering for destination pointer?")
        pointer = AD.ascertain_rendering(state.pointer)
        if pointer and pointer.valid then
          AD.writeDebug("Yes: adjusting surface, forces, and target in data!")
          pointer_data.surface = surface
          pointer_data.forces = forces
          pointer_data.target = target

          renderings[id].pointer = {
            game = pointer,
            chart = rendering.draw_circle(pointer_data),
          }

        else
          AD.writeDebug("No!")
        end


AD.show("state.path", state.path)
AD.show("renderings["..id.."]", renderings[id])
      end
    end
  end
end


AD.entered_file("leave")
