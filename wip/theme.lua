-- Turns the settings into the dashboard's colours. A theme is a file in wip/themes: one set of
-- colours, or { light = set, dark = set } to follow the app's appearance. Or a line in
-- wip/palettes.lua. Or it's a Ghostty
-- file of yours in ~/.config/rex/wip-themes, which wins over one of ours with the same name.
local color = require("wip.color")
local ghostty = require("wip.ghostty")
local palettes = require("wip.palettes")

local mix = color.mix
local DEFAULT = "nord"
local NEEDED =
  { "bright", "text", "soft", "faint", "rule", "you", "work", "done", "bad", "link", "host", "card", "code" }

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

-- "Rose Pine Moon", "rose_pine_moon" and "rose-pine-moon" are the same theme.
local function slug(name) return (name:lower():gsub("[^%w]+", "-"):gsub("^%-+", ""):gsub("%-+$", "")) end

local function own_folder()
  local config = os.getenv("XDG_CONFIG_HOME")
  if not config or config == "" then config = rex.fs.home_dir() .. "/.config" end
  return config .. "/rex/wip-themes"
end

-- Your own theme files by slug, each its colours or what's wrong with it. Rex lets nothing read the
-- disk while it draws, so they're read when the dashboard loads and when the picker opens.
local yours = {}
local function read_yours()
  local folder = own_folder()
  local list = rex.fs.list and rex.fs.list(folder)
  yours = {}
  for _, file in ipairs(type(list) == "table" and list or {}) do
    local id = slug((file.name:gsub("%.conf$", ""):gsub("%.theme$", "")))
    if file.kind ~= "directory" and not file.name:find("^%.") and id ~= "" then
      local palette, wrong = nil, "it can't be read"
      local text = rex.fs.read(folder .. "/" .. file.name)
      if text then palette, wrong = ghostty.parse(text) end
      yours[id] = { colors = palette and ghostty.colors(palette), wrong = wrong }
    end
  end
end

-- A theme's set, or both of its sets, or nil and what's wrong.
local function find(name, ours)
  local id = slug(name)
  local own = not ours and yours[id]
  if id == "terminal" and not own then id = "rex" end -- its name before 0.3.0
  if own and own.colors then return own.colors end
  if own then return nil, ('The theme "%s" has a mistake: %s'):format(name, own.wrong) end
  if palettes[id] then return ghostty.colors(ghostty.from_line(palettes[id])) end
  local ok, theme = pcall(require, "wip.themes." .. id)
  if ok then return theme end
  if tostring(theme):find("not found", 1, true) then return nil, ('There\'s no theme "%s"'):format(name) end
  return nil, ('The theme "%s" has an error: %s'):format(name, tostring(theme))
end

-- Every theme by name, for the picker. OURS are the files of wip/themes, and wip/palettes.lua has the rest.
local OURS = {
  "catppuccin-latte",
  "catppuccin-mocha",
  "gruvbox-dark",
  "gruvbox-light",
  "nord",
  "rex",
  "tokyo-night",
}
-- Each is { name, group, colors }: yours, those that follow the app, dark and light. One with a
-- mistake has problem in place of colors.
local GROUPS = { "Yours", "Follows Rex", "Dark", "Light" }
local function all()
  local out, names = {}, {}
  for _, name in ipairs(OURS) do
    names[#names + 1] = not yours[name] and name or nil
  end
  for name in pairs(palettes) do
    names[#names + 1] = not yours[name] and name or nil
  end
  for name in pairs(yours) do
    names[#names + 1] = name
  end
  for _, name in ipairs(names) do
    local theme, problem = find(name)
    local group = 1
    if not yours[name] then
      group = (theme.dark or not theme.ground) and 2 or color.is_dark(theme.ground) and 3 or 4
    end
    out[#out + 1] = { name = name, group = GROUPS[group], order = group, colors = theme, problem = problem }
  end
  table.sort(out, function(a, b)
    if a.order ~= b.order then return a.order < b.order end
    return a.name < b.name
  end)
  return out
end

-- The set for "light" or "dark", or nil and what's wrong. With ours, your files don't count.
local function load(name, side, ours)
  if type(name) ~= "string" or name:find("/", 1, true) or not name:find("^%w") then
    return nil, ('"%s" isn\'t a theme\'s name'):format(tostring(name))
  end
  local theme, wrong = find(name, ours)
  if not theme then return nil, wrong end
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
      set = assert(load(DEFAULT, side, true))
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

read_yours()
for _, name in ipairs(OURS) do -- also before anything is drawn
  pcall(require, "wip.themes." .. name)
end

return {
  STEPS = STEPS,
  slug = slug,
  read_yours = read_yours,
  all = all,
  OURS = OURS,
  load = load,
  resolve = resolve,
}
