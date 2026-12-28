-- What the dashboard can't read or doesn't understand, so that a calm list means calm agents.
-- An agent that has just started has nothing written yet, and files are read while they're
-- being written, so a gap counts only when it lasts.
local config = require("wip.config")
local style = require("wip.style")

local shared, MACHINES = config.shared, config.MACHINES
local PATIENCE = 20

-- States that come after some work, which Claude Code writes down.
local WORKED = { working = true, blocked = true, done = true, error = true }

-- Whether something Claude Code should have written about an agent is missing or unknown.
local function is_lost(row, c)
  if c.elsewhere then return false end
  if not c.found or c.odd then return true end
  -- After /clear the state is still that of the conversation before.
  if c.fresh and row.state ~= "working" then return false end
  if not c.size then return WORKED[row.state] or false end
  return row.state == "done" and not c.known
end

local function lasts(holder, bad, now)
  holder.bad_since = bad and (holder.bad_since or now) or nil
  return bad and now - holder.bad_since >= PATIENCE
end

-- Looks at a machine that has just been read. blind: its Rex didn't say what runs in any tab.
local function look(machine, rows, blind, now)
  local lost, all = 0, 0
  for _, row in ipairs(rows) do
    if row.app == "claude-code" and row.pid > 0 then
      local c = machine.claude[tostring(row.pid)] or {}
      all = all + 1
      if lasts(c, is_lost(row, c), now) then lost = lost + 1 end
    end
  end
  machine.trouble = nil
  if machine.elsewhere then
    machine.trouble = ("No summaries from %s: its command runs here, not there. Use its SSH name"):format(machine.name)
  elseif lasts(machine, blind or false, now) then
    machine.trouble = ("Rex on %s doesn't say what runs in its tabs, so agents may be missing. "):format(machine.name)
      .. (machine.remote and "It needs Rex 1.0 or later" or "The dashboard needs Rex Server 1.1")
  elseif lost > 0 then
    machine.trouble = ("Can't read Claude Code's files%s on %s, so summaries and questions may be missing"):format(
      lost < all and (" for %d of %d agents"):format(lost, all) or "",
      machine.name
    )
  end
end

-- The one problem the footer has room for, the worst first.
local function worst()
  if shared.failed then return shared.failed end
  for _, machine in ipairs(MACHINES) do
    if machine.trouble then return machine.trouble end
  end
  local wrong = config.WRONG
  if #wrong > 0 then return wrong[1] .. (#wrong > 1 and (", and %d more"):format(#wrong - 1) or "") end
  return style.problem
end

return {
  look = look,
  worst = worst,
}
