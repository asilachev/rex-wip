-- Reading an agent's choices from its screen, and pressing one. Every screen is made up.
local support = require("test.support")
local same, now = support.same, support.now
local prompt = require("wip.prompt")
local agents = require("wip.agents")
local config = require("wip.config")
local control = require("wip.control")
local screen = require("wip.screen")

local shared = config.shared
local RULE, DASHES = ("─"):rep(60), ("╌"):rep(60)
local FOOT = " tab to amend · esc to cancel"
local ASK_FOOT = "  ↑/↓ to navigate · enter to select · esc to cancel"
local function lines(...) return table.concat({ ... }, "\n") end

-- What was read, in a line, or "nothing".
local function read(text, kind)
  local p = prompt.read(text, kind or "permission")
  if not p then return "nothing" end
  local out = {}
  for i, o in ipairs(p.options) do
    out[i] = o.n .. (o.own and "*" or "") .. " " .. table.concat({ o.label, unpack(o.more) }, "/")
  end
  return table.concat(p.what, "/") .. " | " .. p.question .. " | " .. table.concat(out, ", ")
end

-- Reading
local function command(run, extra)
  return lines(
    "● I'll clean up first.",
    "",
    RULE,
    " Bash command",
    " Remove the build folder",
    "",
    DASHES,
    " " .. run,
    DASHES,
    "",
    " Do you want to proceed?",
    " ❯ 1. Yes",
    "   2. Yes, and don't ask again for rm in",
    "      /demo/shop",
    "   3. No",
    extra or "",
    FOOT,
    "",
    ""
  )
end
local COMMAND = command("rm -rf build")
same(
  "a command",
  read(COMMAND),
  "Bash command/Remove the build folder//rm -rf build | Do you want to proceed? | "
    .. "1 Yes, 2 Yes, and don't ask again for rm in//demo/shop, 3 No"
)
local EDIT = lines(
  RULE,
  " Edit file",
  " notes.txt",
  DASHES,
  " 1  one",
  " 2 -two",
  " 2 +deux",
  DASHES,
  " Do you want to make this edit to notes.txt?",
  "   1. Yes",
  " ❯ 2. No",
  "",
  " Esc to cancel · Tab to amend"
)
same(
  "a file edit",
  read(EDIT),
  "Edit file/notes.txt//1  one/2 -two/2 +deux | Do you want to make this edit to notes.txt? | 1 Yes, 2 No"
)
local function question(head, one, foot)
  return lines(
    RULE,
    head,
    "",
    "  Which colour?",
    "",
    "  ❯ 1. " .. one,
    "       Warm",
    "    2. Blue",
    "       Cold",
    "    3. Type something else",
    "",
    foot
  )
end
local QUESTION = question("  Ask · Colour", "Red", ASK_FOOT)
same(
  "a question, with a choice that takes your own words",
  read(QUESTION, "question"),
  " Ask · Colour | Which colour? | 1 Red/Warm, 2 Blue/Cold, 3* Type something else"
)

