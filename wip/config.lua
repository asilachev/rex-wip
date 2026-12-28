-- The plugin's settings, and what its modules share.
local settings = require("wip.settings")
local M = {}

-- Every setting and its kind, or a list of kinds. A name that isn't here is reported, and
-- docs/settings.md explains each one.
local KNOWN = {
  dir = "string",
  name = "string",
  remotes = "table",
  refresh_seconds = "number",
  remote_refresh_seconds = "number",
  stale_days = "number",
  theme = { "string", "table" },
  theme_background = "boolean",
  colors = "table",
  notify = { "boolean", '"all"' },
  notify_text = "boolean",
}
-- Settings of earlier versions. They do nothing, and aren't a mistake.
local OLD = { demo = true }

M.settings, M.WRONG = settings.check(type(rex.settings) == "table" and rex.settings or {}, KNOWN, OLD)
M.KNOWN = KNOWN -- for the tests
M.settings.dir = M.settings.dir or rex.fs.home_dir() .. "/.config/rex/rex-wip"
M.FLAVOR = "asilachev.wip.dashboard"
M.PLUGIN = "asilachev.wip"
M.VERSION = "0.2.1" -- the latest one in CHANGELOG.md, which the tests check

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
    if type(remote) == "table" and type(remote.name) == "string" and type(remote.command) == "table" then
      M.MACHINES[#M.MACHINES + 1] = machine { name = remote.name, command = remote.command, remote = true, next = 0 }
    else
      M.WRONG[#M.WRONG + 1] = "In the Rex config, each of the remotes should be an SSH name"
    end
  end
end

return M
