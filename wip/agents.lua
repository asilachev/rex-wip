-- What each agent is for, what it needs and which group it belongs in.
local config = require("wip.config")
local gather = require("wip.gather")
local readers = require("wip.readers")
local text = require("wip.text")
local message = require("wip.message")
local asks = require("wip.asks")
local trouble = require("wip.trouble")

local shared, MACHINES, STALE = config.shared, config.MACHINES, config.STALE
local clean, shorten, first_sentence, age, long_age, decode =
  text.clean, text.shorten, text.first_sentence, text.age, text.long_age, text.decode
local read_message, read_recap, is_yours = message.read_message, asks.read_recap, asks.is_yours

-- What collect.sh gets back about an agent: how much is already read, and its folder then.
local function read_so_far(c) return c and c.size and c.size .. ":" .. (c.now or "") or "" end

-- The arguments for collect.sh: each agent's process, and what's already read.
local function recap_args(rows, claude)
  local args = {}
  for _, row in ipairs(rows) do
    if row.pid > 0 and not gather.reader_of(row, readers.LIST) then
      args[#args + 1] = row.pid .. ":" .. read_so_far(claude[tostring(row.pid)])
    end
  end
  return args
end

-- One line of Claude Code's own files. It fails when the line isn't what it used to be.
local function read_record(c, kind, data)
  if kind == "session" then
    local id = assert(type(data.sessionId) == "string" and data.sessionId)
    if c.session ~= id then -- after /clear, for example
      c.fresh, c.size, c.now, c.known, c.odd = c.session ~= nil, nil, nil, nil, nil
    end
    c.name, c.session, c.found = data.name, id, true
    c.prompted = (tonumber(data.promptedAt) or 0) / 1000
  elseif kind == "recap" then
    c.what, c.ask = read_recap(assert(data.content))
    c.recapped = data.timestamp and rex.time.parse(data.timestamp) or 0
  elseif kind == "prompt" then
    c.prompt = clean(data.lastPrompt)
  elseif kind == "said" then
    assert(type(data.message) == "table" and type(data.message.content) == "table")
    c.question, c.said = read_message(data)
    c.said_at = data.timestamp and rex.time.parse(data.timestamp) or nil
  end
end

-- Adds what Claude Code recorded: name, folder, last recap, last prompt.
local function read_recaps(machine, rows, text)
  local live = {}
  for _, row in ipairs(rows) do
    if row.pid > 0 then live[tostring(row.pid)] = machine.claude[tostring(row.pid)] or {} end
  end
  machine.claude = live
  for _, c in pairs(live) do
    c.found, c.elsewhere = nil, nil
  end
  local odd = {}
  for id, kind, value in text:gmatch("(%d+)\t(%a+)\t([^\n]*)\n") do
    local c = live[id]
    if c and kind == "size" then
      c.size = value
    elseif c and kind == "branch" then
      c.branch = value ~= "" and clean(value) or nil
    elseif c and kind == "folder" then
      c.folder = value ~= "" and clean(value) or nil
    elseif c and kind == "cwd" then
      c.now = value
    elseif c and kind == "elsewhere" then
      c.elsewhere = true
    elseif c and kind == "acted" then
      c.acted = rex.time.parse(value)
      if c.acted then
        c.known, c.fresh = true, nil
      end
    elseif c then
      -- One agent's odd line doesn't take the others down with it.
      local data = decode(value)
      local ok = data and pcall(read_record, c, kind, data)
      if not ok and kind ~= "session" then
        odd[c] = "yes"
      elseif kind == "said" then
        odd[c] = odd[c] or "no"
      end
    end
  end
  for c, answer in pairs(odd) do
    c.odd = answer == "yes" or nil
  end
end

local AWAY = 5 * 60
local GROUPS = { needs = 1, working = 2, quiet = 3 }

-- Where an agent belongs right now, and what the list says about it.
local function settle(row, now)
  local mark, id = row.updated, row.id
  local answered = shared.answered[id]
  if answered and (row.state == "working" or row.updated > answered.mark + 1 or now - answered.at > 30) then
    shared.answered[id], answered = nil, nil
  end
  row.doing = nil
  local stuck = row.state == "blocked" or row.state == "error"
  if row.other then
    row.group = "quiet"
  elseif answered then
    row.group, row.doing = "working", (answered.chose and "You chose: " or "You said: ") .. answered.text
  elseif row.state == "working" then
    row.group = "working"
  elseif stuck then
    row.group = "needs"
  elseif now - mark > STALE then
    row.group = #row.background > 0 and "working" or "quiet"
  elseif row.question then
    row.group = "needs"
  elseif #row.background > 0 then
    row.group = "working"
  elseif row.ask and not row.outdated and is_yours(row.ask) then
    row.group = "needs"
  else
    row.group = "quiet"
  end
  row.stuck = stuck
  row.needs = stuck and (row.msg ~= "" and row.msg or "Waiting for your choice") or row.question or row.ask or ""
  -- An agent met for the first time isn't news, and neither is the tab in front.
  if shared.seen[id] == nil or shared.front[row.block_id] or row.group == "working" then shared.seen[id] = mark end
  row.new = row.group == "quiet" and not row.other and now - mark < STALE and mark > shared.seen[id] + 1
  local was = shared.was[id]
  if was == "working" and row.group ~= "working" then shared.pulse[id] = now + 6 end
  shared.was[id] = row.group
end

-- What happened while no dashboard was in front, once one is again.
local function note_absence(rows, now)
  if not shared.visible then return end
  local left = shared.looked_at
  shared.looked_at = now
  if not left or now - left < AWAY then return end
  local finished, stuck = 0, 0
  for _, row in ipairs(rows) do
    if row.updated > left and row.group == "quiet" and not row.other then finished = finished + 1 end
    if row.updated > left and row.group == "needs" then stuck = stuck + 1 end
  end
  local parts = {}
  if finished > 0 then parts[#parts + 1] = finished .. " finished" end
  if stuck > 0 then parts[#parts + 1] = stuck .. (stuck == 1 and " needs you" or " need you") end
  shared.away = #parts > 0 and { text = table.concat(parts, ", "), gone = age(now - left), till = now + 60 } or nil
end

-- One list of every machine's rows: what needs you, what's working, the rest.
local function rebuild()
  local all, front, now = {}, {}, rex.time.now()
  for _, machine in ipairs(MACHINES) do
    for _, row in ipairs(machine.rows) do
      all[#all + 1] = row
    end
    for id in pairs(machine.front) do
      front[id] = true
    end
  end
  shared.front = front
  for _, row in ipairs(all) do
    settle(row, now)
  end
  table.sort(all, function(a, b)
    if a.group ~= b.group then return GROUPS[a.group] < GROUPS[b.group] end
    if (a.other or false) ~= (b.other or false) then return b.other or false end
    if a.other then
      if a.machine ~= b.machine then return a.machine.name < b.machine.name end
      if a.session_id ~= b.session_id then return a.session_id < b.session_id end
      return a.tab.number < b.tab.number
    end
    if a.updated ~= b.updated then return a.updated > b.updated end
    return a.key < b.key
  end)
  shared.rows, shared.version, shared.problem = all, shared.version + 1, trouble.worst()
  note_absence(all, now)
end

-- What Rex calls the tab: its name, or the terminal's title when it has none.
-- Plus the pane when several agents share the tab.
local function name_of(rows, row)
  local name = row.tab and row.tab.name ~= "" and row.tab.name or row.shown or row.title
  local agents, place = 0, nil
  for _, other in ipairs(rows) do
    if row.tab and other.tab and other.tab.window_id == row.tab.window_id then agents = agents + 1 end
  end
  for _, p in ipairs(agents > 1 and row.tab.panes or {}) do
    if p.block_id == row.block_id then place = p.place end
  end
  return place and name .. ", " .. place or name
end

-- Works out what a machine's rows say, then rebuilds the list.
local function publish(machine, rows, now)
  for _, row in ipairs(rows) do
    row.machine = machine
    if row.updated_at then row.updated = rex.time.parse(row.updated_at) or 0 end
    local c = machine.claude[tostring(row.pid)] or {}
    -- What the terminal calls itself is what Rex shows for a tab without a name.
    if not row.other then row.title = gather.title_of(row) end
    row.shown = row.shown or not row.other and row.title ~= "" and row.title or nil
    row.title = clean(c.name or row.title)
    if row.title == "" then row.title = row.app end
    row.folder = c.folder -- where the agent works
    row.branch = c.branch
    row.id, row.prompted = c.session or row.key, c.prompted or 0
    -- Rex's own time restarts with the server, so prefer the conversation's.
    if row.state ~= "working" and row.state ~= "blocked" and c.acted then row.updated = c.acted end
    -- Work or a prompt newer than the recap means its next step may be done.
    row.outdated = math.max(c.prompted or 0, c.acted or 0) > (c.recapped or 0)
    row.prompt = c.prompt and c.prompt ~= "" and shorten(c.prompt) or nil
    row.said, row.said_at = c.said, c.said_at or c.acted or 0
    local words = {}
    for _, line in ipairs(c.said or {}) do
      if type(line) == "string" then words[#words + 1] = line end
    end
    row.spoke = #words > 0 and rex.text.truncate(shorten(table.concat(words, " ")), 600) or nil
    -- A question asked before your last prompt has been answered.
    row.question = c.question and row.said_at >= row.prompted and shorten(c.question) or nil
    -- The summary is what the session is about, from its latest recap, even when
    -- work has gone on since. Without a recap it's what was asked for.
    local rest
    row.about = shorten(c.what)
    row.summary, rest = first_sentence(row.about)
    if row.about == "" then row.about = row.prompt or "" end
    if row.summary == "" then row.summary = row.prompt or "" end
    -- The title is better than nothing, but not under a name that says the same.
    if row.summary == "" and name_of({}, row) ~= row.title then row.summary = shorten(row.title) end
    if row.about == "" then row.about = row.summary end
    local ask = c.ask or rest:match("[Ww]aiting %a+ you: *(.+)")
    row.ask = ask and shorten(ask:sub(1, 1):upper() .. ask:sub(2)) or nil
  end
  machine.rows, machine.seen_at = rows, now
  if (machine.sessions or 1) == 1 then
    for _, row in ipairs(rows) do
      row.session = nil
    end
  end
end

-- "tab 6, top pane", and the session when a machine has several.
local function tab_of(row)
  if not row.tab then return "no tab" end
  local text = "tab " .. row.tab.number
  if #row.tab.panes > 1 and not row.other then
    for _, p in ipairs(row.tab.panes) do
      if p.block_id == row.block_id and p.place then text = text .. ", " .. p.place .. " pane" end
    end
  end
  return row.session and row.session ~= "" and text .. ", " .. row.session or text
end

-- What shares the tab with an agent: "bottom: btop".
local function neighbours(row)
  local out = {}
  for _, p in ipairs(not row.other and row.tab and row.tab.panes or {}) do
    if p.block_id ~= row.block_id then
      out[#out + 1] = (p.place or "pane")
        .. ": "
        .. (p.title and p.title ~= "" and p.title or "terminal")
        .. (p.hidden and " (hidden)" or "")
    end
  end
  return table.concat(out, "   ")
end

local function state_of(row, now)
  if row.other then return "" end
  if row.group == "working" then
    return row.prompted > 0 and "working for " .. long_age(now - row.prompted) or "working"
  end
  if row.updated == 0 then return "" end
  return (row.group == "needs" and "waiting " or "quiet for ") .. long_age(now - row.updated)
end

local function can_type(row) return not row.other and not row.stuck and not row.silent end

-- Whether its choices were read, and none of them is on its way.
local function can_choose(row) return row.state == "blocked" and row.choice ~= nil and not shared.answered[row.id] end

return {
  read_so_far = read_so_far,
  recap_args = recap_args,
  read_recaps = read_recaps,
  publish = publish,
  rebuild = rebuild,
  name_of = name_of,
  tab_of = tab_of,
  neighbours = neighbours,
  state_of = state_of,
  can_type = can_type,
  can_choose = can_choose,
}
