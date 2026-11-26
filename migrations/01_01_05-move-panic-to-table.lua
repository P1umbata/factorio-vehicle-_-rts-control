

if script.mod_name ~= "autodrive" then
  AD.entered_file("leave", "Nothing to do for mod \""..script.mod_name.."\"!")
  return
end


AD.entered_file()



local new
local remove_vars = {
  "panic_msg",
  "panic_position",
  "panic_crash"
}

for v_id, v_data in pairs(storage.vehicles) do
  new = {
    enemy = v_data.panic,
    panic_msg = v_data.panic_msg,
    panic_position = v_data.panic_position,
    panic_crash = v_data.panic_crash
  }

  if next(new) then
    v_data.panic = new
  end
AD.show("v_data.panic", v_data.panic)

  for v, var in pairs(remove_vars) do
    if v_data[var] then
      v_data[var] = nil
      AD.writeDebug("Removed \"%s\" from vehicle data!", {var})
    end
  end
  AD.show("v_data", v_data)

end



AD.entered_file("leave")
