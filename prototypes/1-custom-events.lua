



local event
for e, e_name in pairs(AD.custom_events) do
  event = {
    type = "custom-event",
    name = e_name,
  }
  data:extend({event})
end


