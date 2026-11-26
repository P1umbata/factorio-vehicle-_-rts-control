

if script.mod_name ~= "autodrive" then
  AD.entered_file("leave", "Nothing to do for mod \""..script.mod_name.."\"!")
  return
end


AD.entered_file()




AD.writeDebugNewBlock("Trying to move sensor-related state data to subtables!")

local subtables = {
  circuit = {
    channel                   = "channel",
    link                      = "link",
    
    last_circuit_goal         = "last_circuit_goal",
    last_circuit_signals      = "last_transmitted",
  },
  logistic = {
    logistic_exports          = "exports",
    logistic_requests         = "requests",
    logistic_specials         = "specials",
    logistic_pause_until_tick = "pause_until_tick",
    logistic_trunk_slot       = "trunk_slot",
    requester                 = "requester",
    provider                  = "provider",
  },
}

AD.show("subtables", subtables)
AD.show("storage.vehicles", storage.vehicles)

local sensors

for s, state in pairs(storage.vehicles or AD.EMPTY_TAB) do
  AD.writeDebugNewBlock("Checking data of vehicle %s:", {s})

  sensors = state.sensors

  for new_tab, vars in pairs(subtables) do
    AD.writeDebug("Processing %s data:", {new_tab})

    
    if sensors[new_tab] then
      for old, new in pairs(vars) do
        if state[old] then
          AD.writeDebug("Moving state.%s to state.%s.%s!", {old, new_tab, new})
          state[new_tab] = state[new_tab] or {}
          state[new_tab][new] = table.deepcopy(state[old])
          state[old] = nil
        end
      end

    
    else
      for old, new in pairs(vars) do
        if state[old] then
          AD.writeDebug("Removing state.%s!", {old})
          state[old] = nil
        end
      end
    end
  end
end


AD.entered_file("leave")
