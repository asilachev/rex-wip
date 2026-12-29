-- What keys and clicks do: selecting, filtering, replying and going places.
local config = require("wip.config")
local text = require("wip.text")
local agents = require("wip.agents")
local cpu = require("wip.cpu")
local editor = require("wip.editor")
local prompt = require("wip.prompt")
local closing = require("wip.closing")
local picker = require("wip.picker")

local shared, MACHINES = config.shared, config.MACHINES
local clean, plain = text.clean, text.plain
local name_of, can_type, can_choose = agents.name_of, agents.can_type, agents.can_choose
local set_every = cpu.set_every
local edit = editor.edit

local function current(self)
  for i, row in ipairs(self.rows) do
    if row.key == self.selected then return row, i end
  end
end

-- Keeps the agents that contain every word of the filter, and a selection among them.
local function apply_filter(self)
  self.rows = self.all
  if self.filter then
    self.rows = {}
    for _, row in ipairs(self.all) do
      local text = plain(table.concat({
        name_of(self.all, row),
        row.title,
        row.folder or "",
        row.branch or "",
        row.needs or "",
        row.about or "",
        row.summary or "",
        row.doing or "",
        row.prompt or "",
        row.spoke or "",
        row.machine.name,
        row.session or "",
      }, " ")):lower()
      local match = true
      for word in self.filter:lower():gmatch("%S+") do
        match = match and text:find(word, 1, true)
      end
      -- The agent you're writing to stays, whatever happens to it.
      if match or row.key == self.replying then self.rows[#self.rows + 1] = row end
    end
  end
  if not current(self) then
    -- With nothing chosen, start at the top: what needs you, or the longest at work.
    local first = self.rows[1]
    if first and first.group == "working" and not self.filter then
      for _, row in ipairs(self.rows) do
        if
          row.group == "working"
          and row.prompted > 0
          and row.prompted < (first.prompted > 0 and first.prompted or math.huge)
        then
          first = row
        end
      end
    end
    self.selected, self.reading = first and first.key, self.reading and self.typing ~= nil
  end
end

local function stop_typing(self)
  if self.typing == "reply" and self.reply_id then
    local text = clean(self.field.text)
    shared.drafts[self.reply_id] = text ~= "" and text or nil
  end
  self.typing, self.field, self.replying, self.reply_id, self.next_up = nil, nil, nil, nil, nil
  self.choosing, self.closing, self.picking = nil, nil, nil
end

-- The agent you're choosing for, while it shows the prompt you started from. That
-- prompt stays on screen until then, so a new one can't slip in under your finger.
local function still_asks(self)
  for _, row in ipairs(self.all) do
    if row.key == self.replying then
      return can_choose(row) and prompt.same(row.choice, self.choosing.choice) and row or nil
    end
  end
end

-- The row whose tab you're asked about, while it may be closed and nothing in it changed.
local function still_quiet(self)
  for _, row in ipairs(self.all) do
    if row.key == self.closing.key then
      return not closing.refusal(self.all, row) and row.look.mark == self.closing.mark and row or nil
    end
  end
end

local function sync(self)
  shared.wanted = rex.time.now()
  -- The pop-over leaves once its jump has worked.
  if self.going and self.going.done then
    local ok = self.going.ok
    self.going = nil
    if ok and self.options.float then return self:close() end
  end
  if self.version == shared.version then return end
  self.version, self.all = shared.version, shared.rows
  -- Machines answer one by one. Until they all have, start at the top again,
  -- unless you've already pressed or clicked something.
  -- A tab without an agent isn't kept either: after a restart agents come later.
  local chosen = current(self)
  if not self.touched and (not self.settled or chosen and chosen.other) then self.selected = nil end
  self.settled = shared.loaded
  for _, machine in ipairs(MACHINES) do
    self.settled = self.settled and (machine.seen_at or machine.problem) ~= nil
  end
  apply_filter(self)
  if self.typing == "choice" and not still_asks(self) then
    stop_typing(self)
    shared.say("Its prompt is gone or has changed, so nothing was sent.")
  elseif self.typing == "close" and not still_quiet(self) then
    stop_typing(self)
    shared.say("Something changed in that tab, so it stays open.")
  end
  self:redraw()
end

local function select(self, i)
  local row = self.rows[math.max(1, math.min(#self.rows, i))]
  self.scrolled = false -- keys bring the selection back into view
  if not row or row.key == self.selected then return end
  self.selected, self.full, self.down = row.key, nil, 0
  if row.new then -- looked at
    shared.seen[row.id], row.new = row.updated, false
  end
end

local function move(by)
  return function(self)
    local _, i = current(self)
    select(self, (i or 1) + by)
  end
end

-- The next agent after this one that needs you, going round. usable narrows it.
local function next_needing(self, row, usable)
  local list, at = {}, 0
  for _, other in ipairs(self.rows) do
    if other.group == "needs" then list[#list + 1] = other end
    if other == row then at = #list end
  end
  for step = 1, #list do
    local other = list[(at + step - 1) % #list + 1]
    if other.key ~= row.key and (not usable or usable(other)) then return other end
  end
end

local function show(self, row)
  for i, other in ipairs(self.rows) do
    if other.key == row.key then select(self, i) end
  end
end

local function jump(self)
  local row = current(self)
  if not row then return end
  self.going = {
    session_id = row.session_id,
    block_id = row.block_id,
    window_id = row.tab and row.tab.window_id,
    from = self.id,
    machine = row.machine,
  }
  shared.jump = self.going
end

local function can_answer(row) return can_type(row) or can_choose(row) end

-- Starts choosing: from here on a digit sends that choice.
local function choose(self, row)
  self.typing, self.replying = "choice", row.key
  -- read: how far down its page has been on screen
  self.choosing = { choice = row.choice, read = 0 }
  self.full, self.down, self.reading = nil, 0, not self.wide
  self.next_up = next_needing(self, row, can_answer)
end

local function reply(self)
  local row = current(self)
  if not row then return end
  if row.other then return shared.say("There's no agent in this tab.") end
  if can_choose(row) then return choose(self, row) end
  if row.silent and not row.stuck then
    return shared.say("This one doesn't tell Rex when it's at its prompt. Press enter to reply in its tab.")
  end
  if row.stuck then return shared.say("This one wants a choice, not text. Press enter to answer it in its tab.") end
  self.typing, self.replying, self.reply_id = "reply", row.key, row.id
  self.field, self.full, self.down = editor.editor(shared.drafts[row.id]), nil, 0
  self.reading = not self.wide
  self.next_up = next_needing(self, row, can_type)
end

-- On to the next question that takes an answer. Without one, typing stops. A prompt
-- with choices is only shown: a digit pressed twice must not answer it unread.
local function answer_next(self, row)
  local after = next_needing(self, row, self.typing == "choice" and can_answer or can_type)
  stop_typing(self)
  if after then
    show(self, after)
    if can_type(after) then reply(self) end
    return
  end
  local stuck = next_needing(self, row)
  if stuck then show(self, stuck) end
end

local function send(self)
  local text, row = clean(self.field.text), nil
  if text == "" then return end
  for _, other in ipairs(self.all) do
    if other.key == self.replying then row = other end
  end
  if not row then
    stop_typing(self)
    return shared.say("Not sent: that agent is no longer running.")
  end
  self.field = editor.editor("")
  shared.outbox[#shared.outbox + 1] = { row = row, text = text }
  answer_next(self, row)
  shared.drafts[row.id] = nil
  shared.answered[row.id] = { text = text, at = rex.time.now(), mark = row.updated }
  shared.refresh()
  sync(self)
end

local function pick(self, n)
  sync(self) -- what's known by now counts, not what was drawn last
  local choosing = self.choosing
  if not choosing then return end
  local option = choosing.choice.options[n]
  if not option then return end
  if not choosing.seen then return shared.say("There's more to read first: press down.") end
  if option.own then return shared.say("That one takes your own words. Press enter to answer it in its tab.") end
  local row = still_asks(self)
  if not row then return stop_typing(self) end
  shared.outbox[#shared.outbox + 1] = { row = row, choice = choosing.choice, n = n }
  answer_next(self, row)
  shared.answered[row.id] = { text = option.label, chose = true, at = rex.time.now(), mark = row.updated }
  shared.refresh()
  sync(self)
end

local function skip(self)
  local row = current(self)
  if row then answer_next(self, row) end
end

-- Asks before closing a quiet tab. Only y right after it closes the tab.
local function ask_to_close(self)
  local row = current(self)
  if not row then return end
  local refusal = closing.refusal(self.all, row)
  if refusal then return shared.say(refusal) end
  -- shown: the question has been on screen
  self.closing = { key = row.key, mark = row.look.mark, question = closing.question(self.all, row), shown = false }
  self.typing, self.replying = "close", row.key
end

local function close(self)
  sync(self)
  local row = self.closing and self.closing.shown and still_quiet(self)
  local mark = row and self.closing.mark
  stop_typing(self)
  if not row then return end
  -- The selection goes to the next tab that's left, so several can be closed in a row.
  local _, at = current(self)
  for _, step in ipairs { 1, -1 } do
    local i = at and at + step
    while i and self.rows[i] do
      local other = self.rows[i]
      if other.group == "quiet" and not (other.tab and other.tab.window_id == row.tab.window_id) then
        select(self, i)
        at, i = nil, nil
      else
        i = i + step
      end
    end
  end
  shared.outbox[#shared.outbox + 1] = { row = row, close = mark }
end

-- "/" starts the filter. The list follows each letter, and moving in the list
-- ends the typing but keeps the filter, so the single-key commands work on it.
local function start_filter(self)
  if self.typing then return end
  self.reading, self.full = false, nil
  self.typing, self.field = "filter", editor.editor(self.filter)
end

local function typed(self)
  local text = clean(self.field.text)
  self.filter, self.scrolled, self.selected, self.reading = text ~= "" and text or nil, false, nil, false
  self.full, self.down = nil, 0
  apply_filter(self)
end

local function clear_filter(self)
  self.filter, self.scrolled = nil, false
  if self.typing == "filter" then
    self.typing, self.field = nil, nil
  end
  apply_filter(self)
end

-- About a screenful of the list at a time.
local function page_by(direction)
  return function(self)
    local _, at = current(self)
    local places = self.places or {}
    if not at or not places[at] then return end
    local i, goal = at, places[at].y + direction * (self.visible or 20)
    while places[i + direction] and (places[i + direction].y - goal) * direction <= 0 do
      i = i + direction
    end
    select(self, i == at and at + direction or i)
  end
end

local function next_group(self)
  local row, at = current(self)
  if not row then return end
  for step = 1, #self.rows do
    local i = (at + step - 1) % #self.rows + 1
    local before = self.rows[i - 1]
    if self.rows[i].group ~= row.group and (not before or before.group ~= self.rows[i].group) then
      return select(self, i)
    end
  end
end

-- → opens an agent where there's no room for both, then shows all of a long
-- message and moves down it. ← goes back the same way.
local function further(self)
  local row = current(self)
  if not row then return end
  if not self.wide and not self.reading then
    self.reading = true
  elseif self.full == row.key then
    self.down = math.min(self.down_max or 0, self.down + math.max(3, math.floor((self.visible or 20) / 2)))
  elseif self.more == row.key then
    self.full, self.down = row.key, 0
  end
end

local function back(self)
  if self.full and self.down > 0 then
    self.down = math.max(0, self.down - math.max(3, math.floor((self.visible or 20) / 2)))
  elseif self.full then
    self.full = nil
  elseif self.reading then
    self.reading = false
  end
end

local function escape(self)
  if self.full then
    self.full, self.down = nil, 0
  elseif self.reading and not self.wide then
    self.reading = false
  elseif self.filter or self.typing == "filter" then
    clear_filter(self)
  elseif self.options.float then
    self:close()
  end
end

local function toggle_compact(self)
  shared.compact, self.scrolled = not shared.compact, false
end

-- Reads CPU use less or more often: by a second up to 10, then by 5.
local function rate(direction)
  return function()
    local now = shared.every
    local step = (now > 10 or now == 10 and direction > 0) and 5 or 1
    local new = math.max(1, math.min(60, now + direction * step))
    if new ~= now then set_every(new) end
    shared.say("CPU use is read every " .. (new == 1 and "second" or new .. " seconds") .. ".")
  end
end

local KEYS = {
  ["+"] = rate(1),
  ["="] = rate(1),
  ["-"] = rate(-1),
  down = move(1),
  up = move(-1),
  home = function(self) select(self, 1) end,
  ["end"] = function(self) select(self, #self.rows) end,
  right = further,
  left = back,
  pagedown = page_by(1),
  pageup = page_by(-1),
  tab = next_group,
  enter = jump,
  ["/"] = start_filter,
  r = reply,
  c = toggle_compact,
  x = ask_to_close,
  j = move(1),
  k = move(-1),
  t = function(self)
    if not self.options.float then return end
    self.going = { from = self.id, tab = true, machine = MACHINES[1] }
    shared.jump = self.going
  end,
  g = function() shared.look_again() end,
  T = picker.open,
  ["shift+t"] = picker.open,
  esc = escape,
  escape = escape,
}
for n = 1, 9 do
  -- With several agents in one tab, pressing its number again goes to the next.
  -- The pop-over closes after each jump, so the plugin remembers, not the block.
  KEYS[tostring(n)] = function(self)
    -- Every machine counts its tabs from 1, so this means the selected one's.
    local first, after, passed
    local here = current(self)
    for i, row in ipairs(self.rows) do
      if row.tab and row.tab.number == n and here and row.machine == here.machine then
        first = first or i
        if passed and not after then after = i end
        if row.key == shared.last_key and shared.last_tab == n then passed = true end
      end
    end
    if not first then return shared.say("There's no tab " .. n .. ".") end
    select(self, after or first)
    shared.last_tab, shared.last_key = n, self.selected
    jump(self)
  end
end

-- Every key comes here, so that letters can be typed into a reply or the filter.
local function press(self, event)
  local key = event.key
  self.touched = true
  if self.typing == "reply" then
    if key == "enter" then
      send(self)
    elseif key == "tab" then
      skip(self)
    elseif key == "esc" or key == "escape" then
      stop_typing(self)
    elseif not edit(self.field, event) then
      return false
    end
    self:redraw()
    return true
  end
  if self.typing == "theme" then
    local known = picker.press(self, event)
    if known then self:redraw() end
    return known
  end
  if self.typing == "close" then
    if key == "y" then
      close(self)
    else
      stop_typing(self)
    end
    self:redraw()
    return true
  end
  if self.typing == "choice" then
    local by = ({ down = 1, up = -1, pagedown = 1, pageup = -1 })[key]
    if key:match("^%d$") then
      pick(self, tonumber(key))
    elseif by then
      self.down = math.max(0, self.down + by * math.max(1, math.floor((self.room or 2) / 2)))
    elseif key == "tab" then
      skip(self)
    elseif key == "enter" then
      stop_typing(self)
      jump(self)
    elseif key == "esc" or key == "escape" then
      stop_typing(self)
    else
      return false
    end
    self:redraw()
    return true
  end
  if self.typing == "filter" then
    local field, text = self.field, self.field.text
    -- Left, right, home and end move in the text while there's some to move in.
    local inside = #key == 1
      or key == "space"
      or key == "left" and field.at > 0
      or key == "right" and field.at < #text
      or key == "home"
      or key == "end"
    if KEYS[key] and not inside then
      if key ~= "enter" and key ~= "esc" and key ~= "escape" then
        self.typing, self.field = nil, nil
      end
      KEYS[key](self)
    elseif key == "backspace" and text == "" then
      clear_filter(self)
    else
      local known = edit(field, event)
      if field.text ~= text then typed(self) end
      if not known then return false end
    end
  elseif KEYS[event.text] or KEYS[key] then
    (KEYS[event.text] or KEYS[key])(self)
  else
    return #key == 1 or key == "space"
  end
  self:redraw()
  return true
end

return {
  KEYS = KEYS,
  press = press,
  sync = sync,
  current = current,
  select = select,
  move = move,
  page_by = page_by,
  further = further,
  jump = jump,
  reply = reply,
  stop_typing = stop_typing,
  start_filter = start_filter,
  typed = typed,
  next_needing = next_needing,
  show = show,
}
