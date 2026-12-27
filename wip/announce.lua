-- Sends a system notification when an agent starts to need you, if the setting asks for it.
local config = require("wip.config")
local text = require("wip.text")
local agents = require("wip.agents")
local notify = require("wip.notify")

local shared, settings = config.shared, config.settings
local wanted = not config.demo and notify.wanted(settings.notify) or nil
local state = notify.new_state()
local announce = {}

-- Whether agents are read while no dashboard is open.
function announce.on() return wanted ~= nil end

local system

-- One that can't be shown, such as on a server without a desktop, is the last one: from
-- then on nothing is read for them either, until the config is loaded again.
local function send(title, body)
  if not system then
    local r = rex.exec({ "uname", "-s" }, { timeout = 5 })
    system = r and r.ok and text.clean(r.stdout) or "unknown"
  end
  local r, err = rex.exec(notify.command(system, title, body), { timeout = 10 })
  if r and (r.ok or r.timed_out) or not wanted then return end
  wanted = nil
  local why = text.clean(r and r.stderr or err)
  rex.log("warn", "rex-wip: notifications are off, since one could not be shown: " .. why)
end

-- Called after every reading.
function announce.look()
  if not wanted then return end
  local rows = notify.check(state, {
    rows = shared.rows,
    machines = config.MACHINES,
    front = shared.front,
    visible = shared.visible,
    now = rex.time.now(),
  }, wanted)
  if not rows then return end
  local title, body = notify.words(
    rows,
    function(row) return agents.name_of(shared.rows, row) end,
    settings.notify_text ~= false
  )
  rex.after(0, function() send(title, body) end) -- so that no reading waits for it
end

return announce
