AD.entered_file()





if not (settings.startup["autodrive-add-vehicle-grids"] and settings.startup["autodrive-add-vehicle-grids"].value) then
  AD.writeDebug("autodrive-add-vehicle-grids disabled, skipping grid assignment")
  AD.entered_file("leave")
  return
end

local grids = data.raw["equipment-grid"]


local grid_name = "autodrive-vehicle-grid"
if not grids[grid_name] then
  local eq_cats = {}
  for _, cat in ipairs({"armor", "vehicle", "universal-equipment", "vehicle-robot-equipment", "autodrive", "autodrive-sensors"}) do
    if data.raw["equipment-category"] and data.raw["equipment-category"][cat] then
      table.insert(eq_cats, cat)
    end
  end

  data:extend({
    {
      type = "equipment-grid",
      name = grid_name,
      width = 4,
      height = 2,
      equipment_categories = eq_cats
    }
  })
end


local blacklist = {
  "^logicarts%-equipment%-grid-.+$"
}

local function is_blacklisted(gname)
  for _, pat in ipairs(blacklist) do
    if gname:match(pat) then return true end
  end
  return false
end


for _, v_type in ipairs({"car", "spider-vehicle"}) do
  for _, vehicle in pairs(data.raw[v_type] or {}) do
    if vehicle.selectable_in_game ~= false then
      if not vehicle.equipment_grid then
        vehicle.equipment_grid = grid_name
      else
        local existing_grid = grids[vehicle.equipment_grid]
        if existing_grid and not existing_grid.locked and not is_blacklisted(existing_grid.name) then
          existing_grid.equipment_categories = existing_grid.equipment_categories or {}
          for _, cat in ipairs({"vehicle", "autodrive", "autodrive-sensors"}) do
            if data.raw["equipment-category"] and data.raw["equipment-category"][cat] then
              if not AD.table_contains(existing_grid.equipment_categories, cat) then
                table.insert(existing_grid.equipment_categories, cat)
              end
            end
          end
        end
      end
    end
  end
end

AD.entered_file("leave")
