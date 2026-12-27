-- Whether this Rex has what the dashboard uses. Lua blocks are experimental, so an update may
-- take something away. This file and what wip.lua does with it use nothing but plain Lua.
local USED = {
  "block_type",
  "call",
  "every",
  "after",
  "exec",
  "fs.home_dir",
  "json.array",
  "json.decode",
  "json.encode",
  "text.truncate",
  "text.width",
  "text.wrap",
  "time.now",
  "time.parse",
  "tui.style",
}

-- What to tell the user, or nil when nothing is missing.
local function problem(rex)
  local missing = {}
  for _, path in ipairs(USED) do
    local at = rex
    for name in path:gmatch("[^.]+") do
      at = type(at) == "table" and at[name] or nil
    end
    if at == nil then missing[#missing + 1] = "rex." .. path end
  end
  if #missing == 0 then return nil end
  return "The dashboard needs Rex Server 1.1, and this Rex doesn't have "
    .. table.concat(missing, ", ")
    .. ". If your Rex is newer, update rex-wip."
end

-- Prints a text without anything that may be missing.
local function print_text(screen, text)
  local x, y = 3, 1
  for word in text:gmatch("%S+") do
    if x > 3 and x + #word > screen.width then
      x, y = 3, y + 1
    end
    screen:print(x, y, word)
    x = x + #word + 1
  end
end

return {
  problem = problem,
  print_text = print_text,
}
