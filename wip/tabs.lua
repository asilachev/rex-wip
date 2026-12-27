-- Says what runs in a tab, and closes it if that's still what runs there. Like
-- gather.lua, this file also runs on the other machines: it may use only what
-- Rex 1.0 has, and must not print.
--
-- Closing ends every program in the tab. So a tab is closed only when all of it can
-- be read, nothing in it works or waits, and it's the same as when you were asked.
local tabs = {}

local TERMINAL, DASHBOARD = "com.superlogical.terminal", "asilachev.wip"

-- One tab as Rex has it now, or nil if a part of it can't be read:
--   own: a dashboard is in it; busy: something in it works or waits for an answer
--   runs: what runs in each pane, by block; mark: all of this as text, to compare with later
function tabs.look(gather, session_id, window)
  local found, marks = { runs = {} }, {}
  for _, layer in ipairs(window.layers or {}) do
    for _, block in ipairs(layer.blocks or {}) do
      local id, mark = block.block_id, tostring(block.creator_name)
      if not id then return nil end
      if block.creator_name == DASHBOARD then
        found.own = true
      elseif block.creator_name == TERMINAL then
        local p, status = gather.ask(session_id, id, "process"), gather.ask(session_id, id, "program_status")
        if not p or not status then return nil end
        local front = p.foreground or p.child or {}
        found.runs[id] = gather.clean(front.name)
        mark = tostring(front.pid) .. " " .. found.runs[id]
        for _, r in ipairs(status.records or {}) do
          if r.state == "working" or r.state == "blocked" then found.busy = true end
          mark = table.concat({ mark, r.id or "", r.state, r.owner and r.owner.pid or "", r.updated_at }, " ")
        end
      else
        found.runs[id] = gather.clean(block.label)
      end
      marks[#marks + 1] = id .. " " .. mark
    end
  end
  if #marks == 0 then return nil end
  table.sort(marks)
  found.mark = table.concat(marks, "\n")
  return found
end

local function window_of(session_id, window_id)
  local view = rex.call("session.view", { session_id = session_id })
  for _, window in ipairs(view and view.windows or {}) do
    if window.window_id == window_id then return window end
  end
end

-- Adds what runs in its tab to every row that might be closed.
function tabs.attach(gather, rows)
  local views, seen = {}, {}
  for _, row in ipairs(rows) do
    local id = row.tab and row.tab.window_id
    if id and row.state ~= "working" and row.state ~= "blocked" then
      if not seen[id] then
        if not views[row.session_id] then
          views[row.session_id] = rex.call("session.view", { session_id = row.session_id }) or {}
        end
        for _, window in ipairs(views[row.session_id].windows or {}) do
          if window.window_id == id then seen[id] = tabs.look(gather, row.session_id, window) end
        end
      end
      row.look = seen[id]
    end
  end
end

-- Closes a tab, if it's still as it was. data: session_id, window_id and mark.
function tabs.close(gather, data)
  -- Without a window Rex would close the one in front.
  if type(data.window_id) ~= "string" or data.window_id == "" then return { result = "gone" } end
  local window = window_of(data.session_id, data.window_id)
  if not window then return { result = "gone" } end
  local now = tabs.look(gather, data.session_id, window)
  if not now or now.own or now.busy or not data.mark or now.mark ~= data.mark then return { result = "changed" } end
  local ok, err = rex.call("session.close_window", { session_id = data.session_id, window_id = data.window_id })
  return ok and { result = "closed" } or { result = "failed", err = tostring(err) }
end

return tabs