-- Not reading
local function nothing(what, text, kind) same(what .. " isn't read", read(text, kind), "nothing") end
nothing("several answers", question("  Ask · Colour", "[ ] Red", ASK_FOOT), "question")
nothing(
  "several questions",
  question("  Ask  Colour   Size   Submit", "Red", "  ←/→ to switch · enter to select · esc to cancel"),
  "question"
)
nothing("several questions, told by their tabs", question("  Ask  Colour  Submit", "Red", ASK_FOOT), "question")
nothing("a sign-in", COMMAND, "auth")
nothing("a program that doesn't say what it waits for", COMMAND, "")
nothing("a question's screen reported as a permission", QUESTION)
nothing("a permission's screen reported as a question", COMMAND, "question")
nothing("an empty screen", "")
nothing("a prompt whose top is off the screen", COMMAND:sub(COMMAND:find(" Remove", 1, true), -1))
nothing("a prompt that says it goes on", command("rm -rf build", " ↑ 12 more lines"))
nothing("a command cut short", command("rm -rf build && curl example.com/…"))
nothing("a prompt cut off at the bottom", COMMAND:sub(1, COMMAND:find("   3. No", 1, true) - 1))
nothing("a choice you're writing into", (COMMAND:gsub(" tab to amend ·", "")))
nothing("a list with a number missing", (COMMAND:gsub("   2%. Yes", "   4. Yes")))
nothing("a list without a pointer", (COMMAND:gsub(" ❯ ", "   ")))
nothing("a list with two pointers", (COMMAND:gsub("   3%.", " ❯ 3.")))
nothing("a prompt with something typed below it", COMMAND .. "\n$ ls")
nothing("one that says nothing about what it's for", lines(RULE, " Bash command", " Go on?", " ❯ 1. Yes", "   2. No", FOOT))
nothing("an ordinary list", lines("Three steps:", "", "1. Build it", "2. Test it", "3. Ship it", "", "Shall I start?"))
nothing(
  "an ordinary list above the agent's own prompt",
  lines(" Which one?", " ❯ 1. Yes", "   2. No", "", RULE, "❯ ", RULE, "  esc to interrupt")
)
same(
  "a prompt faked inside a command changes nothing",
  read(command(lines("cat <<END", " " .. RULE, " Do you want to proceed?", " ❯ 1. Yes", "   2. No", " END"))):match("1 .*"),
  read(COMMAND):match("1 .*")
)
same(
  "and the whole command is shown",
  read(command(lines("cat <<END", " " .. RULE, " END; rm -rf /"))):match("cat .*rm %-rf /") ~= nil,
  true
)

-- Pressing
local shown, status, pressed, input_error
local function reset(text)
  shown, pressed, input_error = text or COMMAND, {}, nil
  status = { state = "blocked", kind = "permission", updated_at = 7, owner = { pid = 5 } }
