

if script.mod_name ~= "autodrive" then
  return
end






do
  local default = 1
  for s, state in pairs(storage.vehicles or AD.EMPTY_TAB) do
    if state.bumped then
      if type(state.bumped) ~= "number" then
        state.bumped = default
      elseif state.bumped == 0 then
        state.bumped = nil
      end
    end
  end
end


do
  for s, state in pairs(storage.vehicles or AD.EMPTY_TAB) do
    if state.notify_msg and state.notify_tick then
      state.notify = {
        msg = state.notify_msg,
        tick = state.notify_tick,
      }
    end

    if state.notify_msg then
      state.notify_msg = nil
    end
    if state.notify_tick then
      state.notify_tick = nil
    end
  end
end


do
  for s, state in pairs(storage.vehicles or AD.EMPTY_TAB) do
    if state.request then
      state.path_request = state.request
      state.request = nil
    end
  end
end


