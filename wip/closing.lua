-- Whether a row's tab may be closed from the dashboard, and the words that ask for it.
local agents = require("wip.agents")

local SHELLS = require("wip.gather").SHELLS
local closing = {}

local function in_tab(rows, row)
  local out = {}
  for _, other in ipairs(rows) do
    if other.machine == row.machine and other.tab and other.tab.window_id == row.tab.window_id then
      out[#out + 1] = other
    end
  end
  return out
end

-- Why the tab can't be closed, or nil when it can.
function closing.refusal(rows, row)
  if not row.tab or not row.tab.window_id then return "This agent isn't in a tab." end
  for _, other in ipairs(in_tab(rows, row)) do
    if other.group ~= "quiet" or other.state == "working" or other.state == "blocked" or #other.background > 0 then
      return other == row and "Only a quiet tab can be closed from here."
        or "Another agent in this tab is at work or needs you."
    end
    -- It may have started to work since the last look.
    if other.silent then return "An agent in this tab doesn't tell Rex whether it works. Close it there." end
  end
  if not row.look then return "What runs in this tab can't be read, so it can't be closed from here." end
  if row.look.own then return "The dashboard is open in this tab." end
  if row.look.busy then return "Something in this tab is at work or needs you." end
end

-- What closes along with the agent, or what runs in a tab without one: "right: node, shell".
local function others(rows, row)
  local names, out = {}, {}
  for _, other in ipairs(in_tab(rows, row)) do
    if not other.other then names[other.block_id] = agents.name_of(rows, other) end
  end
  for _, pane in ipairs(row.tab.panes or {}) do
    if row.other or pane.block_id ~= row.block_id then
      local runs = row.look.runs[pane.block_id]
      local name = names[pane.block_id]
        or (runs == nil or runs == "" or SHELLS[runs]) and (runs and "shell" or "something else")
        or runs
      local place = pane.place and ", " .. pane.place -- name_of adds it when agents share a tab
      if place and name:sub(-#place) == place then name = name:sub(1, -#place - 1) end
      out[#out + 1] = (pane.place and pane.place .. ": " or "") .. name .. (pane.hidden and " (hidden)" or "")
    end
  end
  return table.concat(out, ", ")
end

function closing.question(rows, row)
  local text = "Close this tab? " .. agents.name_of(rows, row) .. ", tab " .. row.tab.number
  if row.machine.remote then text = text .. " on " .. row.machine.name end
  local more = others(rows, row)
  if more == "" then return text .. "." end
  return text .. (row.other and ". Running in it: " or ". This closes too: ") .. more .. "."
end

return closing
