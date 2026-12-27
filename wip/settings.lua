-- Checks the settings from the Rex config, so that a slip in one is named instead of
-- breaking the dashboard or being passed over in silence.

local function type_of(value) return type(value) == "string" and tonumber(value) and "number" or type(value) end

local KINDS = { string = "text", number = "a number", boolean = "true or false", table = "a table" }

local function fits(value, kinds)
  for _, kind in ipairs(kinds) do
    -- A number in quotes has always worked, and a name may look like a number.
    if type(value) == kind or type_of(value) == kind or kind == '"' .. tostring(value) .. '"' then return true end
  end
  return false
end

-- Returns the settings that can be used, and what's wrong with the others, a line for each.
-- known has the kind of each setting, or a list of kinds, and a kind in quotes, such as
-- '"all"', is that very text. old has the names of earlier versions.
local function check(given, known, old)
  local good, wrong = {}, {}
  for name, value in pairs(given) do
    local kinds = known[name]
    if type(kinds) == "string" then kinds = { kinds } end
    if not kinds then
      if not old[name] then wrong[#wrong + 1] = ("Unknown setting in the Rex config: %s"):format(tostring(name)) end
    elseif fits(value, kinds) then
      good[name] = value
    else
      local names = {}
      for i, kind in ipairs(kinds) do
        names[i] = KINDS[kind] or kind
      end
      wrong[#wrong + 1] = ("The setting %s in the Rex config should be %s"):format(name, table.concat(names, " or "))
    end
  end
  table.sort(wrong)
  return good, wrong
end

return {
  check = check,
}
