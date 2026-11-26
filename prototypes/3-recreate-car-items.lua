AD.entered_file()















local cars = data.raw.car
local items = data.raw["item-with-entity-data"]
local car, placed_by, to_place, new_item


for c_name, c in pairs(AD.vehicle_prototypes_map.car) do

  car = cars[c_name]
  placed_by = car.placeable_by and car.placeable_by.item or car.name
  to_place = items[placed_by] and items[placed_by].place_result


  if to_place then
    if to_place ~= placed_by then
      new_item = table.deepcopy(items[placed_by])
      new_item.name = "AD-GCKI-dummy-item_"..new_item.name
      new_item.place_result = car.name
      
      new_item.hidden = true
      new_item.hidden_in_factoriopedia = true
      data:extend({new_item})
      AD.created_msg(new_item)

    else
      AD.writeDebug("Item for %s already exists!", {AD.argprint(car)})
    end

  end
end



AD.entered_file("leave")
