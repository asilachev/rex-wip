-- The theme picker: T opens it over the list, moving previews a theme on the whole dashboard,
-- enter keeps it and esc goes back.
local config = require("wip.config")
local text = require("wip.text")
local style = require("wip.style")
local theme = require("wip.theme")
local editor = require("wip.editor")
local page = require("wip.page")

local shared = config.shared
local look, put = style.look, page.put

-- The first choice leaves it to the settings.
local FROM_SETTINGS = { name = "From your settings" }

-- The themes with every word typed in their names or groups.
local function matching(picking, typed)
  local out = {}
  for _, item in ipairs(picking.all) do
    local match, where = true, (item.name .. " " .. (item.group or "")):lower()
    for word in typed:lower():gmatch("%S+") do
      match = match and where:find(word, 1, true)
    end
    if match then out[#out + 1] = item end
  end
  return out
end

local function open(self)
  style.read_again()
  local all = theme.all()
  table.insert(all, 1, FROM_SETTINGS)
  self.typing, self.field, self.reading, self.full = "theme", editor.editor(""), false, nil
  self.picking = { all = all, found = all, at = 1, top = 0 }
  for i, item in ipairs(all) do
    if item.name == shared.theme then self.picking.at = i end
  end
end

local function close(self)
  self.typing, self.field, self.picking = nil, nil, nil
end

-- The theme to draw with: the one looked at, or else the one picked before.
local function shown(self)
  if not self.picking then return shared.theme end
  local item = self.picking.found[self.picking.at]
  if item == FROM_SETTINGS then return nil end
  if not item or item.problem then return shared.theme end
  return item.name
end

local function count(self)
  local found = self.picking.found
  local n = #found - (found[1] == FROM_SETTINGS and 1 or 0)
  return n .. (n == 1 and " theme" or " themes")
end

local function move(self, by)
  local picking = self.picking
  picking.at = math.max(1, math.min(#picking.found, picking.at + by))
end

local function keep(self)
  local item = self.picking.found[self.picking.at]
  if not item then return end
  if item.problem then return shared.say(item.problem, true) end
  shared.theme = item ~= FROM_SETTINGS and item.name or nil
  close(self)
  shared.say(shared.theme and "The theme is " .. shared.theme .. "." or "The theme is the one in your settings.")
end

-- A key while the picker is open. False when it means nothing here.
local function press(self, event)
  local key, picking = event.key, self.picking
  local far = math.max(1, (self.visible or 10) - 2)
  local by = ({ down = 1, up = -1, pagedown = far, pageup = -far, home = -math.huge, ["end"] = math.huge })[key]
  if by then
    move(self, by)
  elseif key == "enter" then
    keep(self)
  elseif key == "esc" or key == "escape" then
    close(self)
  else
    local before, was = self.field.text, picking.found[picking.at]
    if not editor.edit(self.field, event) then return false end
    if self.field.text ~= before then
      picking.found, picking.at = matching(picking, self.field.text), 1
      for i, item in ipairs(picking.found) do
        if item == was then picking.at = i end
      end
    end
  end
  return true
end

-- Text put in by a paste counts as typed.
local function pasted(self)
  self.picking.found, self.picking.at = matching(self.picking, self.field.text), 1
end

local STATES = { "you", "work", "done", "bad" }

-- The list of themes, as a page like the agents' list. places has each theme's line.
local function list_page(self, width)
  local out, picking = { lines = {}, height = 0, places = {} }, self.picking
  local y, group = 1, nil
  for i, item in ipairs(picking.found) do
    if item.group ~= group then
      y, group = i > 1 and y + 1 or y, item.group
      put(out, y, 3, { look("faint")(group) })
      y = y + 1
    end
    local on = i == picking.at
    if on then put(out, y, 2, { look("text", nil, true)((" "):rep(width - 2)) }) end
    local name = text.fit(item.name, width - 14)
    local kept = item.name == shared.theme or item == FROM_SETTINGS and not shared.theme
    put(out, y, 3, { look("you", nil, on)(on and "›" or kept and "✓" or " ") })
    put(out, y, 5, { look(item.problem and "bad" or on and "bright" or "text", on and "bold" or nil, on)(name) })
    -- Its four states in its own colours, on its own background. A pair shows its dark side.
    local colors = item.colors and (item.colors.dark or item.colors)
    if colors then
      local ground = colors.ground or on and style.colors().card or style.colors().ground
      local dots = { style.sample(nil, ground)(" ") }
      for n, state in ipairs(STATES) do
        dots[n + 1] = style.sample(colors[state], ground)("● ")
      end
      put(out, y, width - 10, dots)
    elseif item.problem then
      put(out, y, width - 10, { look("bad", nil, on)("a mistake") })
    end
    out.places[i] = { y = y, h = 1 }
    y = y + 1
    for _, words in ipairs(on and item.problem and text.flow(item.problem, width - 7) or {}) do
      put(out, y, 5, style.dress(words, "bad"))
      y = y + 1
    end
  end
  if #picking.found == 0 then put(out, 1, 3, { look("faint")("No theme matches.") }) end
  return out
end

return {
  FROM_SETTINGS = FROM_SETTINGS,
  open = open,
  close = close,
  shown = shown,
  count = count,
  move = move,
  keep = keep,
  press = press,
  pasted = pasted,
  list_page = list_page,
}
