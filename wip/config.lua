-- The plugin's settings, and what its modules share.
local M = {}

M.settings = type(rex.settings) == "table" and rex.settings or {}
M.FLAVOR = "asilachev.wip.dashboard"
M.PLUGIN = "asilachev.wip"

-- Made-up agents, only while scripts/shots.sh takes the screenshots: it adds wip/demo.lua
-- in its container. An installed dashboard has no such module.
local found, demo = pcall(require, "wip.demo")
if not found and not tostring(demo):find("not found", 1, true) then error(demo) end
M.demo = found and demo or nil

M.REFRESH = M.demo and 0.5 or tonumber(M.settings.refresh_seconds) or 5
M.REMOTE_REFRESH = tonumber(M.settings.remote_refresh_seconds) or 10
-- While no dashboard is open, and only when `notify` is on.
M.AWAY_REFRESH = math.max(15, M.REFRESH)
M.AWAY_REMOTE_REFRESH = math.max(60, M.REMOTE_REFRESH)
M.STALE = (tonumber(M.settings.stale_days) or 2) * 86400

-- What every open dashboard shows. A plugin timer fills it, because a block may
-- only reach its own session and a plugin timer may reach them all.
--   seen: the time of each agent's last change you've looked at
--   drafts, answered: replies not sent yet, and replies just sent
--   every: seconds between two readings of CPU use
M.shared = {
  rows = {},
  front = {},
  version = 0,
  wanted = 0,
  outbox = {},
  every = 5,
  seen = {},
  drafts = {},
  answered = {},
  pulse = {},
  was = {},
}

-- Shows a line at the bottom of the dashboards for a while.
function M.shared.say(text, bad)
  local shared = M.shared
  shared.note, shared.note_bad, shared.note_until = text, bad, rex.time.now() + (bad and 15 or 5)
end

-- This machine, then the others in settings.remotes: an SSH host each, or
-- { name = "...", command = { ... } } with a command that runs a Lua script from stdin.
local function machine(fields)
  fields.rows, fields.claude, fields.front = {}, {}, {}
  return fields
end

M.MACHINES = { machine { name = M.settings.name or "This Mac" } }
if M.demo then
  M.MACHINES[2] = machine { name = "build-box", remote = true, seen_at = 0 }
else
  for _, remote in ipairs(M.settings.remotes or {}) do
    if type(remote) == "string" then
      remote = {
        name = remote,
        command = { "ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=8", remote, "rex do -" },
      }
    end
    M.MACHINES[#M.MACHINES + 1] = machine { name = remote.name, command = remote.command, remote = true, next = 0 }
  end
end

return M
