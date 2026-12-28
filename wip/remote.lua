-- Running Lua on another machine.
local config = require("wip.config")
local text = require("wip.text")

local settings = config.settings
local clean, decode = text.clean, text.decode

local function read_file(name)
  local r = assert(rex.exec({ "/bin/cat", settings.dir .. "/wip/" .. name }, { timeout = 5 }))
  return r.stdout
end

-- The shell scripts, kept until one changes on disk. Rex restarts a plugin only when its Lua or
-- its settings change, so an update of a script alone wouldn't be seen (#23).
local scripts, sums = {}, nil
local function script(name)
  scripts[name] = scripts[name] or read_file(name)
  return scripts[name]
end
local function check_scripts()
  local r = rex.exec({ "/bin/sh", "-c", 'cksum "$1"/wip/*.sh', "sh", settings.dir }, { timeout = 5 })
  if r and r.ok and r.stdout ~= sums then
    scripts, sums = {}, r.stdout
  end
end

-- Text as a Lua expression that no character in it can break out of.
local function literal(text)
  return '(("'
    .. text:gsub(".", function(c) return ("%02x"):format(c:byte()) end)
    .. '"):gsub("..", function(h) return string.char(tonumber(h, 16)) end))'
end

-- A plain rex -S host do runs Lua here. Pick a current session for exec.session
-- on every call. It only provides the host. The script still targets its own IDs.
local SESSION = [[
local list, err = rex.call("session.list", {})
assert(list, err)
local first = assert(list.sessions, "Missing Rex session list")[1]
print(first and assert(first.session_id) or "empty")
]]

-- exec.session has no stdin. Hand the script to the shell through its environment,
-- then pipe it to Rex without putting replies in argv or exporting them to readers.
local BRIDGE = [[
local r, err = rex.exec.session({
  "/bin/sh", "-c", 'script=$WIP_SCRIPT; unset WIP_SCRIPT; printf %s "$script" | rex do -',
}, { env = { WIP_SCRIPT = io.read("*a") }, timeout = 22 })
assert(r, err)
assert(not r.timed_out, "Remote command timed out")
assert(not r.truncated, "Remote response was truncated")
assert(r.ok, "Remote command failed")
print(r.output)
]]

local function execute(argv, stdin, timeout)
  local r, err = rex.exec(argv, { stdin = stdin, timeout = timeout })
  if r and r.timed_out then return nil, "it took too long" end
  if r and r.truncated then return nil, "response was truncated" end
  if r and r.ok then return r.stdout end
  local problem = clean(r and r.stderr)
  return nil, problem ~= "" and problem or clean(err or "no answer")
end

-- Runs Lua on another machine. done gets what it printed, as a table, or nil and
-- what went wrong. It has a timer of its own, so nothing else waits for it.
local function run_on(machine, data, code, done)
  rex.after(0, function()
    machine.gather = machine.gather or read_file("gather.lua")
    machine.prompt = machine.prompt or read_file("prompt.lua")
    machine.tabs = machine.tabs or read_file("tabs.lua")
    local script = "local gather = (function()\n"
      .. machine.gather
      .. "\nend)()\nlocal prompt = (function()\n"
      .. machine.prompt
      .. "\nend)()\nlocal tabs = (function()\n"
      .. machine.tabs
      .. "\nend)()\n"
      .. "local data = rex.json.decode("
      .. literal(rex.json.encode(data))
      .. ")\n"
      .. code
    local command = machine.command
    if machine.transport == "rex" then
      local session, err = execute({ "rex", "-S", machine.name, "do", "-e", SESSION }, nil, 8)
      if not session then return done(nil, err) end
      local id = session:match("^%s*(%S+)%s*$")
      if id == "empty" then
        -- Only scans carry readers. Publish an empty snapshot to clear stale rows.
        if data.readers then return done { rows = {}, sessions = 0, recaps = "" } end
        return done(nil, "No Rex sessions on this host")
      end
      if not id then return done(nil, "no Rex session ID") end
      command = { "rex", "-S", machine.name, "--timeout", "24s", "do", "-s", id, "-e", BRIDGE }
    end
    local output, err = execute(command, script, 25)
    local answer = output and decode(output)
    if answer then return done(answer) end
    done(nil, err or "invalid response")
  end)
end

return {
  script = script,
  check_scripts = check_scripts,
  run_on = run_on,
}
