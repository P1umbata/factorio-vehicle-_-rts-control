

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end


AD.entered_file()

local event_data = storage.enable_optional_custom_inputs
AD.show("event_data", event_data)


AD.writeDebugNewBlock("Do we have mod.enable_optional_custom_inputs?")
if event_data then
  AD.writeDebug("Yes: Looking for old event names!")
  local old, new

  local function replace_events()
    AD.writeDebugNewBlock("Move %s to %s?", {AD.enquote(old), AD.enquote(new)})

    if event_data[old] then
      AD.writeDebug("Yes!")
      event_data[new] = event_data[old]
      event_data[old] = nil
    else
      AD.writeDebug("No!")
    end
  end

  old, new = "autodrive-cancel-path", AD.custominput_name_cancel_path
  replace_events()

  old, new = "autodrive-emergency-stop", AD.custominput_name_emergency_stop
  replace_events()

else
  AD.writeDebug("No!")
end



AD.entered_file("leave")
