-- The details on the right: one agent in full, with the reply box.
local config = require("wip.config")
local text = require("wip.text")
local message = require("wip.message")
local style = require("wip.style")
local agents = require("wip.agents")
local editor = require("wip.editor")
local page = require("wip.page")

local shared = config.shared
local CHAR, flow, fit, age = text.CHAR, text.flow, text.fit, text.age
local message_lines = message.message_lines
local look, dress = style.look, style.dress
local name_of, tab_of, neighbours, state_of, can_type, can_choose =
  agents.name_of, agents.tab_of, agents.neighbours, agents.state_of, agents.can_type, agents.can_choose
local rows_of = editor.rows_of
local put, put_right, tags_of = page.put, page.put_right, page.tags_of

-- A prompt's question and choices as the lines of the box: { text, colour, x }.
local function choice_lines(choice, width)
  local out = {}
  local function add(text, color, x)
    for _, line in ipairs(rex.text.wrap(text, math.max(4, width - 3 - x))) do
      out[#out + 1] = { line, color, x }
    end
  end
  add(choice.question, "bright", 3)
  for _, option in ipairs(choice.options) do
    out[#out + 1] = { tostring(option.n), option.own and "faint" or "you", 3, number = true }
    add(option.label .. (option.own and " (in its tab)" or ""), option.own and "faint" or "text", 6)
    for _, line in ipairs(option.more) do
      add(line, "faint", 6)
    end
  end
  -- A number stands on the same line as its label.
  local rows, y = {}, 0
  for _, line in ipairs(out) do
    if not (rows[y] and rows[y].number and not line.number) then
      y = y + 1
      rows[y] = { number = line.number }
    else
      rows[y].number = nil
    end
    table.insert(rows[y], line)
  end
  return rows
end

-- The selected agent in full: what it's about, the last thing it said,
-- ending in what it asks, and your reply right below. The message gets the room
-- that's left, so the reply box stays in view, unless self.full. While you choose and
-- there's no room for everything, it's just the prompt (bare).
local function detail_page(self, row, width, height, bare)
  local page, now = { lines = {}, height = 0 }, rex.time.now()
  local name, state = name_of(self.all, row), state_of(row, now)

  local tags, used = tags_of(row, math.max(0, width - math.min(rex.text.width(name), 30) - rex.text.width(state) - 2))
  name = fit(name, width - rex.text.width(state) - 1 - used)
  put(page, 1, 1, { look("bright", "bold")(name) })
  put(page, 1, 1 + rex.text.width(name), tags)
  put_right(page, 1, width, state, look(row.group == "needs" and "you" or "faint"))
  local place, beside = tab_of(row), neighbours(row)
  if row.folder then place = place .. " · folder " .. row.folder end
  if row.branch then place = place .. " · branch " .. row.branch end
  if beside ~= "" then place = place .. "   " .. beside end
  put(page, 2, 1, dress({ { text = fit(place, width) } }, "faint", false, self.filter))
  local y = 4
  local function say(text, color, limit)
    for _, words in ipairs((flow(text, width, limit))) do
      put(page, y, 1, dress(words, color, false, self.filter))
      y = y + 1
    end
  end
  -- A line between the parts. With room to spare it has an empty line on both sides.
  local gap = height >= 40 and 3 or 1
  local function divide()
    put(page, y + (gap - 1) / 2, 1, { look("rule")(("─"):rep(width)) })
    y = y + gap
  end
  if row.other then
    say(row.title, "text", 3)
    y = y + 1
    say("There's no agent in this tab.", "faint", 2)
    return page
  end
  if not bare then
    local known = row.about ~= ""
    say(known and row.about or "No summary for this one.", known and "text" or "faint", 5)
  end

  for n = 1, bare and 0 or math.min(3, #row.background) do
    say("Running: " .. row.background[n], "faint", 1)
  end

  -- What it asks, or what it's doing.
  local label, text
  if row.doing or row.state == "working" then
    label, text = "Now", row.doing or row.msg ~= "" and row.msg or "Working"
  elseif row.stuck then
    label, text = "Needs you", row.needs
  elseif row.question then
    label, text = "Asks", row.question
  elseif row.ask and not row.outdated then
    label, text = "Next", row.ask
  end
  local asks = label and flow(text, width, 8) or {}
  local typing = self.typing == "reply" and self.replying == row.key
  local choosing = self.typing == "choice" and self.replying == row.key
  local choice = choosing and self.choosing.choice or can_choose(row) and row.choice or nil
  local field_rows, cy, cx = { "" }, 1, 1
  if choice then
    label, field_rows = "Needs you", choice_lines(choice, width)
    -- Word for word, as code: marks that mean bold elsewhere are part of a command.
    asks = message_lines({ { code = choice.what } }, width)
    local limit = math.max(4, math.floor(height * 0.4))
    if #asks > limit and not choosing then
      local missing = #asks - limit + 1
      for n = #asks, limit, -1 do
        asks[n] = nil
      end
      asks[limit] = { { text = "… " .. missing .. " more lines, r shows them", kind = "link" } }
    end
  end
  if typing then
    field_rows, cy, cx = rows_of(self.field, width - 5)
  end

  if row.said and #row.said > 0 and not bare then
    divide()
    put(page, y, 1, { look("you", "bold")("Its last message") })
    local at = row.said_at
    if at and at > 0 then
      put_right(page, y, width, now - at < 60 and "just now" or age(now - at) .. " ago", look("faint"))
    end
    y = y + 1
    local all = message_lines(row.said, width)
    local below = (label and #asks + 1 + gap or 0)
      + 1
      + #field_rows
      + 2
      + ((typing or choosing) and self.next_up and 1 or 0)
    local limit = self.full == row.key and #all or math.max(3, height - below - y + 1)
    if #all > limit then
      while limit > 2 and #all[limit - 1] == 0 do
        limit = limit - 1
      end
      self.more = row.key
      local missing = #all - limit + 1
      for n = #all, limit, -1 do
        all[n] = nil
      end
      all[limit] = { { text = "… " .. missing .. " more lines", kind = "link" } }
      page.more_y = y + limit - 1
    end
    for _, words in ipairs(all) do
      put(page, y, 1, dress(words, "soft", false, self.filter))
      y = y + 1
    end
  end
  if label then
    divide()
    put(page, y, 1, { look("you", "bold")(label) })
    y = y + 1
    for _, words in ipairs(asks) do
      put(page, y, 1, dress(words, "bright", false, self.filter))
      y = y + 1
    end
  end

  -- Your reply. While you type, the box has an amber edge and grows with the text.
  y = y + 1
  page.box = { y = y, h = #field_rows + 2 }
  local active = typing or choosing
  for n = 0, page.box.h - 1 do
    put(
      page,
      y + n,
      1,
      { look(active and "you" or "text", nil, true)((active and "▎" or " ") .. (" "):rep(width - 1)) }
    )
  end
  if typing then
    for n, line in ipairs(field_rows) do
      put(page, y + n, 3, { look("bright", nil, true)(line) })
    end
    local at, cell = 1, " "
    for c in field_rows[cy]:gmatch(CHAR) do
      if at == cx then cell = c end
      at = at + rex.text.width(c)
    end
    put(page, y + cy, 2 + cx, { style.cursor(cell) })
  elseif choice then
    for n, pieces in ipairs(field_rows) do
      for _, piece in ipairs(pieces) do
        put(page, y + n, piece[3], { look(piece[2], piece.number and "bold" or nil, true)(piece[1]) })
      end
    end
    if not choosing then put(page, y + 1, width - 2, { look("soft", "bold", true)("r") }) end
  elseif can_type(row) then
    local kept = shared.drafts[row.id]
    local hint = fit(kept and "Draft: " .. kept or "Reply to " .. name, width - 12)
    put(page, y + 1, 3, { look(kept and "soft" or "faint", nil, true)(hint) })
    put(page, y + 1, width - 2, { look("soft", "bold", true)("r") })
  else
    local why = row.stuck and "It wants a choice, not text. Answer it in its tab."
      or "Reply in its tab: it may not be at its prompt."
    put(page, y + 1, 3, { look("text", nil, true)(fit(why, width - 11)) })
    put(page, y + 1, width - 6, { look("soft", "bold", true)("enter") })
  end
  y = y + page.box.h
  if active and self.next_up then
    put(
      page,
      y,
      3,
      dress(
        (flow("Next: " .. name_of(self.all, self.next_up) .. ". " .. self.next_up.needs, width - 2, 1))[1] or {},
        "faint"
      )
    )
  end
  if choosing and not bare and page.height > height then return detail_page(self, row, width, height, true) end
  return page
end

return {
  detail_page = detail_page,
}
