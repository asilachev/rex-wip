-- What Codex recorded about its agents, as codex.sh finds it. Codex has no recaps, so the
-- summary is what it was asked for.
local gather = require("wip.gather")
local text = require("wip.text")
local message = require("wip.message")

local clean, decode = text.clean, text.decode

-- The text of a message. Its parts are { type = "text" } from you and "Text" from Codex.
-- Older versions kept it in message, and the end of a turn repeats the last one.
local function words_in(payload)
  if type(payload.last_agent_message) == "string" then return payload.last_agent_message end
  if type(payload.message) == "string" then return payload.message end
  local parts = {}
  local content = type(payload.item) == "table" and payload.item.content
  for _, part in ipairs(type(content) == "table" and content or {}) do
    if type(part) == "table" and type(part.text) == "string" then parts[#parts + 1] = part.text end
  end
  return table.concat(parts, "\n")
end

local function read_event(c, kind, value)
  local data = decode(value)
  local payload = data and data.payload
  if type(payload) ~= "table" then return end
  local words = words_in(payload)
  local at = type(data.timestamp) == "string" and rex.time.parse(data.timestamp) or nil
  if kind == "prompt" then
    c.prompted = at or c.prompted
    -- One with only a picture keeps the words from before.
    if words:find("%S") then c.prompt = clean(rex.text.truncate(words, 2000)) end
  elseif words:find("%S") then
    c.question, c.said = message.read_message { message = { content = { { type = "text", text = words } } } }
    c.said_at = at
  end
end

-- Adds what codex.sh printed to what's known about a machine's agents. An agent it says
-- nothing about isn't matched to a session, or not any more, and shows only what Rex knows.
local function read(machine, rows, printed)
  local found = {}
  for _, row in ipairs(rows) do
    if gather.is_codex(row) then
      local pid = tostring(row.pid)
      local c = machine.claude[pid] or {}
      found[pid] = { mark = gather.codex_mark(row) }
      local file = ("\n" .. printed):match("\n" .. pid .. "\tfile\t([^\n]*)\n")
      if file and file == c.file then
        c.mark = found[pid].mark
        found[pid] = c
      elseif file then
        found[pid].file, found[pid].session = file, file:match("(%x+%-%x+%-%x+%-%x+%-%x+)%.jsonl$")
      end
      machine.claude[pid] = found[pid]
    end
  end
  for pid, kind, value in printed:gmatch("(%d+)\t(%a+)\t([^\n]*)\n") do
    local c = found[pid]
    if c and kind == "size" then
      c.size = value
    elseif c and kind == "folder" then
      c.folder = clean(value)
    elseif c and kind == "branch" then
      c.branch = value ~= "" and clean(value) or nil
    elseif c and kind == "acted" then
      c.acted = rex.time.parse(value)
    elseif c and (kind == "prompt" or kind == "said") then
      pcall(read_event, c, kind, value) -- one odd line doesn't take the others down with it
    end
  end
end

return { read = read }
