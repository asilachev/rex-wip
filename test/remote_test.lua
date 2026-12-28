-- Run the two Rex CLI scripts with a made-up host. Only the session command
-- can see the reader output, so listing the host's tabs alone won't pass.
local same = require("test.support").same
local remote = require("wip.remote")
local readers = require("wip.readers")
local agents = require("wip.agents")
local real = rex
local custom = { "wrapper", "demo" }
local sessions = { { session_id = "first" } }
local result = { ok = true, output = "scan" }
local calls = 0
local payload, shell
local function on_host(argv, opts)
  calls = calls + 1
  same("the remote CLI reads stdin", argv[3]:find("rex do -", 1, true) ~= nil, true)
  local parts = {}
  for name, part in pairs(opts.env) do
    same("each environment entry fits", #part < 128 * 1024, true)
    parts[tonumber(name:match("^WIP_SCRIPT_(%d+)$"))] = part
  end
  same("the script reaches the session intact", table.concat(parts) == payload, true)
  same("the script stays out of remote argv", table.concat(argv):find("fixture()", 1, true), nil)
  if shell then
    -- Exercise the actual redirections with a stand-in for the host CLI.
    local fake = "rex() { cat >/dev/null; echo warning >&2; " .. shell .. "; }\nWIP_SCRIPT_1=test\n"
    local pipe = assert(io.popen(fake .. "(\n" .. argv[3] .. "\n) && echo success"))
    local output = pipe:read("*a")
    pipe:close()
    return { ok = output:find("success\n$") ~= nil, output = output:gsub("success\n$", ""):gsub("%s+$", "") }
  end
  return result
end
local function cli(argv, opts)
  same("registered host", table.concat(argv, " ", 1, 3), "rex -S build-box")
  if opts.stdin then
    payload = opts.stdin
    same("the current session", argv[#argv - 2], sessions[1].session_id)
    same("the script stays out of local argv", table.concat(argv):find("fixture()", 1, true), nil)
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
local config = assert(loadfile("wip/config.lua"))()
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
machine.gather, machine.prompt, machine.tabs = "", "", ""
local function run(data)
  local answer, problem
  remote.run_on(machine, data or {}, "fixture()", function(a, e)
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
same("even valid JSON is ignored after truncation", run(), nil)
result.truncated, result.timed_out = nil, true
same("a timed out operation fails", run(), nil)
result = { ok = true, output = "partial" }
same("a malformed answer fails", run(), nil)
same("ambiguous results never trigger retries", calls, 4)

result = { ok = true, output = "scan" }
machine.gather = string.rep("x", 150000)
same("a script larger than 128 KiB reaches the host", run() ~= nil, true)
machine.gather = ""
shell = "echo scan"
same("a warning on stderr leaves the JSON intact", run() ~= nil, true)
shell = "echo partial; echo offline >&2; return 1"
local _, failure = run()
same("failure includes the host diagnostic", failure:find("offline", 1, true) ~= nil, true)
same("failure excludes partial stdout", failure:find("partial", 1, true), nil)
shell = nil
local before = calls
sessions = {}
local empty = assert(run { readers = {} })
same("an empty host reports zero sessions", empty.sessions, 0)
agents.read_recaps(machine, empty.rows, empty.recaps)
agents.publish(machine, empty.rows, 2)
same("an empty scan clears old agents", #machine.rows, 0)
same("an empty scan clears old metadata", next(machine.claude), nil)
local _, problem = run()
same("actions still fail without a session", problem:find("No Rex sessions", 1, true) ~= nil, true)
sessions = nil
same("a missing list is not an empty scan", run { readers = {} }, nil)
same("no execution without a session", calls, before)
rex = real