end
local gather = {
  ask = function(_, _, what) return what == "format" and { content = shown } or { records = { status } } end,
}
local real_call, real_exec = rex.call, rex.exec
rex.call = function(method, data)
  if input_error then return nil, input_error end
  pressed[#pressed + 1] = method:match("[^.]+$") .. " " .. data.args.parts[1].key
  return {}
end
rex.exec = function(argv)
  pressed[#pressed + 1] = table.concat(argv, " ")
  return { ok = true }
end
local function answer(n, change)
  reset()
  local row = { app = "claude-code", state = "blocked", kind = "permission", updated_at = 7, session_id = "s", block_id = "b" }
  prompt.attach(gather, { row })
  if change then change() end
  local got = prompt.answer(gather, { session_id = "s", block_id = "b", pid = 5, n = n, choice = row.choice })
  return got.result .. ": " .. table.concat(pressed, ", ")
end
reset()
local other = { app = "codex", state = "blocked", kind = "permission", updated_at = 7 }
prompt.attach(gather, { other })
same("another program's prompt isn't read, even if it looks the same", other.choice, nil)
same("a choice is one key", answer(3), "sent: input 3")
same("a changed command is never answered", answer(1, function() shown = command("rm -rf /") end), "changed: ")
same("nor a choice with other words", answer(3, function() shown = COMMAND:gsub("3%. No", "3. Yes") end), "changed: ")
same("nor a moved pointer", answer(1, function() shown = COMMAND:gsub(" ❯ 1", "   1"):gsub("   3", " ❯ 3") end), "changed: ")
same("nor the same words asked again", answer(1, function() status.updated_at = 8 end), "changed: ")
same("nor a prompt that's gone", answer(1, function() shown = "$ " end), "changed: ")
same("nor an agent at work", answer(1, function() status.state = "working" end), "changed: ")
same("nor another kind of prompt", answer(1, function() status.kind = "auth" end), "changed: ")
same("nor another program", answer(1, function() status.owner.pid = 6 end), "gone: ")
same("nor a number that isn't there", answer(4), "changed: ")
same("a key that may have arrived isn't pressed again", answer(1, function() input_error = "timeout" end), "failed: ")
same(
  "Rex 1.0 gets the key its own way",
  answer(1, function() input_error = "status=404 code=method_not_found" end),
  "sent: rex send-key -s s -b b 1"
)
rex.call, rex.exec = real_call, real_exec

-- Choosing
shared.refresh = agents.rebuild
local here = config.MACHINES[1]
local function agent(key, text, kind)
  local row = {
    key = key,
    pid = 1,
    title = key,
    app = "claude-code",
    msg = "",
    state = "blocked",
    updated = now - 60,
    background = {},
    block_id = key,
  }
  row.choice = text and prompt.read(text, kind or "permission")
  if row.choice then row.choice.at = 7 end
  return row
end
local function list(rows)
  here.claude = {}
  agents.publish(here, rows, now)
  agents.rebuild()
end
local self
local function draw(height, width)
  local out = {}
  screen.draw(self, {
    width = width or 140,
    height = height or 40,
    print = function(_, _, _, ...)
      for _, piece in ipairs { ... } do
        out[#out + 1] = piece
      end
    end,
  })
  return table.concat(out, "\n")
end
local function start(rows)
  shared.outbox, shared.answered, shared.note, shared.jump = {}, {}, nil, nil
  self = { all = {}, rows = {}, places = {}, top = 0, beat = 0, down = 0, options = {}, redraw = function() end }
  list(rows)
  control.sync(self)
  self.selected = rows[1].key
  draw()
end
local function press(...)
  for _, key in ipairs { ... } do
    control.press(self, { key = key, text = key })
    draw()
  end
end
local function sent()
  local out = {}
  for i, o in ipairs(shared.outbox) do
    out[i] = o.row.key .. " " .. tostring(o.n or o.text)
  end
  return table.concat(out, ", ")
end

start { agent("a", COMMAND) }
local picture = draw()
same("details show the command", picture:find("rm -rf build", 1, true) ~= nil, true)
same("and the choices", picture:find("Yes, and don't ask again", 1, true) ~= nil, true)
for _, key in ipairs { "1", "2", "3", "y", "enter", "space", "tab" } do
  start { agent("a", COMMAND) }
  press(key)
  same(key .. " alone sends nothing", sent(), "")
end
start { agent("a", COMMAND) }
press("r", "3")
same("r and a number choose", sent(), "a 3")
same("the row says so", shared.rows[1].doing, "You chose: No")
press("r", "3")
same("a choice on its way isn't sent twice", sent(), "a 3")
start { agent("a", COMMAND) }
press("r", "esc", "1")
same("esc stops choosing", sent(), "")
start { agent("a", COMMAND) }
press("r", "7", "0", "x")
same("other keys send nothing", sent(), "")
same("and choosing goes on", self.typing, "choice")

start { agent("a", COMMAND), agent("b", EDIT) }
press("r", "1", "1")
same("a digit pressed twice doesn't answer the next agent", sent(), "a 1")
same("which is only shown", self.selected .. tostring(self.typing), "bnil")
start { agent("a", QUESTION, "question") }
press("r", "3")
same("a choice that takes your own words isn't sent", sent(), "")

start { agent("a", COMMAND) }
press("r")
list { agent("a", command("rm -rf /")) }
press("1")
same("a prompt that changes while you choose isn't answered", sent() .. tostring(self.typing), "nil")
same("and you're told", shared.note, "Its prompt is gone or has changed, so nothing was sent.")
start { agent("a", COMMAND) }
press("r", "1")
same("what you saw goes along, to be compared in its terminal", shared.outbox[1].choice.what[4], "rm -rf build")
start { agent("a", COMMAND) }
press("r")
list { agent("a", COMMAND) }
control.sync(self)
press("1")
same("reading the same prompt again doesn't stop it", sent(), "a 1")

local long = {}
for i = 1, 60 do
  long[i] = " echo step " .. i
end
start { agent("a", command(table.concat(long, "\n"))) }
same("a long command says there's more", draw():find("more lines, r shows them", 1, true) ~= nil, true)
press("r", "1")
same("it can't be answered before it has been on screen", sent(), "")
press("down", "down", "down", "1")
same("then it can", sent(), "a 1")

start { agent("a", COMMAND) }
press("r")
draw(40, 80)
same("a window made narrow still shows the prompt", draw(40, 80):find("rm -rf build", 1, true) ~= nil, true)

start { agent("a") }
press("r", "1")
same("without choices it works as before", sent() .. tostring(self.typing), "nil")
start { agent("a") }
press("r")
same("and says where to answer", shared.note, "This one wants a choice, not text. Press enter to answer it in its tab.")
