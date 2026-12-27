-- Colours: amber is you, blue is work going on, grey can wait.
local config = require("wip.config")

local theme = require("wip.theme")

local COLORS, problem = theme.resolve(config.settings)

-- What a word inside a sentence adds to the look of the sentence.
local KINDS = {
  bold = { fg = COLORS.bright, bold = true },
  link = { fg = COLORS.link },
  code = { fg = COLORS.text, bg = COLORS.code },
  folder = { fg = COLORS.folder, bg = COLORS.folder_card },
  host = { fg = COLORS.host, bg = COLORS.host_card },
  rule = { fg = COLORS.rule },
  hit = { fg = COLORS.you, underline = true },
}

-- look("soft"), look("you", "bold"), and so on, on the card or not.
local styles = {}
local function look(color, kind, on, extra)
  local id = table.concat({ color, kind or "", on and "on" or "", extra or "" }, "|")
  if not styles[id] then
    local fields = { fg = COLORS[color] or color, bg = on and COLORS.card or COLORS.ground }
    for _, more in ipairs { kind or "", extra or "" } do
      for k, v in pairs(KINDS[more] or {}) do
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

-- The character under the cursor.
local cursor = rex.tui.style { fg = COLORS.card, bg = COLORS.cursor }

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
  COLORS = COLORS,
  problem = problem,
  look = look,
  cursor = cursor,
  dress = dress,
}
