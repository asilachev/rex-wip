-- Decides which agents to announce, when, and in which words. It only looks at what
-- it's given, so it can be tested without Rex; announce.lua does the reading and sending.
local text = require("wip.text")

local plain = text.plain
local notify = {}

local APART = 60 -- seconds between two notifications
local LONGEST = 160 -- characters of an agent's words; more doesn't fit in a banner

-- What the setting asks for: nil when it's off. Rex announces blocked and failed
-- programs by itself, so those are only in "all".
function notify.wanted(setting)
  if setting == "all" then return { stuck = true } end
  return setting == true and { stuck = false } or nil
end

function notify.new_state()
  -- since: when each machine was first read
  -- known: what each agent needed when it was last looked at, and which change that was
  -- waiting: agents to announce once the last notification is a minute old
  return { since = {}, known = {}, waiting = {}, last = nil }
end

-- Whether this is something new to need you for. A dashboard's reply hides a question
-- for a moment, and a recap can put the same need in other words, so neither counts.
local function is_news(row, known, since)
  if not known then return row.updated > since end
  if not known.needs then return true end
  if known.now then return known.needs ~= row.needs and row.updated > known.updated + 1 end
  return known.needs ~= row.needs or row.updated > known.updated + 1
end

-- The agents to announce now, or nil. view has the rows as agents.rebuild left them,
-- the machines, the blocks in front, whether a dashboard is, and the time.
function notify.check(state, view, wanted)
  local fresh = {}
  for _, machine in ipairs(view.machines) do
    -- Whoever waits when a machine is first read isn't news.
    if machine.seen_at and not state.since[machine] then
      state.since[machine], fresh[machine] = view.now, true
    end
  end
  local due, still = {}, {}
  for _, row in ipairs(view.rows) do
    local since = state.since[row.machine]
    if since and not row.other then
      local id, known = row.id, state.known[row.id]
      if row.group == "needs" then
        local news = not fresh[row.machine] and is_news(row, known, since)
        if news and (wanted.stuck or not row.stuck) then state.waiting[id] = true end
        if row.stuck and not wanted.stuck then state.waiting[id] = nil end
        if state.waiting[id] and not view.visible and not view.front[row.block_id] then
          due[#due + 1], still[id] = row, true
        end
        state.known[id] = { needs = row.needs, updated = row.updated, now = true }
      elseif known then
        known.now = false
      else
        state.known[id] = { updated = row.updated }
      end
    end
  end
  -- What was looked at or answered in the meantime needs no notification any more.
  state.waiting = still
  if #due == 0 or state.last and view.now - state.last < APART then return nil end
  state.waiting, state.last = {}, view.now
  return due
end

local function cut(words)
  words = plain(words):gsub("%c+", " ")
  return rex.text.width(words) > LONGEST and rex.text.truncate(words, LONGEST - 1) .. "…" or words
end

-- The title and the text. Without `quote` it says who, and not what about.
function notify.words(rows, name_of, quote)
  if #rows > 1 then
    local names = {}
    for i, row in ipairs(rows) do
      if i > 3 then break end
      names[i] = name_of(row)
    end
    local more = #rows > 3 and " and " .. #rows - 3 .. " more" or ""
    return #rows .. " agents need you", cut(table.concat(names, ", ")) .. more
  end
  local row = rows[1]
  local kind = row.state == "error" and "Stopped with an error"
    or row.stuck and "Waits for your choice"
    or row.question and "Asked you something"
    or "Has a next step for you"
  return cut(name_of(row)), quote and cut(row.needs) or kind
end

-- The command that shows it. The words come from other programs, so they are only ever
-- arguments, after a "--" that keeps a leading dash from being read as an option.
function notify.command(system, title, body)
  if system == "Darwin" then
    return {
      "/usr/bin/osascript",
      "-e",
      "on run argv",
      "-e",
      "display notification (item 2 of argv) with title (item 1 of argv)",
      "-e",
      "end run",
      "--",
      title,
      body,
    }
  end
  -- notify-send reads backslash escapes in the text, and desktops read it as markup.
  body = body:gsub("\\", "\\\\"):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
  return { "notify-send", "--app-name=Rex", "--", title, body }
end

return notify
