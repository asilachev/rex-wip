-- Turns the settings into the dashboard's colours. A theme is a file in wip/themes: one set of
-- colours, or { light = set, dark = set } to follow the app's appearance.
local DEFAULT = "nord"
local NEEDED =
  { "bright", "text", "soft", "faint", "rule", "you", "work", "done", "bad", "link", "host", "card", "code" }

local function rgb(color)
  local r, g, b = tostring(color):match("^#(%x%x)(%x%x)(%x%x)$")
  if r then return { tonumber(r, 16), tonumber(g, 16), tonumber(b, 16) } end
end

-- The colour some part of the way from one to another. Nil unless both are "#rrggbb".
local function mix(from, to, part)
  local a, b = rgb(from), rgb(to)
  if not a or not b then return nil end
  local out = "#"
  for i = 1, 3 do
    out = out .. ("%02x"):format(math.floor(a[i] + (b[i] - a[i]) * part + 0.5))
  end
  return out
end

-- A theme's set with the colours it leaves out: backgrounds are tints of its own.
local function filled(set)
  local out = {}
  for name, color in pairs(set) do
    out[name] = color
  end
  out.folder, out.cpu = out.folder or out.done, out.cpu or out.work
  out.card = out.card or mix(out.ground, out.text, 0.08)
  out.code = out.code or mix(out.ground, out.text, 0.12)
  out.folder_card = out.folder_card or mix(out.ground, out.folder, 0.12) or out.code
  out.host_card = out.host_card or mix(out.ground, out.host, 0.12) or out.code
  return out
end

-- The set for "light" or "dark", or nil and what's wrong.
local function load(name, side)
  if type(name) ~= "string" or not name:find("^[%w_-]+$") then
    return nil, ('"%s" isn\'t a theme\'s name'):format(tostring(name))
  end
  local ok, theme = pcall(require, "wip.themes." .. name)
  if not ok then
    if tostring(theme):find("not found", 1, true) then return nil, ('There\'s no theme "%s"'):format(name) end
    return nil, ('The theme "%s" has an error: %s'):format(name, tostring(theme))
  end
  local set = type(theme) == "table" and (theme[side] or theme)
  if type(set) ~= "table" then return nil, ('The theme "%s" has no colours'):format(name) end
  set = filled(set)
  for _, needed in ipairs(NEEDED) do
    if not set[needed] then return nil, ('The theme "%s" has no "%s" colour'):format(name, needed) end
  end
  return set
end

-- A working dot's shades, from dim to full.
local STEPS = 6
local function add_shades(set)
  for i = 0, STEPS do
    -- Colours that can't be mixed just alternate.
    set["breath" .. i] = mix(set.rule, set.work, i / STEPS) or (i < STEPS / 2 and set.rule or set.work)
  end
end

local function side_of(color, side)
  if type(color) == "table" then return color[side] end
  return color
end

-- The colours by name, each a Rex colour, and what's wrong with the setting, if anything.
local function resolve(settings)
  local wanted, problem = settings.theme or DEFAULT, nil
  local own = type(settings.colors) == "table" and settings.colors or {}
  local sets = {}
  for _, side in ipairs { "light", "dark" } do
    local name = wanted
    if type(wanted) == "table" then name = wanted[side] or DEFAULT end
    local set, wrong = load(name, side)
    if not set then
      problem = wrong .. ", so this is " .. DEFAULT .. "."
      set = assert(load(DEFAULT, side))
    end
    if not settings.theme_background then set.ground = nil end
    for key, color in pairs(own) do
      set[key] = side_of(color, side)
    end
    set.cursor = set.cursor or set.text
    add_shades(set)
    sets[side] = set
  end
  local colors = {}
  for _, side in ipairs { "light", "dark" } do
    for key in pairs(sets[side]) do
      local light, dark = sets.light[key], sets.dark[key]
      -- Only one side has a ground when the other is the terminal's.
      if light ~= dark then
        colors[key] = { light = light or "default", dark = dark or "default" }
      else
        colors[key] = light
      end
    end
  end
  return colors, problem
end

return {
  STEPS = STEPS,
  mix = mix,
  load = load,
  resolve = resolve,
}
