-- Which agents are announced, when, and with what words and command.
local support = require("test.support")
local same = support.same
local config = require("wip.config")
local notify = require("wip.notify")

local START = 1000
local QUESTION = "Shall I open a PR?"

-- A server with one machine, moved on by hand. Returns who is announced, or "".
local function server(setting)
  local s = { machine = { seen_at = START }, now = START, front = {}, rows = {}, visible = false }
  local state, wanted = notify.new_state(), notify.wanted(setting == nil and true or setting)
  function s.look(seconds)
    s.now = s.now + (seconds or 15)
    local rows = notify.check(
      state,
      { rows = s.rows, machines = { s.machine }, front = s.front, visible = s.visible, now = s.now },
      wanted
    )
    local names = {}
    for i, row in ipairs(rows or {}) do
      names[i] = row.id
    end
    return table.concat(names, " ")
  end
  function s.add(id, group, needs)
    local row = { id = id, block_id = id, machine = s.machine, updated = s.now }
    s.rows[#s.rows + 1] = row
    function row.turn(to, words, stuck)
      row.group, row.needs, row.stuck, row.updated = to, words or "", stuck or false, s.now + 5
    end
    row.group, row.needs = group, needs or ""
    return row
  end
  return s
end

-- The setting
same("off by default", notify.wanted(nil), nil)
same("off when false", notify.wanted(false), nil)
same("on leaves blocked agents to Rex", notify.wanted(true).stuck, false)
same("all takes them too", notify.wanted("all").stuck, true)

-- Who is announced
local s = server()
s.add("old", "needs", QUESTION)
local a = s.add("a", "working")
same("nobody who waited at the start", s.look(), "")
a.turn("needs", QUESTION)
same("an agent that starts to need you", s.look(), "a")
same("once", s.look(120), "")
a.turn("needs", "Which name?")
same("again for another question", s.look(), "a")
a.needs = "What name?"
same("not for the same need in other words", s.look(120), "")
a.group = "working" -- a reply was just sent, and the agent hasn't started yet
s.look()
a.group = "needs"
same("not when a sent reply hid it for a moment", s.look(120), "")
a.turn("working")
s.look()
a.turn("needs", a.needs)
same("again when it asks the same after more work", s.look(120), "a")
a.turn("quiet")
s.look()
a.group, a.needs = "needs", "Merge the PR."
same("for a next step that the recap adds later", s.look(120), "a")

s = server()
s.look()
s.add("new", "needs", QUESTION).updated = s.now + 5
s.add("resumed", "needs", QUESTION).updated = START - 500
same("a new agent counts, an old conversation opened again doesn't", s.look(), "new")

s = server()
s.machine.seen_at = nil
s.look()
s.add("b", "needs", QUESTION).updated = START + 500
s.machine.seen_at = START
same("nobody who waited when another machine first answers", s.look(), "")

-- What you're looking at
s = server()
a = s.add("a", "working")
s.look()
s.front = { a = true }
a.turn("needs", QUESTION)
same("not the tab in front", s.look(), "")
s.front = {}
same("nor once you leave it", s.look(120), "")
s.visible = true
a.turn("needs", "Which name?")
same("nothing while a dashboard is in front", s.look(), "")
s.visible = false
same("nor once it's closed", s.look(120), "")

-- One a minute
s = server()
local rows = {}
for i, id in ipairs { "a", "b", "c", "d" } do
  rows[i] = s.add(id, "working")
end
s.look()
rows[1].turn("needs", QUESTION)
rows[2].turn("needs", QUESTION)
same("several at once are one notification", s.look(), "a b")
rows[3].turn("needs", QUESTION)
rows[4].turn("needs", QUESTION)
same("no second one within a minute", s.look(), "")
rows[4].turn("working")
same("still not", s.look(), "")
same("then the ones that still wait", s.look(30), "c")

-- What Rex announces
for _, case in ipairs { { true, "" }, { "all", "a" } } do
  s = server(case[1])
  a = s.add("a", "working")
  s.look()
  a.turn("needs", "Waiting for your choice", true)
  same("a blocked agent with notify = " .. tostring(case[1]), s.look(), case[2])
end

-- Words
local function words(list, quote)
  local title, body = notify.words(list, function(row) return row.name end, quote)
  return title .. " | " .. body
end
local one = { name = "search", question = QUESTION, needs = "Shall I open a **PR** for `main`?" }
same("one agent, with what it asks", words({ one }, true), "search | Shall I open a PR for main?")
same("without its words", words({ one }, false), "search | Asked you something")
same("a next step without its words", words({ { name = "s", needs = "x" } }, false), "s | Has a next step for you")
same("a choice without its words", words({ { name = "s", stuck = true } }, false), "s | Waits for your choice")
local many = { { name = "a" }, { name = "b" }, { name = "c" }, { name = "d" }, { name = "e" } }
same("several agents are named", words({ many[1], many[2] }, true), "2 agents need you | a, b")
same("but not all of many", words(many, true), "5 agents need you | a, b, c and 2 more")
local _, long = notify.words({ { name = "s", needs = ("x"):rep(500) } }, function(row) return row.name end, true)
same("a long question is cut", long, ("x"):rep(159) .. "…")

-- The command
local NASTY = [[-e "; do shell script "id" & '$(id)' `id` \074b> <b>&]]
local mac = notify.command("Darwin", "-title", NASTY)
same("on macOS the text is only an argument", mac[#mac], NASTY)
same("the title too, after the dashes", mac[#mac - 2] .. mac[#mac - 1], "---title")
local blank = notify.command("Darwin", "", "")
same("the script is always the same", table.concat(mac, "\n", 1, 8), table.concat(blank, "\n", 1, 8))
local linux = notify.command("Linux", "-title", NASTY)
same("on Linux options end before the text", table.concat(linux, " ", 1, 4), "notify-send --app-name=Rex -- -title")
same(
  "markup and escapes stay text",
  linux[5],
  [[-e "; do shell script "id" &amp; '$(id)' `id` \\074b&gt; &lt;b&gt;&amp;]]
)

-- Sending, with a made-up Rex
local function loaded(settings, results)
  local ran, logged = {}, 0
  local was = { exec = rex.exec, after = rex.after, log = rex.log }
  local before = { config.settings, config.shared.rows, config.shared.visible, config.MACHINES[1].seen_at }
  config.settings, config.shared.visible, config.MACHINES[1].seen_at = settings, false, START
  rex.after = function(_, run) run() end
  rex.log = function() logged = logged + 1 end
  rex.exec = function(argv)
    ran[#ran + 1] = argv[1]
    if argv[1] == "uname" then return { ok = true, stdout = "Linux\n" } end
    return results()
  end
  package.loaded["wip.announce"] = nil
  local announce = require("wip.announce")
  local row = { id = "x", block_id = "x", title = "t", machine = config.MACHINES[1], group = "working", updated = 0 }
  config.shared.rows = { row }
  announce.look()
  row.group, row.needs, row.updated = "needs", QUESTION, support.now + 5
  announce.look()
  local on = announce.on()
  package.loaded["wip.announce"] = nil
  rex.exec, rex.after, rex.log = was.exec, was.after, was.log
  config.settings, config.shared.rows, config.shared.visible, config.MACHINES[1].seen_at = unpack(before, 1, 4)
  return table.concat(ran, " ") .. " " .. logged .. " " .. tostring(on)
end
same("nothing runs without the setting", loaded({}, error), " 0 false")
same("one is sent", loaded({ notify = true }, function() return { ok = true } end), "uname notify-send 0 true")
same(
  "without notify-send it stops, with one line in the log",
  loaded({ notify = true }, function() return nil, "not found" end),
  "uname notify-send 1 false"
)
same(
  "and without a desktop",
  loaded({ notify = true }, function() return { ok = false, stderr = "no display" } end),
  "uname notify-send 1 false"
)
