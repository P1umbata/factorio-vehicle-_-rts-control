

if script.mod_name ~= "autodrive" then
  log(string.format("Nothing to do for mod \"%s\"!", script.mod_name))
  return
end



local event_data = storage.enable_optional_custom_inputs


if event_data then
  local old, new

  local function replace_events()

    if event_data[old] then
      event_data[new] = event_data[old]
      event_data[old] = nil
end
  end

  old, new = "autodrive-cancel-path", AD.custominput_name_cancel_path
  replace_events()

  old, new = "autodrive-emergency-stop", AD.custominput_name_emergency_stop
  replace_events()

end


