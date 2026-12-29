-- Run the two Rex CLI scripts with a made-up host. Only the session command
-- can see the reader output, so listing the host's tabs alone won't pass.
local same = require("test.support").same
local real = rex
-- The timer and actions share caches and the dashboard's machine list.
local saved = {}
for name, module in pairs(package.loaded) do
  if name:match("^wip%.") then
    saved[name], package.loaded[name] = module, nil
  end
end
local custom = { "wrapper", "demo" }
local sessions = { { session_id = "first" } }
local result = { ok = true, output = "scan" }
local calls = 0
local payload, shell, outer

-- Feed the shell through a file so the fixture itself can exceed the argument
-- limit. Descriptor 5 lets us compare exactly what the fake Rex read on stdin.
local function run_shell(command, env)
  local path = os.tmpname()
  local file = assert(io.open(path, "w"))
  for name, value in pairs(env) do
    file:write("export ", name, "='", value:gsub("'", "'\\''"), "'\n")
  end
  file:write(
    [[
exec 5>&1
rex() {
  cat >&5
  if env | grep -q '^WIP_SCRIPT_'; then echo leaked >&2; return 1; fi
  echo warning >&2
  ]],
    shell,
    "\n}\n(\n",
    command,
    "\n) && echo success\n"
  )
  file:close()
  local pipe = assert(io.popen("/bin/sh '" .. path .. "'"))
  local output = pipe:read("*a")
  pipe:close()
  os.remove(path)
  same("the host reads the complete script byte for byte", output:sub(1, #payload) == payload, true)
  output = output:sub(#payload + 1)
  return { ok = output:find("success\n$") ~= nil, output = output:gsub("success\n$", ""):gsub("%s+$", "") }
end

local function on_host(argv, opts)
  calls = calls + 1
  same("the remote CLI reads stdin", argv[3]:find("rex do -", 1, true) ~= nil, true)

  for _, part in pairs(opts.env) do
    same("each environment entry fits", #part < 128 * 1024, true)
    same("chunks start at a UTF-8 boundary", part:find("^[\128-\191]"), nil)
  end
  same("the script stays out of remote argv", table.concat(argv):find("fixture()", 1, true), nil)
  if shell then return run_shell(argv[3], opts.env) end
  if not result then return nil, "host.lua:4: offline" end
  return result
end
local function cli(argv, opts)
  same("registered host", table.concat(argv, " ", 1, 3), "rex -S build-box")
  if opts.stdin then
    payload = opts.stdin
    same("the current session", argv[#argv - 2], sessions[1].session_id)
    same("the script stays out of local argv", table.concat(argv):find("fixture()", 1, true), nil)
    if outer then
      calls = calls + 1
      return outer
    end
  end
  local chunk = assert((loadstring or load)("local rex, io, print = ...\n" .. argv[#argv]))
  local api = { call = function() return { sessions = sessions } end, exec = { session = on_host } }
  local output
  local ok, err = pcall(chunk, api, { read = function() return opts.stdin end }, function(s) output = s end)
  return { ok = ok, stdout = output, stderr = err }
end
rex = setmetatable({
  settings = {
    remotes = {
      "box",
      { name = "box" },
      { name = "box", transport = "ssh" },
      { name = "custom", command = custom },
      { name = "build-box", transport = "rex" },
      { name = "bad", transport = "other" },
      { name = "bad", command = custom, transport = "ssh" },
    },
  },
  after = function(_, f) f() end,
  exec = cli,
  json = {
    encode = function() return "{}" end,
    decode = function(s)
      if s == "scan" then return { codex = "7\tfile\t/demo/log\n7\tfolder\tshop\n7\tprompt\task\n" } end
      if s == "ask" then return { payload = { message = "Fix checkout" } } end
    end,
  },
}, { __index = real })
local config = require("wip.config")
local machines = config.MACHINES
same("invalid transports are skipped", #machines, 6)
same("unknown and conflicting transports are reported", #config.WRONG, 2)
for i = 2, 4 do
  same(
    "SSH form " .. i,
    table.concat(machines[i].command, " "),
    "ssh -o BatchMode=yes -o ConnectTimeout=8 box rex do -"
  )
end
same("custom command passes through", machines[5].command, custom)
local machine = machines[6]
config.MACHINES, config.WRONG = { machines[1], machine }, {}
local remote = require("wip.remote")
local readers = require("wip.readers")
local agents = require("wip.agents")
machine.gather, machine.prompt, machine.tabs = "", "", ""
local function run()
  local answer, problem
  remote.run_on(machine, {}, "fixture()", function(a, e)
    answer, problem = a, e
  end)
  return answer, problem
end
local answer = assert(run())
local row = { pid = 7, app = "codex", title = "Checkout | shop", tab = { name = "Demo" } }
local function summary(printed)
  readers.read(readers.LIST[1], machine, { row }, printed)
  agents.publish(machine, { row }, 1)
  return row.summary
end
same("remote prompt replaces the title", summary(answer.codex), "Fix checkout")
same("folder from the remote file", row.folder, "shop")
same("title alone without a matching file", summary(""), "Checkout | shop")
same("no inferred folder from the title", row.folder, nil)

sessions = { { session_id = "second" } }
result.truncated = true
local response, problem = run()
same("even valid JSON is ignored after truncation", response, nil)
same("truncation omits the bridge location", problem, "Remote response was truncated")
result.truncated, result.timed_out = nil, true
response, problem = run()
same("a timed out operation fails", response, nil)
same("timeout omits the bridge location", problem, "Remote command timed out")
result = { ok = true, output = "partial" }
same("a malformed answer fails", run(), nil)
same("ambiguous results never trigger retries", calls, 4)

outer = { ok = true, stdout = "scan", truncated = true }
same("a truncated CLI response fails even with valid JSON", run(), nil)
outer.truncated, outer.timed_out = nil, true
same("a timed out CLI response fails even with valid JSON", run(), nil)
same("no retry after a CLI failure", calls, 6)
outer = nil

shell = "echo scan"
-- Put the first byte of a multibyte character at the end of the first 64 KiB.
local prefix = "local gather = (function()\n"
machine.gather = string.rep("x", 65535 - #prefix) .. "€" .. string.rep("y", 85000) .. "'$"
same("warnings leave the response intact for a large script", run() ~= nil, true)
machine.gather = ""
shell = "echo partial; echo offline >&2; return 1"
local _, failure = run()
same("failure includes only the host diagnostic", failure, "warning offline")
shell = nil
result = { ok = false, output = "" }
_, failure = run()
same("a silent failure omits the bridge location", failure, "Remote command failed")
result = nil
_, failure = run()
same("a session failure preserves the host location", failure, "host.lua:4: offline")
local before = calls
sessions = {}
local actions = require("wip.actions")
local shared = config.shared
row.id, row.tab.window_id, row.updated, row.background = "demo", "tab", 1, {}
actions.deliver(row, "draft")
same("a missing target definitely received no reply", shared.note, "Not sent: Demo is no longer running.")
same("an unsent reply stays a draft", shared.drafts[row.id], "draft")
shared.note = nil
actions.choose(row, {}, 1)
same("a missing target definitely received no choice", shared.note, "Not sent: Demo is no longer running.")
actions.close_tab(row, {})
same("a missing tab is already closed", shared.note, "Demo was closed already.")
same("the closed tab disappears", #machine.rows, 0)

-- Drive the real timer with the local scan busy and local file access stubbed.
local tick
rex.every = function(_, f) tick = f end
rex.exec = function(argv, opts)
  if argv[1] == "rex" then return cli(argv, opts) end
  return { ok = true, stdout = "" }
end
shared.busy, shared.wanted = true, rex.time.now()
dofile("wip/scan.lua")
machine.rows, machine.front = { row }, { demo = true }
sessions = nil
tick()
same("a failed session lookup keeps the old agent", machine.rows[1], row)
same("the old agent stays on the dashboard", shared.rows[1], row)
same("a missing list reports a scan failure", machine.problem ~= nil, true)
same("failed scans back off", machine.next, rex.time.now() + 30)
sessions, machine.next = {}, 0
tick()
same("an empty host reports zero sessions", machine.sessions, 0)
same("the next successful scan clears the error", machine.problem, nil)
same("an empty scan clears old agents", #machine.rows, 0)
same("the empty host disappears from the dashboard list", #shared.rows, 0)
same("an empty scan clears old metadata", next(machine.claude), nil)
same("an empty scan clears the foreground tabs", next(machine.front), nil)
same("an empty host keeps its usual refresh interval", machine.next, rex.time.now() + config.REMOTE_REFRESH)
same("no execution without a session", calls, before)
rex = real
for name in pairs(package.loaded) do
  if name:match("^wip%.") then package.loaded[name] = nil end
end
for name, module in pairs(saved) do
  package.loaded[name] = module
end
