-- What the dashboard says when it can't read Claude Code's files, Rex or the settings.
local support = require("test.support")
local same = support.same
local settings = require("wip.settings")
local config = require("wip.config")
local agents = require("wip.agents")
local trouble = require("wip.trouble")
local needs = require("wip.needs")
local gather = require("wip.gather")

-- Settings
local KNOWN = { name = "string", refresh_seconds = "number", theme = { "string", "table" }, notify = { "boolean", '"all"' } }
local function wrong(given)
  local good, found = settings.check(given, KNOWN, { demo = true })
  return table.concat(found, "; "), good
end
same("good settings", (wrong { name = "Desk", refresh_seconds = 3, theme = {}, notify = false }), "")
same("a number in quotes is fine", (wrong { refresh_seconds = "3" }), "")
same("a setting of older versions is fine", (wrong { demo = true }), "")
same("an unknown name", (wrong { refresh = 3 }), "Unknown setting in the Rex config: refresh")
local said, good = wrong { refresh_seconds = "soon", name = "Desk" }
same("a wrong type", said, "The setting refresh_seconds in the Rex config should be a number")
same("isn't used", good.refresh_seconds, nil)
same("and the others are", good.name, "Desk")
same("several kinds", (wrong { theme = 1 }), "The setting theme in the Rex config should be text or a table")
same("the tests' old demo setting is no problem", #config.WRONG, 0)

same("a text that's a choice", (wrong { notify = "all" }), "")
same(
  "and one that isn't",
  (wrong { notify = "some" }),
  'The setting notify in the Rex config should be true or false or "all"'
)

-- Rex
local lacking = { block_type = 1, tui = {} }
for name, value in pairs(rex) do
  lacking[name] = value
end
lacking.tui, lacking.after = {}, nil
local lack = needs.problem(lacking)
same("a Rex without something is told which it needs", lack:match("needs Rex Server 1.1") ~= nil, true)
same("and what's missing", lack:match("rex%.after, .*rex%.tui%.style") ~= nil, true)
local printed = {}
local small = { width = 12 }
function small.print(_, x, y, word) printed[#printed + 1] = x .. "," .. y .. word end
needs.print_text(small, "one two three")
same("the message wraps", table.concat(printed, " "), "3,1one 7,1two 3,2three")

-- Just enough JSON to read the files below.
local function json(text)
  local at = 1
  local value
  local function skip() at = text:find("[^%s,:]", at) or #text + 1 end
  function value()
    skip()
    local c = text:sub(at, at)
    if c == "{" or c == "[" then
      local out = {}
      at = at + 1
      skip()
      while text:sub(at, at) ~= (c == "{" and "}" or "]") do
        assert(at <= #text, "cut short")
        if c == "{" then
          local key = value()
          out[key] = value()
        else
          out[#out + 1] = value()
        end
        skip()
      end
      at = at + 1
      return out
    end
    local word = text:match('^"([^"]*)"', at)
    if word then
      at = at + #word + 2
      return word
    end
    word = assert(text:match("^[%d.]+", at), "not JSON")
    at = at + #word
    return tonumber(word)
  end
  return value()
end

local function run(command)
  local pipe = assert(io.popen(command))
  local out = pipe:read("*a")
  pipe:close()
  return out
end
local home = run("mktemp -d"):gsub("\n", "")
local function sh(script) run("cd '" .. home .. "' && { " .. script .. "\n} 2>&1") end
local function write(path, content)
  local file = assert(io.open(home .. "/" .. path, "w"))
  file:write(content)
  file:close()
end
sh "mkdir -p sessions projects/p"

-- Reads the files as the dashboard does, and again when a gap has lasted.
local machine
local path = ""
local function look(state, pid, others)
  local rows = { { pid = pid or 7, app = "claude-code", state = state } }
  for _, row in ipairs(others or {}) do
    rows[#rows + 1] = row
  end
  local decode, parse = rex.json.decode, rex.time.parse
  rex.json.decode, rex.time.parse = json, function(value) return value and 5 end
  for _, now in ipairs { 100, 130 } do
    local args = table.concat(agents.recap_args(rows, machine.claude), "' '")
    local out = run(("%sCLAUDE_CONFIG_DIR='%s' /bin/sh wip/collect.sh '%s' 2>/dev/null"):format(path, home, args))
    agents.read_recaps(machine, rows, out)
    trouble.look(machine, rows, false, now)
    if now == 100 then same("not at once", machine.trouble, nil) end
  end
  rex.json.decode, rex.time.parse = decode, parse
  return machine.trouble
end
local function forget() machine = { name = "Desk", claude = {} } end

local LOST = "Can't read Claude Code's files on Desk, so summaries and questions may be missing"
local META = '{"pid":7,"sessionId":"s-1","cwd":"/"}\n'
local SAID = '{"type":"assistant","message":{"content":[{"type":"text","text":"Done."}]},"timestamp":"T1"}\n'
local NEW = "projects/p/s-1.jsonl"

forget()
same("no file about the session", look("idle"), LOST)
write("sessions/7.json", META)
same("a new session has written nothing yet, and the message goes", look("idle"), nil)
same("one that worked should have", look("done"), LOST)
write(NEW, '{"type":"mode"}\n')
same("one at work may not have answered yet", look("working"), nil)
same("a transcript without a known line", look("done"), LOST)
write(NEW, '{"type":"mode"}\n' .. SAID)
same("a normal one, and the message goes", look("done"), nil)
same("its message is read", machine.claude["7"].said[1], "Done.")
same("nothing new is no problem", look("done"), nil)

local ODD = '{"type":"assistant","message":"x","part":{"type":"text"},"timestamp":"T2"}\n'
write(NEW, SAID .. SAID .. ODD)
same("a message in another form", look("done"), LOST)
same("keeps what was read before", machine.claude["7"].said[1], "Done.")
write(NEW, SAID .. SAID .. ODD .. SAID)
same("until one can be read again", look("done"), nil)

write("sessions/7.json", '{"pid":7,"sessionId":"s-2","cwd":"/"}\n')
same("after /clear the new session is empty", look("done"), nil)
same("until it works", look("working"), LOST)
forget()
write("sessions/7.json", '{"pid":7,"session":{"id":"s-1"}}\n')
same("a session file in another form", look("done"), LOST)
write("sessions/7.json", "pid: 7\n")
same("or not JSON at all", look("done"), LOST)
forget()
write("sessions/7.json", META)
local function beside(app) return { { pid = 99999999, app = app, state = "done" } } end
same("one agent of two", look("done", 7, beside("claude-code")), (LOST:gsub("files", "files for 1 of 2 agents")))
forget()
same("other agents have no such files", look("done", 7, beside("codex")), nil)

forget()
sh "mkdir bin && printf '#!/bin/sh\\necho /usr/bin/ssh\\n' >bin/ps && chmod +x bin/ps"
path = "PATH='" .. home .. "/bin':\"$PATH\" "
same("an agent reached over ssh has its files elsewhere", look("done", 99999999), nil)
run("rm -r '" .. home .. "'")

-- What Rex answers
local answers
local function scan(given)
  answers = given
  return pcall(gather.agents)
end
rex.call = function(method) return answers[method] end
local SESSION = { ["session.list"] = { sessions = { { session_id = "s" } } } }
local ok, err = scan(SESSION)
same("tabs that can't be read are a failure", ok, false)
same("which says so", err, "Rex doesn't say which tabs are open")
SESSION["session.view"] = { windows = {} }
SESSION["session.list_blocks"] = { blocks = {} }
local _, rows, _, _, _, blind = scan(SESSION)
same("no tabs is an empty list", #rows .. tostring(blind), "0false")
SESSION["session.list_blocks"].blocks[1] = { block_id = "b", creator_name = "com.superlogical.terminal" }
_, _, _, _, _, blind = scan(SESSION)
same("a terminal Rex says nothing about", blind, true)
SESSION["com.superlogical.terminal.program_status"] = { records = {} }
_, _, _, _, _, blind = scan(SESSION)
same("a terminal without an agent", blind, false)
rex.call = nil

local desk = { name = "Desk", claude = {} }
trouble.look(desk, {}, true, 100)
trouble.look(desk, {}, true, 130)
same("agents may be missing", desk.trouble:match("^[^,]+"), "Rex on Desk doesn't say what runs in its tabs")
trouble.look(desk, {}, false, 140)
same("until Rex answers again", desk.trouble, nil)

-- The footer has room for one
local shared, here = config.shared, config.MACHINES[1]
config.WRONG[1], config.WRONG[2] = "Unknown setting in the Rex config: a", "b"
same("wrong settings", trouble.worst(), "Unknown setting in the Rex config: a, and 1 more")
here.trouble = "trouble"
same("a machine's trouble comes first", trouble.worst(), "trouble")
shared.failed = "failed"
same("and a failed read before that", trouble.worst(), "failed")

-- An empty list
local screen = require("wip.screen")
local function drawn()
  local out = {}
  screen.draw({ all = {}, rows = {} }, {
    width = 80,
    height = 10,
    print = function(_, _, _, ...) out[#out + 1] = table.concat { ... } end,
  })
  return table.concat(out, "|", 2)
end
shared.loaded, shared.problem = true, "This Mac can't be read: no answer"
same("an empty list after a failed read", drawn(), "This Mac can't be read: no answer")
shared.problem = nil
same("an empty list", drawn(), "No tabs are open.")

shared.failed, shared.loaded, here.trouble, config.WRONG[1], config.WRONG[2] = nil, nil, nil, nil, nil
