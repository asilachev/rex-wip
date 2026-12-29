-- Every theme is readable, and the settings pick the right one.
local support = require("test.support")
local same = support.same
local theme = require("wip.theme")

local contrast = require("wip.color").contrast

-- { text, background, least }: 4.5 for text, 3 for faint text, dots and graphs. The dividers
-- ("rule") carry no meaning, so they aren't here.
local PAIRS = { { "faint", "ground", 3 }, { "faint", "card", 3 }, { "cpu", "ground", 3 }, { "card", "cursor", 4.5 } }
for _, name in ipairs { "bright", "text", "soft", "you", "link" } do -- "you" also marks what the filter found
  PAIRS[#PAIRS + 1], PAIRS[#PAIRS + 2] = { name, "ground", 4.5 }, { name, "card", 4.5 }
end
for _, name in ipairs { "work", "done", "bad" } do
  PAIRS[#PAIRS + 1] = { name, "ground", 4.5 }
  if name ~= "bad" then PAIRS[#PAIRS + 1] = { name, "card", 3 } end
end
for _, pair in ipairs { { "text", "code" }, { "folder", "folder_card" }, { "host", "host_card" } } do
  PAIRS[#PAIRS + 1], PAIRS[#PAIRS + 2] = { pair[1], pair[2], 4.5 }, { "you", pair[2], 4.5 }
end
-- Nord's dark colours stay as they were before there were themes.
local KEPT = {
  ["nord dark bad ground"] = 3,
  ["nord dark folder folder_card"] = 4.4,
  ["nord dark host host_card"] = 4.2,
}

-- The 256-colour greys as "#rrggbb". The terminal's own 16 colours are up to its user, so only
-- the greys can be checked there, on plain black and white.
local function hex(color)
  if type(color) == "number" and color >= 232 then return "#" .. ("%02x"):format(8 + (color - 232) * 10):rep(3) end
  return type(color) == "string" and color:find("^#") and color or nil
end

local names = {}
for file in assert(io.popen("ls wip/themes/*.lua")):lines() do
  names[#names + 1] = file:match("([^/]+)%.lua$")
end
same("the themes are found", #names >= 7, true)
same("the picker knows every file", table.concat(theme.OURS, " "), table.concat(names, " "))
local palettes = {}
for name, line in pairs(require("wip.palettes")) do
  local values = line:gsub("%a+=%x+", "")
  same(name .. " has 14 colours", select(2, values:gsub("%x%x%x%x%x%x", "")), 14)
  names[#names + 1], palettes[name] = name, true
end
-- How far apart two colours are, from 0 to 441.
local function apart(a, b)
  local sum = 0
  for i = 2, 6, 2 do
    sum = sum + (tonumber(a:sub(i, i + 1), 16) - tonumber(b:sub(i, i + 1), 16)) ^ 2
  end
  return math.sqrt(sum)
end
-- Where a colour is on the wheel, from 0 to 360: red, yellow at 60, green, blue at 240.
local function hue(color)
  local c = {}
  for i = 1, 3 do
    c[i] = tonumber(color:sub(i * 2, i * 2 + 1), 16)
  end
  local most, least = math.max(c[1], c[2], c[3]), math.min(c[1], c[2], c[3])
  for i = 1, 3 do
    if c[i] == most then
      return (((i - 1) * 2 + (c[i % 3 + 1] - c[(i + 1) % 3 + 1]) / math.max(1, most - least)) * 60) % 360
    end
  end
end
for _, name in ipairs(names) do
  for _, side in ipairs { "light", "dark" } do
    local set, wrong = theme.load(name, side)
    same(name .. " loads", wrong, nil)
    set.cursor = set.cursor or set.text
    local states = palettes[name] and { "you", "work", "done", "bad" } or {}
    for i, a in ipairs(states) do
      for n = i + 1, #states do
        local far = apart(set[a], set[states[n]])
        same(("%s: %s and %s look different"):format(name, a, states[n]), far >= 35 or far, true)
      end
    end
    if name ~= "rex" then
      local function warm(state) return hue(set[state]) >= 15 and hue(set[state]) <= 70 end
      same(name .. ": you is yellow or orange", warm("you") or hue(set.you), true)
      same(name .. ": work isn't", warm "work", false)
    end
    if name == "rex" then
      set.ground = side == "light" and "#ffffff" or "#000000"
      set.text, set.bright, set.cursor = nil, nil, nil
    end
    for _, pair in ipairs(PAIRS) do
      local a, b = hex(set[pair[1]]), hex(set[pair[2]])
      local what = table.concat({ name, side, pair[1], pair[2] }, " ")
      if a and b then
        local got, least = contrast(a, b), KEPT[what] or pair[3]
        same(what .. " has enough contrast", got >= least and "yes" or ("%.2f of %.1f"):format(got, least), "yes")
      elseif name ~= "rex" then
        same(what .. " is a colour", false, true)
      end
    end
  end
end

-- The settings
local BEFORE = { -- the colours of 0.1.0
  bright = "#eceff4",
  text = "#d8dee9",
  soft = "#a9b3c6",
  faint = "#8791a8",
  rule = "#4c566a",
  you = "#ebcb8b",
  work = "#81a1c1",
  done = "#a3be8c",
  link = "#88c0d0",
  bad = "#bf616a",
  card = "#3b4252",
  code = "#434c5e",
  folder = "#a3be8c",
  folder_card = "#3d4c48",
  host = "#c9a9c3",
  host_card = "#4a4560",
  cpu = "#81a1c1",
}
local colors, problem = theme.resolve {}
for name, color in pairs(BEFORE) do
  same("the default keeps its dark " .. name, colors[name].dark, color)
end
same("the default has a light version", colors.text.light, "#3b4252")
same("nothing is wrong with it", problem, nil)
same("the background stays Rex's", colors.ground, nil)
same("unless the theme's is asked for", theme.resolve({ theme_background = true }).ground.dark, "#2e3440")
same("Rex's has its colours", theme.resolve({ theme = "rex" }).you, "yellow")
same("its earlier name still works", theme.resolve({ theme = "terminal" }).work, "blue")
same("the terminal has none", theme.resolve({ theme = "terminal", theme_background = true }).ground, nil)

colors = theme.resolve { theme = "gruvbox-dark" }
same("a theme by name is the same in both", colors.you, "#fabd2f")
colors = theme.resolve { theme = { light = "gruvbox-light", dark = "tokyo-night" } }
same("a pair follows the app: light", colors.work.light, "#076678")
same("dark", colors.work.dark, "#7aa2f7")
same("half a pair leaves the default", theme.resolve({ theme = { light = "gruvbox-light" } }).work.dark, "#81a1c1")

colors = theme.resolve { theme = "gruvbox-dark", colors = { card = "#1b1e26", you = { light = "red", dark = 33 } } }
same("colors wins over the theme", colors.card, "#1b1e26")
same("and leaves the rest", colors.code, theme.resolve({ theme = "gruvbox-dark" }).code)
same("it can be a pair: light", colors.you.light, "red")
same("dark too", colors.you.dark, 33)
same("a colour that can't be mixed still pulses", theme.resolve({ colors = { work = "blue" } }).breath6, "blue")

colors, problem = theme.resolve { theme = "solarised" }
same("a wrong name says so", problem, 'There\'s no theme "solarised", so this is nord.')
same("and falls back", colors.you.dark, BEFORE.you)
colors, problem = theme.resolve { theme = { light = "nope", dark = "gruvbox-dark" } }
same("half a wrong pair says so", problem, 'There\'s no theme "nope", so this is nord.')
same("and keeps the other half", colors.you.dark, "#fabd2f")
same("a path isn't a name", select(2, theme.load("../config", "dark")), '"../config" isn\'t a theme\'s name')
package.preload["wip.themes.half"] = function() return { ground = "#000000", text = "#ffffff" } end
same("a missing colour is named", select(2, theme.load("half", "dark")), 'The theme "half" has no "bright" colour')
