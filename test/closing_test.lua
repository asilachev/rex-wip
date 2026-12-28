-- Closing a quiet tab: what may be closed, the question, the second key and the last check.
local support = require("test.support")
local same, now = support.same, support.now
local agents = require("wip.agents")
local config = require("wip.config")
local control = require("wip.control")
local gather = require("wip.gather")
local screen = require("wip.screen")
local tabs = require("wip.tabs")

local shared, here = config.shared, config.MACHINES[1]
shared.refresh = agents.rebuild

-- On the agent's machine
local windows, process, status, closed
local function block(id, creator) return { block_id = id, creator_name = creator or "com.superlogical.terminal" } end
local function reset()
  windows = { { window_id = "w1", layers = { { blocks = { block("a"), block("b") } } } } }
  process = { a = { foreground = { pid = 5, name = "claude" } }, b = { foreground = { pid = 6, name = "node" } } }
  status = { a = { records = { { state = "done", updated_at = 7, owner = { pid = 5 } } } }, b = { records = {} } }
  closed = {}
end
local asks = {
  clean = gather.clean,
  ask = function(_, id, what) return (what == "process" and process or status)[id] end,
}
local real_call = rex.call
rex.call = function(method, data)
  if method == "session.view" then return { windows = windows } end
  closed[#closed + 1] = method .. " " .. tostring(data.window_id)
  return { revision = 1 }
end
local function close(change, window_id)
  reset()
  local row = { state = "done", session_id = "s", tab = { window_id = "w1" } }
  tabs.attach(asks, { row })
  if change then change() end
  local got = tabs.close(asks, { session_id = "s", window_id = window_id or "w1", mark = row.look and row.look.mark })
  return got.result .. ": " .. table.concat(closed, ", ")
end
same("a tab that's the same is closed", close(), "closed: session.close_window w1")
same("one whose agent started working stays", close(function() status.a.records[1].state = "working" end), "changed: ")
same("so does one whose agent asks", close(function() status.a.records[1].state = "blocked" end), "changed: ")
same(
  "or runs a background task",
  close(function() status.a.records[2] = { id = "task", state = "working", updated_at = 7 } end),
  "changed: "
)
same("or finished something since", close(function() status.a.records[1].updated_at = 8 end), "changed: ")
same("or where another program runs", close(function() process.b.foreground = { pid = 9, name = "psql" } end), "changed: ")
same("or with a new pane", close(function() table.insert(windows[1].layers[1].blocks, block("a2", "x")) end), "changed: ")
same("or a pane less", close(function() table.remove(windows[1].layers[1].blocks) end), "changed: ")
same("or with a pane that can't be read", close(function() process.b = nil end), "changed: ")
same(
  "or with a dashboard over it",
  close(function() windows[1].layers[2] = { blocks = { block("d", "asilachev.wip") } } end),
  "changed: "
)
same("a tab that's gone closes no other", close(function() windows = {} end), "gone: ")
same("nor does one without an ID, which would be the tab in front", close(nil, ""), "gone: ")
reset()
windows[1].layers[2] = { blocks = { block("d", "asilachev.wip") } }
local mine = { state = "done", session_id = "s", tab = { window_id = "w1" } }
tabs.attach(asks, { mine })
same(
  "even an unchanged tab with a dashboard stays",
  tabs.close(asks, { session_id = "s", window_id = "w1", mark = mine.look.mark }).result,
  "changed"
)
rex.call = real_call

-- In the dashboard
local function agent(key, fields)
  local row = {
    key = key,
    pid = 1,
    title = key,
    app = "claude-code",
    msg = "",
    state = "done",
    updated = now - 60,
    background = {},
    block_id = key,
    session_id = "s",
    tab = { window_id = "w-" .. key, number = 4, name = key, panes = { { block_id = key } } },
    look = { mark = "as it was", runs = { [key] = "claude" } },
  }
  for k, v in pairs(fields or {}) do
    row[k] = v
  end
  return row
end
local self
local function draw(width)
  local out = {}
  screen.draw(self, {
    width = width or 140,
    height = 40,
    print = function(_, _, _, ...) out[#out + 1] = table.concat { ... } end,
  })
  return table.concat(out, "\n")
end
local function list(rows)
  here.claude = {}
  agents.publish(here, rows, now)
  agents.rebuild()
end
local function start(...)
  shared.outbox, shared.answered, shared.note, shared.jump = {}, {}, nil, nil
  self = { all = {}, rows = {}, places = {}, top = 0, beat = 0, down = 0, options = {}, redraw = function() end }
  list { ... }
  control.sync(self)
  self.selected = select(1, ...).key
  draw()
end
local function press(...)
  for _, key in ipairs { ... } do
    control.press(self, { key = key, text = key })
    draw()
  end
end
local function asked()
  local out = {}
  for i, o in ipairs(shared.outbox) do
    out[i] = o.row.key .. " " .. tostring(o.close)
  end
  return table.concat(out, ", ")
end

start(agent("docs"))
same("the version is in the footer", draw():find("v" .. config.VERSION, 1, true) ~= nil, true)
press("x")
same("x closes nothing", asked(), "")
same("it asks", self.closing.question, "Close this tab? docs, tab 4.")
same("in the footer", draw():find("Close this tab? docs, tab 4.", 1, true) ~= nil, true)
press("y")
same("y closes it", asked(), "docs as it was")
start(agent("docs"))
press("y")
same("y alone closes nothing", asked(), "")
for _, key in ipairs { "Y", "n", "x", "enter", "esc", "space", "down", "1", "shift+y" } do
  start(agent("docs"), agent("other"))
  press("x", key)
  same(key .. " keeps it", asked() .. tostring(self.typing) .. tostring(shared.jump), "nilnil")
  press("y")
  same("and so does a y after " .. key, asked(), "")
end
start(agent("docs"))
control.press(self, { key = "x", text = "x" })
control.press(self, { key = "y", text = "y" })
same("y counts only once the question was on screen", asked(), "")
start(agent("docs"))
press("x")
self.closing.question = ("a long question "):rep(200)
draw(40)
control.press(self, { key = "y", text = "y" })
same("and only when all of it fits", asked(), "")

local function refused(what, fields, why)
  start(agent("docs", fields))
  press("x", "y")
  same(what .. " can't be closed", asked() .. "|" .. tostring(shared.note), "|" .. why)
end
local QUIET = "Only a quiet tab can be closed from here."
refused("an agent at work", { state = "working" }, QUIET)
refused("one that waits for a choice", { state = "blocked" }, QUIET)
refused("one with a background task", { background = { "Building" } }, QUIET)
refused("a tab that couldn't be read", { look = false }, "What runs in this tab can't be read, so it can't be closed from here.")
refused("the dashboard's own tab", { look = { own = true, runs = {}, mark = "" } }, "The dashboard is open in this tab.")
refused("an agent without a tab", { tab = false }, "This agent isn't in a tab.")

local shared_tab = {
  window_id = "w",
  number = 2,
  name = "docs",
  panes = {
    { block_id = "docs", place = "left" },
    { block_id = "helper", place = "top right" },
    { block_id = "sh", place = "bottom right", hidden = true },
    { block_id = "srv" },
  },
}
local look = { mark = "m", runs = { docs = "claude", helper = "claude", sh = "zsh", srv = "node" } }
local helper = { tab = shared_tab, look = look }
start(agent("docs", { tab = shared_tab, look = look }), agent("helper", helper))
press("x")
same(
  "the question names everything else that would close",
  self.closing.question,
  "Close this tab? docs, left, tab 2. This closes too: top right: docs, bottom right: shell (hidden), node."
)
look.runs.srv = ""
start(agent("docs", { tab = shared_tab, look = look }), agent("helper", helper))
self.selected = "docs"
press("x")
same("a program without a name isn't called a shell", self.closing.question:match("%(hidden%), (.*)"), "something else.")
helper.state = "working"
start(agent("docs", { tab = shared_tab, look = look }), agent("helper", helper))
self.selected = "docs"
press("x", "y")
same("another agent at work keeps the tab", asked() .. shared.note, "Another agent in this tab is at work or needs you.")
start(agent("logs", { other = true, state = false, look = { mark = "m", runs = { logs = "btop" } } }))
press("x")
same("a tab without an agent says what runs in it", self.closing.question, "Close this tab? logs, tab 4. Running in it: btop.")
press("y")
same("and closes the same way", asked(), "logs m")

start(agent("docs"))
press("x")
list { agent("docs", { state = "working" }) }
press("y")
same("an agent that starts working while you're asked stays", asked(), "")
same("and you're told", shared.note, "Something changed in that tab, so it stays open.")
start(agent("docs"))
press("x")
list { agent("docs", { look = { mark = "other", runs = {} } }) }
press("y")
same("and so does a tab that changed", asked(), "")
start(agent("a"), agent("b"), agent("c"))
self.selected = "b"
press("x", "y")
same("the selection moves to the next one", self.selected, "c")
