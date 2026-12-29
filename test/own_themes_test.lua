-- Themes from Ghostty's files, and the picker (#54).
local support = require("test.support")
local same = support.same
local color = require("wip.color")
local ghostty = require("wip.ghostty")
local theme = require("wip.theme")

same("black on white", ("%.0f"):format(color.contrast("#000000", "#ffffff")), "21")

-- A file as Ghostty has it
local FILE = [[
# A comment
palette = 0=#26233a
palette = 1=#eb6f92
palette = 2 = 31748f
palette = 3=#f6c177
palette = 4=#9ccfd8
palette = 5=#c4a7e7
palette = 6=#ebbcba
palette = 9=#ff7096
background = #191724
foreground = "#E0DEF4"
cursor-color = #e0def4
font-family = Geist Mono
]]
local palette = assert(ghostty.parse(FILE))
same("the background", palette.background, "#191724")
same("quotes and capitals are fine", palette.foreground, "#e0def4")
same("so are spaces, and no #", palette[2], "#31748f")
local set = ghostty.colors(palette)
same("a colour that reads well stays as it is", set.you, "#f6c177")
same("a faint one doesn't", set.done ~= "#31748f" and color.contrast(set.done, set.ground) >= 4.5, true)

-- A few lines
local SHORT = "background = #101418\nforeground = #dde\nyou = #fc6\nwork = #6af\ndone = #7d8\nbad = #f67\nlink = #6dd\nhost = #c9f\n"
set = ghostty.colors(assert(ghostty.parse(SHORT)))
same("our own names are enough", set.work, "#66aaff")
same("the rest is mixed", set.card, color.mix("#101418", set.text, 0.08))
same("a colour of the rest can be set", ghostty.colors(ghostty.parse(SHORT .. "card = #223344")).card, "#223344")

-- Mistakes
local function wrong(text) return select(2, ghostty.parse(text)) end
same("no background", wrong "foreground = #ffffff", "there's no background")
same("no foreground", wrong "background = #ffffff", "there's no foreground")
same("an accent is missing", (wrong(SHORT:gsub("you[^\n]+\n", ""))), "there's no you, and no palette colour 3 for it")
same("not a colour", wrong(SHORT .. "card = teal"), "line 9: teal isn't a colour such as #1a1b26")

