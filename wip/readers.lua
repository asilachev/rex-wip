-- The agents whose files can be read, besides Claude Code, and how to read each.
--
-- To add an agent, write its script and add it to LIST:
--   app      its name in Rex's program status, or any other name if it reports none
--   name     what people call it
--   script   prints what its files say about its sessions; common.sh goes in front
--   words    takes a decoded prompt or said line, returns its text or a list of { text = … }
--   process, titles   only if it reports nothing to Rex: the name of its program, and patterns
--            for the titles it gives the terminal while it's open
--
-- The script gets one argument for each process, which fields in common.sh takes apart:
--   PID SEEN LOOK KNOWN STATE TIME CWD TITLE, with tabs between them
--   SEEN and KNOWN are the size and file it printed last, LOOK is 1 when the agent may have moved
--   to another session, and STATE and TIME are what the agent reported to Rex, and when.
-- It prints lines of PID, KIND and VALUE, with tabs between them:
--   folder, branch   where the agent works
--   file      what finds the session again. Another file is another conversation. No file: the
--             session isn't certain, and then only what Rex knows is shown, never a guess
--   session   its ID
--   prompt, said     your last prompt and its last message, as JSON with a timestamp
--   acted     when it last did something
--   state     working, blocked or done, if it reports none to Rex and its files make it certain
--   size      how much was read. Until it changes, prompt, said and acted may be left out
local gather = require("wip.gather")
local text = require("wip.text")
local message = require("wip.message")
local remote = require("wip.remote")

local clean, decode = text.clean, text.decode
local readers = {}

readers.LIST = {
  require("wip.codex"),
  { app = "pi", name = "Pi", script = "pi.sh", words = function(data) return data.message.content end },
  -- crush.sh and opencode.sh make the JSON themselves.
  { app = "crush", name = "Crush", script = "crush.sh", words = function(data) return data.text end },
  {
    app = "opencode",
    name = "OpenCode",
    script = "opencode.sh",
    words = function(data) return data.text end,
    process = "opencode",
    titles = { "^OpenCode$", "^OC | " },
  },
  {
    app = "gemini",
    name = "Gemini CLI",
    script = "gemini.sh",
    words = function(data) return data.content end,
    process = "gemini",
    titles = { "^◇ ", "^✦ ", "^✋ ", "^⏲ ", "^Gemini CLI" },
  },
}

local files = {}
local function file(name)
  files[name] = files[name] or remote.read_file(name)
  return files[name]
end
function readers.common() return file("common.sh") end
function readers.code(reader) return file(reader.script) end

-- What the other machines need of LIST.
function readers.to_send()
  local out = {}
  for n, reader in ipairs(readers.LIST) do
    out[n] = { app = reader.app, process = reader.process, titles = reader.titles, code = readers.code(reader) }
  end
  return out
end

local function read_words(reader, c, kind, value)
  local data = decode(value)
  local words = reader.words(data)
  if type(words) == "table" then
    local parts = {}
    for _, part in ipairs(words) do
      if type(part) == "table" and type(part.text) == "string" then parts[#parts + 1] = part.text end
    end
    words = table.concat(parts, "\n")
  end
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

-- Adds what a reader's script printed to what's known about a machine's agents. An agent without
-- a file isn't matched to a session, or not any more.
function readers.read(reader, machine, rows, printed)
  local found, row_of = {}, {}
  for _, row in ipairs(rows) do
    if gather.reader_of(row, { reader }) then
      local pid = tostring(row.pid)
      local old = machine.claude[pid] or {}
      local now = ("\n" .. printed):match("\n" .. pid .. "\tfile\t([^\n]*)\n")
      local c = now and now == old.file and old or { file = now }
      c.mark = gather.mark(row)
      found[pid], row_of[pid], machine.claude[pid] = c, row, c
    end
  end
  for pid, kind, value in printed:gmatch("(%d+)\t(%a+)\t([^\n]*)\n") do
    local c = found[pid]
    if c and (kind == "size" or kind == "session") then
      c[kind] = value
    elseif c and (kind == "folder" or kind == "branch") then
      c[kind] = value ~= "" and clean(value) or nil
    elseif c and kind == "acted" then
      c.acted = rex.time.parse(value)
    elseif c and kind == "state" then
      row_of[pid].state = row_of[pid].state or value
    elseif c and (kind == "prompt" or kind == "said") then
      pcall(read_words, reader, c, kind, value) -- one odd line doesn't take the others down with it
    end
  end
end

return readers
