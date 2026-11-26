

if script.mod_name ~= "autodrive" then
  AD.entered_file("leave", "Nothing to do for mod \""..script.mod_name.."\"!")
  return
end
AD.entered_file()






do
  AD.writeDebugNewBlock("Make sure state.bumped is a number")
  local default = 1
  for s, state in pairs(storage.vehicles or AD.EMPTY_TAB) do
    AD.writeDebug("Checking data for %s", {AD.argprint(state.entity)})
    if state.bumped then
      if type(state.bumped) ~= "number" then
        AD.writeDebug("Replacing %s with default value (%s)!",
                      {state.bumped, default})
        state.bumped = default
      elseif state.bumped == 0 then
        AD.writeDebug("Removing state.bumped (0)!")
        state.bumped = nil
      end
    end
  end
end


do
  AD.writeDebugNewBlock("Combine state.notify_msg and state.notify_tick!")
  for s, state in pairs(storage.vehicles or AD.EMPTY_TAB) do
    AD.writeDebugNewBlock("Checking data for %s", {AD.argprint(state.entity)})
    if state.notify_msg and state.notify_tick then
      AD.writeDebug("Creating table state.notify!")
      state.notify = {
        msg = state.notify_msg,
        tick = state.notify_tick,
      }
    end

    if state.notify_msg then
      AD.writeDebug("Removing state.notify_msg!")
      state.notify_msg = nil
    end
    if state.notify_tick then
      AD.writeDebug("Removing state.notify_tick!")
      state.notify_tick = nil
    end
  end
end


do
  AD.writeDebugNewBlock("Rename state.request to state.path_request!")
  for s, state in pairs(storage.vehicles or AD.EMPTY_TAB) do
    AD.writeDebugNewBlock("Checking data for %s", {AD.argprint(state.entity)})
    if state.request then
      AD.writeDebug("Renaming state.request --> state.path_request!")
      state.path_request = state.request
      state.request = nil
    end
  end
end



AD.entered_file("leave")
