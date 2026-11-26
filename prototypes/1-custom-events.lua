AD.entered_file()




local event
for e, e_name in pairs(AD.custom_events) do
  event = {
    type = "custom-event",
    name = e_name,
  }
  data:extend({event})
  AD.created_msg(event)
end



AD.entered_file("leave")
