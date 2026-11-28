







local COUNT_FACTOR = 1.05       


local function sort_prerequisites(a, b)

  local a_u, b_u = a.unit, b.unit
  if not a_u and not b_u then return false end
  if not a_u then return false end
  if not b_u then return true end

  local a_c, b_c = a_u.count, b_u.count
  local a_i, b_i = a_u.ingredients, b_u.ingredients

  
  if a_i and b_i then
    
    if #a_i ~= #b_i then
      return #a_i > #b_i

    
    elseif a_c and b_c then
      return a_c > b_c

    
    
    
    elseif a_c then
      return true
    end
  end
end

local function sort_unit_counts(a, b)
  return a > b
end

local techs = data.raw.technology

local tech, tier, required, unit_counts, add_this, p_max, factor




for t, t_name in pairs(AUTODRIVE_TECHS) do
  tech = techs[t_name]

  if tech then
    tier = tonumber(t_name:match("%-(%d+)%s*$")) or 1
    required = {}
    unit_counts = {}

    
    for p, prereq in pairs(tech and tech.prerequisites or AD.EMPTY_TAB) do
      if techs[prereq] then
        add_this = {
          name = prereq,
          
                  
                  
          unit = techs[prereq].unit
        }
        table.insert(required, add_this)

        
        if add_this.unit and add_this.unit.count then
          table.insert(unit_counts, add_this.unit.count)
        end
      end
    end
    
    
    table.sort(required, sort_prerequisites)

    
    table.sort(unit_counts, sort_unit_counts)

    
    
    p_max = required[1]
    if p_max and p_max.unit and p_max.unit.ingredients then
      
      
      factor = (tier == 1) and COUNT_FACTOR or 1

      
      tech.unit.count = math.ceil((unit_counts[1] or (tech.unit and tech.unit.count) or 100) * factor)

      
      
      
        
          
          
          
        
      
      tech.unit.ingredients = p_max.unit.ingredients
    end

  end
end


