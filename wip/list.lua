-- The list on the left: every agent, sorted by what needs you.
local config = require("wip.config")
local text = require("wip.text")
local style = require("wip.style")
local agents = require("wip.agents")
local page = require("wip.page")

local shared, MACHINES = config.shared, config.MACHINES
local first_sentence, flow, fit, age, long_age = text.first_sentence, text.flow, text.fit, text.age, text.long_age
local COLORS, look, dress = style.COLORS, style.look, style.dress
local name_of = agents.name_of
local put, put_right, tags_of = page.put, page.put_right, page.tags_of

local HEADINGS = { needs = { "Needs you", "you" }, working = { "Working", "work" }, quiet = { "Quiet", "faint" } }

local function when(row, now)
  if row.group == "working" and row.prompted > 0 then return age(now - row.prompted) end
  return row.updated > 0 and age(now - row.updated) or ""
end

-- A row's three lines: the question or summary, and in the lines it leaves, what
-- helps to place it. A question may take a fourth line, so its end isn't lost.
local ROW_LINES = 3
local function brief(row, width)
  local needs = row.group == "needs"
  local text = needs and row.needs or row.doing or row.about
  local lines = flow(text, width, needs and ROW_LINES + 1 or ROW_LINES)
  if #lines >= ROW_LINES then return lines, {} end
  local more
  if needs or row.doing then
    more = row.about
  elseif row.group == "quiet" and row.spoke then
    more = "It said: " .. row.spoke
  elseif row.prompt and row.prompt ~= row.about then
    more = "You said: " .. row.prompt
  end
  if not more or more == "" or more == text then return lines, {} end
  return lines, (flow(more, width, ROW_LINES - #lines))
end

-- A working agent's dot breathes: from full colour to dim and back in 2.4 seconds.
local BREATH, SHADES = 2.4, {}
for i = 0, 6 do
  local mixed = "#"
  for at = 2, 6, 2 do
    local full, dim = tonumber(COLORS.work:sub(at, at + 1), 16), tonumber(COLORS.rule:sub(at, at + 1), 16)
    mixed = mixed .. ("%02x"):format(math.floor(dim + (full - dim) * i / 6 + 0.5))
  end
  SHADES[i] = mixed
end
local function breath(now)
  return SHADES[math.floor((0.5 + 0.5 * math.cos(now % BREATH / BREATH * 2 * math.pi)) * 6 + 0.5)]
end

-- The list. In full, an agent has its name and machine on one line, and below them
-- what it asks or a summary. Compact gives everything one line.
local function list_page(self, width, compact)
  local page, now, filter = { lines = {}, height = 0, places = {} }, rex.time.now(), self.filter
  local right = width - 2
  local name_width = 6
  for _, row in ipairs(self.all) do -- all, so columns stay put while a filter is typed
    if compact or row.other then name_width = math.max(name_width, rex.text.width(name_of(self.all, row))) end
  end
  name_width = math.min(name_width, math.max(12, math.floor(width * 0.3)))
  local y, group, was_block = 1, nil, false
  for i, row in ipairs(self.rows) do
    local on, from = row.key == self.selected, y
    local block = not compact and not row.other
    if row.group ~= group then
      if group then y = y + 1 end
      from, group = y, row.group
      put(page, y, 3, { look(HEADINGS[group][2], "bold")(HEADINGS[group][1]) })
      y = y + (compact and 1 or 2)
    elseif block or was_block then
      y = y + 1
    end
    was_block = block
    local first, name, time = y, name_of(self.all, row), when(row, now)
    local needs, working = group == "needs", group == "working"
    local pulse = (shared.pulse[row.id] or 0) > now and math.floor(self.beat / 2) % 2 == 0
    local mark = pulse and "bright" or needs and "you" or working and breath(now) or row.new and "done" or "faint"
    put(page, y, 3, { look(mark, nil, on)((needs or working or row.new) and "●" or "○") })
    put_right(page, y, right, time, look("faint", nil, on))
    local room = right - 5 - 5 -- between the name's start and the time
    local color = (needs or working or row.new or on) and "bright" or "soft"
    local quiet = (needs or working) and "soft" or row.new and "text" or "faint"
    local text = needs and row.needs or row.other and row.title or row.doing or row.about
    if block then
      local tags, used = tags_of(row, math.max(0, room - math.min(rex.text.width(name), 24)), on, filter, true)
      name = fit(name, room - used)
      put(page, y, 6, dress({ { text = name, kind = "bold" } }, color, on, filter))
      put(page, y, 6 + rex.text.width(name), tags)
      local lines, more = brief(row, right - 5)
      for _, words in ipairs(lines) do
        y = y + 1
        put(page, y, 6, dress(words, on and "text" or quiet, on, filter))
      end
      for _, words in ipairs(more) do
        y = y + 1
        put(page, y, 6, dress(words, on and "soft" or "faint", on, filter))
      end
    else
      put(
        page,
        y,
        6,
        dress({ { text = fit(name, name_width), kind = (on or needs) and "bold" or nil } }, color, on, filter)
      )
      if not needs and not row.other then text = first_sentence(text) end
      local line = flow(text, room - name_width - 2, 1)[1]
      if line then put(page, y, 6 + name_width + 2, dress(line, on and "text" or quiet, on, filter)) end
    end
    page.places[i] = { row = row, y = first, h = y - first + 1, from = from }
    if on then page.card = { from = first, to = y } end
    y = y + 1
  end
  -- With free lines on both sides, the card gets half a line of padding.
  if page.card then
    local free = not page.lines[page.card.from - 1] and not page.lines[page.card.to + 1]
    page.card.above, page.card.below = free, free
  end
  -- A machine that can't be read says why.
  for _, machine in ipairs(MACHINES) do
    if machine.problem and not filter then
      local seen = machine.seen_at and ", last seen " .. long_age(now - machine.seen_at) .. " ago" or ""
      y = y + 1
      for _, words in ipairs((flow(machine.name .. " can't be read" .. seen .. ": " .. machine.problem, right - 2, 3))) do
        put(page, y, 3, dress(words, "bad"))
        y = y + 1
      end
    end
  end
  return page
end

return {
  list_page = list_page,
}
