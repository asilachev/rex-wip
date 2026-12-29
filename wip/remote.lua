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

-- exec.session has no stdin. Linux limits each environment string individually,
-- so split at UTF-8 boundaries. Only generated variable names go into shell code.
local BRIDGE = [=[
local script = io.read("*a")
local env, names, values = {}, {}, {}
local pos = 1
while pos <= #script do
  local next_pos = script:find("[^\128-\191]", pos + 65536) or #script + 1
  local name = "WIP_SCRIPT_" .. (#names + 1)
  env[name] = script:sub(pos, next_pos - 1)
  names[#names + 1] = name
  values[#values + 1] = '"$' .. name .. '"'
  pos = next_pos
end

-- The session terminal combines stdout and stderr. Keep warnings out of the
-- JSON and return only the diagnostic on failure, never partial agent output.
local command = ("set -u\nset -- %s\nunset %s\n"):format(table.concat(values, " "), table.concat(names, " ")) .. [[
err=$(mktemp) || exit 1
# Unlink before running Rex so even a killed command leaves no diagnostic file.
exec 3<"$err" 4>"$err"
rm -f "$err" || exit 1
if out=$(printf %s "$@" | rex do - 2>&4); then
  printf '%s\n' "$out"
else
  head -c 1024 <&3
  exit 1
fi
]]
local r, err = rex.exec.session({ "/bin/sh", "-c", command }, { env = env, timeout = 22 })
-- Level zero keeps the bridge's -e line number out of host diagnostics.
if not r then error(err or "Remote command failed", 0) end
if r.timed_out then error("Remote command timed out", 0) end
if r.truncated then error("Remote response was truncated", 0) end
if not r.ok then error(r.output and r.output ~= "" and r.output or "Remote command failed", 0) end
print(r.output)
]=]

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
local function run_on(machine, data, code, done, empty_scan)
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
        -- No command ran. For actions the target is definitely gone.
        return done(empty_scan or { result = "gone", err = "No Rex sessions on this host" })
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
