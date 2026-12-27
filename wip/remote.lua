-- Running Lua on another machine, over SSH.
local config = require("wip.config")
local text = require("wip.text")

local settings = config.settings
local clean, decode = text.clean, text.decode

local function read_file(name)
  local r = assert(rex.exec({ "/bin/cat", settings.dir .. "/wip/" .. name }, { timeout = 5 }))
  return r.stdout
end

-- Text as a Lua expression that no character in it can break out of.
local function literal(text)
  return '(("'
    .. text:gsub(".", function(c) return ("%02x"):format(c:byte()) end)
    .. '"):gsub("..", function(h) return string.char(tonumber(h, 16)) end))'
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
    local r, err = rex.exec(machine.command, { stdin = script, timeout = 25 })
    local answer = r and r.ok and decode(r.stdout)
    if answer then return done(answer) end
    local text = clean(r and r.stderr)
    done(nil, r and r.timed_out and "it took too long" or text ~= "" and text or clean(err or "no answer"))
  end)
end

return {
  read_file = read_file,
  run_on = run_on,
}
