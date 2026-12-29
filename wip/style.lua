-- Colours: amber is you, blue is work going on, grey can wait.
local config = require("wip.config")

local theme = require("wip.theme")

-- The setting as text, to notice when it changes. A pair counts by both its names.
local function configured()
  local set = config.settings.theme
  if type(set) == "table" then return ("%s / %s"):format(tostring(set.light), tostring(set.dark)) end
  return set and tostring(set) or ""
end

-- What a word inside a sentence adds to the look of the sentence.
local function kinds_of(colors)
  return {
    bold = { fg = colors.bright, bold = true },
    link = { fg = colors.link },
    code = { fg = colors.text, bg = colors.code },
    folder = { fg = colors.folder, bg = colors.folder_card },
    host = { fg = colors.host, bg = colors.host_card },
    rule = { fg = colors.rule },
    hit = { fg = colors.you, underline = true },
  }
end

-- The colours in use, and the styles made of them. A theme picked in the dashboard comes with its
-- own background, since Rex's may be the wrong one for it.
local made = {}
local function make(picked)
  local settings = config.settings
  if picked then settings = { theme = picked, theme_background = true, colors = settings.colors } end
  local colors, problem = theme.resolve(settings)
  return { colors = colors, problem = problem, kinds = kinds_of(colors), styles = {} }
end

local using
-- Draws with this theme from now on, or with the one from the settings.
local function use(picked)
  local id = picked or ""
  if not made[id] then made[id] = make(picked) end
  -- A picked theme whose file is gone leaves it to the settings.
  using = picked and made[id].problem and made[""] or made[id]
end
-- Reads the theme files again, such as when the picker opens.
local function read_again()
  theme.read_yours()
  made = { [""] = made[""] }
end
use(nil)
local problem = using.problem

-- look("soft"), look("you", "bold"), and so on, on the card or not.
local function look(color, kind, on, extra)
  local styles, COLORS = using.styles, using.colors
  local id = table.concat({ color, kind or "", on and "on" or "", extra or "" }, "|")
  if not styles[id] then
    local fields = { fg = COLORS[color] or color, bg = on and COLORS.card or COLORS.ground }
    for _, more in ipairs { kind or "", extra or "" } do
      for k, v in pairs(using.kinds[more] or {}) do
        -- A bold word keeps the colour of a coloured line.
        if
          not (
            more == "bold"
            and k == "fg"
            and (color == "you" or color == "work" or color == "done" or color == "faint")
          )
        then
          fields[k] = v
        end
      end
    end
    styles[id] = rex.tui.style(fields)
  end
  return styles[id]
end

-- Another theme's colours, for its sample in the picker.
local samples = {}
local function sample(fg, bg)
  local id = tostring(fg) .. "|" .. tostring(bg)
  samples[id] = samples[id] or rex.tui.style { fg = fg, bg = bg }
  return samples[id]
end

-- The character under the cursor.
local function cursor(cell)
  using.cursor = using.cursor or rex.tui.style { fg = using.colors.card, bg = using.colors.cursor }
  return using.cursor(cell)
end

-- A sentence as styled pieces, with the words of the filter picked out.
local function dress(words, color, on, filter)
  local out = {}
  for _, w in ipairs(words) do
    local lower, spans = w.text:lower(), {}
    if filter and #lower == #w.text then
      for word in filter:lower():gmatch("%S+") do
        local a, b = lower:find(word, 1, true)
        while a do
          spans[#spans + 1] = { a, b }
          a, b = lower:find(word, b + 1, true)
        end
      end
      table.sort(spans, function(a, b) return a[1] < b[1] end)
    end
    local at = 1
    for _, span in ipairs(spans) do
      if span[2] >= at then
        local a = math.max(at, span[1])
        if a > at then out[#out + 1] = look(color, w.kind, on)(w.text:sub(at, a - 1)) end
        out[#out + 1], at = look(color, w.kind, on, "hit")(w.text:sub(a, span[2])), span[2] + 1
      end
    end
    if at <= #w.text then out[#out + 1] = look(color, w.kind, on)(w.text:sub(at)) end
  end
  return out
end

return {
  colors = function() return using.colors end,
  configured = configured,
  problem = problem,
  use = use,
  read_again = read_again,
  look = look,
  sample = sample,
  cursor = cursor,
  dress = dress,
}