-- Any palette is readable: black, white, and what lies between
local PAIRS = { { "faint", "ground", 3 }, { "faint", "card", 3 }, { "card", "cursor", 4.5 }, { "text", "code", 4.5 } }
for _, name in ipairs { "bright", "text", "soft", "you", "link", "work", "done", "bad" } do
  PAIRS[#PAIRS + 1], PAIRS[#PAIRS + 2] = { name, "ground", 4.5 }, { name, "card", 4.5 }
end
for _, name in ipairs { "folder", "host" } do
  PAIRS[#PAIRS + 1], PAIRS[#PAIRS + 2] = { name, name .. "_card", 4.5 }, { "you", name .. "_card", 4.5 }
end
for _, ground in ipairs { "#000000", "#333333", "#666666", "#767676", "#ea3323", "#999999", "#cccccc", "#ffffff" } do
  local grey = { background = ground, foreground = ground }
  for i = 1, 6 do
    grey[i] = ground
  end
  set = ghostty.colors(grey)
  for _, pair in ipairs(PAIRS) do
    local got = color.contrast(set[pair[1]], set[pair[2]])
    local what = ("%s on %s is readable on %s"):format(pair[1], pair[2], ground)
    same(what, got >= pair[3] and "yes" or ("%.2f of %.1f"):format(got, pair[3]), "yes")
  end
end

-- Your own folder
local FILES = { ["Rose Pine Moon"] = FILE, ["mine.conf"] = SHORT, ["Broken"] = "background = red", ["nord"] = SHORT }
local asked
rex.fs.list = function(folder)
  asked = folder
  local out = { { name = ".DS_Store", kind = "file" }, { name = "old", kind = "directory" } }
  for name in pairs(FILES) do
    out[#out + 1] = { name = name, kind = "file" }
  end
  return out
end
rex.fs.read = function(path) return FILES[path:match("[^/]+$")] end
theme.read_yours()
for _, name in ipairs { "Rose Pine Moon", "rose-pine-moon", "rose_pine_moon" } do
  same(name .. " is found", theme.resolve({ theme = name }).you, "#f6c177")
end
same("in the config's folder", asked:match("/rex/wip%-themes$"), "/rex/wip-themes")
same("the ending is left out", theme.resolve({ theme = "mine" }).work, "#66aaff")
same("yours wins over ours", theme.resolve({ theme = "nord" }).work, "#66aaff")
local colors, problem = theme.resolve { theme = "broken" }
same(
  "a mistake is named",
  problem,
  'The theme "broken" has a mistake: line 1: red isn\'t a colour such as #1a1b26, so this is nord.'
)
same("a file named nord doesn't break the way back", colors.you ~= nil, true)
FILES.nord = "nothing"
theme.read_yours()
same("not even a broken one", pcall(theme.resolve, {}), true)
FILES.nord = nil
theme.read_yours()

local groups = {}
for _, item in ipairs(theme.all()) do
  groups[#groups + 1] = item.name .. (item.problem and "!" or "") .. ":" .. item.group
end
same("yours come first", table.concat(groups, " ", 1, 3), "broken!:Yours mine:Yours rose-pine-moon:Yours")
same("then those with both sides", groups[4], "nord:Light and dark")

-- The picker
local config = require("wip.config")
local style = require("wip.style")
local picker = require("wip.picker")
local shared = config.shared
local self = { rows = {}, all = {}, visible = 10 }
local function press(...)
  for _, key in ipairs { ... } do
    picker.press(self, { key = key, text = #key == 1 and key or key == "space" and " " or nil })
  end
end
picker.open(self)
same("it starts at what's in use", self.picking.found[self.picking.at], picker.FROM_SETTINGS)
local list, read = rex.fs.list, rex.fs.read
rex.fs.list = function() error("draw cannot use the disk") end
rex.fs.read = rex.fs.list
same("the settings aren't counted as a theme", picker.count(self), #self.picking.found - 1 .. " themes")
press("down", "down")
style.use(picker.shown(self))
same("drawing it reads no files", style.colors().work, "#66aaff")
rex.fs.list, rex.fs.read = list, read
same("moving previews", picker.shown(self), "mine")
press("up")
same("one with a mistake isn't drawn", picker.shown(self), nil)
press("enter")
same("or kept", self.typing == "theme" and shared.theme == nil and shared.note:find("mistake", 1, true) ~= nil, true)
press("g", "r", "u", "v", "l")
same("typing finds", #self.picking.found, 0)
press("backspace", "b", "o", "x", "-", "l")
same("among the names", picker.shown(self), "gruvbox-light")
press("esc")
same("esc keeps nothing", shared.theme == nil and picker.shown(self) == nil and self.typing == nil, true)
picker.open(self)
press("n", "i", "g", "h", "t", "space", "o", "k", "y", "enter")
same("enter keeps", shared.theme, "tokyo-night")
same("and closes", self.typing, nil)
style.use(picker.shown(self))
same("it's drawn", style.colors().you, "#e0af68")
same("with its own background", style.colors().ground, "#1a1b26")
picker.open(self)
same("it opens there again", self.picking.found[self.picking.at].name, "tokyo-night")
press("home", "enter")
same("the settings are a choice too", shared.theme, nil)
style.use("no-such-theme")
same("a picked theme that's gone leaves it to the settings", style.colors().you.dark, "#ebcb8b")

-- What's remembered
local memory = require("wip.memory")
local saved
rex.json.encode = function(value) return value end
rex.exec = function(argv, options)
  if argv[1] == "/bin/cat" then return { ok = true, stdout = saved } end
  saved = options.stdin
  return { ok = true }
end
local decode = rex.json.decode
rex.json.decode = function(value) return value end
shared.theme = "tokyo-night"
memory.remember()
same("the pick is saved", saved.theme and saved.theme.name, "tokyo-night")
shared.theme = nil
memory.recall()
same("and comes back", shared.theme, "tokyo-night")
shared.theme, config.settings.theme = nil, "gruvbox-dark"
memory.recall()
same("until the setting changes", shared.theme, nil)
config.settings.theme = nil
saved = { seen = { none = 0 }, compact = false, cpu_seconds = 5 }
same("a file from before loads", pcall(memory.recall), true)
rex.json.decode, rex.exec, rex.fs.list, rex.fs.read, shared.note = decode, nil, nil, nil, nil
