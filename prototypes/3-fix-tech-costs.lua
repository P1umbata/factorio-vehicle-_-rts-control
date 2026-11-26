AD.entered_file()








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
      AD.writeDebug("Different amount of ingredients!")
      AD.show(a.name, #a_i)
      AD.show(b.name, #b_i)
      AD.show(#a_i.." > "..#b_i, #a_i > #b_i)
      return #a_i > #b_i

    
    elseif a_c and b_c then
      AD.writeDebug("Both techs use unit.count!")
      AD.show(a.name, a_c)
      AD.show(b.name, b_c)
      AD.show(a_c.." > "..b_c, a_c > b_c)
      return a_c > b_c

    
    
    
    elseif a_c then
      AD.writeDebug("Using unit.count of tech \"%s\"!", {a.name})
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
AD.show("t_name", t_name)
    tier = tonumber(t_name:match("%-(%d+)%s*$")) or 1
AD.show("tier", tier)
    required = {}
    unit_counts = {}

    
    AD.writeDebug("Collecting prerequisites of %s!", {AD.argprint(tech)})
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
AD.show("Sorted prerequisites", required)

    
    table.sort(unit_counts, sort_unit_counts)
AD.show("Sorted unit_counts", unit_counts)

    
    
    p_max = required[1]
    if p_max and p_max.unit and p_max.unit.ingredients then
      
      
      factor = (tier == 1) and COUNT_FACTOR or 1

      
      tech.unit.count = math.ceil((unit_counts[1] or (tech.unit and tech.unit.count) or 100) * factor)
      AD.writeDebug("Set unit.count of %s: %s",
                    {AD.argprint(tech), tech.unit.count})

      
      
      
        
          
          
          
        
      
AD.writeDebugNewBlock("Setting tech.unit.ingredients!")
      tech.unit.ingredients = p_max.unit.ingredients
      AD.show("New unit", tech.unit)
    end

  end
end


AD.entered_file("leave")
