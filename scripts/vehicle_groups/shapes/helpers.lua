


local helpers = {}




function helpers.resolve_axes(context)
  local dir = context and context.dir
  local ux, uy = 1.0, 0.0
  if dir and dir.x and dir.y then
    local dlen = math.sqrt(dir.x * dir.x + dir.y * dir.y)
    if dlen > 0.01 then
      ux = dir.x / dlen
      uy = dir.y / dlen
    end
  end
  return ux, uy, -uy, ux
end

return helpers
