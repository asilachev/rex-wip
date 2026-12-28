-- Reads which agents and tabs a Rex server has. The dashboard calls this for its
-- own machine, and sends this file over SSH to run on the others. It may use only
-- what Rex 1.0 has, and must not print.
local gather = {}

local function clean(text) return (tostring(text or ""):gsub("%c", " "):gsub("%s+", " "):gsub("^ ", ""):gsub(" $", "")) end

gather.clean = clean

-- Rex 1.0 has no block methods in Lua, but takes the same calls by name.
local function ask(session_id, block_id, what, args)
  local ok, answer = pcall(function()
    local handle = rex.block(block_id)
    return handle[what](handle, args or {})
  end)
  if ok and answer then return answer end
  return (rex.call("com.superlogical.terminal." .. what, { session_id = session_id, block_id = block_id, args = args }))
end
gather.ask = ask

-- Where a pane sits in its tab, from the edges it touches: "top", "bottom left".
local function place_of(rect)
  local x, y, w, h = rect[1], rect[2], rect[3], rect[4]
  local function side(from, size, first, last)
    local starts, ends = from < 0.01, from + size > 0.99
    if starts and ends then return nil end
    return starts and first or ends and last or "middle"
  end
  local v, s = side(y, h, "top", "bottom"), side(x, w, "left", "right")
  if v == "middle" and s == "middle" then return "middle" end
  return v and s and v .. " " .. s or v or s
end

local function read_layout(node, into)
  if node.block_id then into[#into + 1] = { block_id = node.block_id, place = place_of(node.rect) } end
  if node.split then
    read_layout(node.split.before, into)
    read_layout(node.split.after, into)
  end
end

-- Every pane of a tab, without this dashboard's own pop-over.
local function panes_of(window)
  local panes, mine = {}, {}
  for _, layer in ipairs(window.layers or {}) do
    for _, b in ipairs(layer.blocks or {}) do
      if b.creator_name == "asilachev.wip" then mine[b.block_id] = true end
    end
    local found = {}
    if layer.layout then read_layout(layer.layout, found) end
    for _, pane in ipairs(found) do
      if layer.kind ~= "tiled" then pane.place = "floating" end
      pane.hidden = layer.state == "minimized"
        or (layer.kind == "tiled" and window.tiled_zoomed_block_id and window.tiled_zoomed_block_id ~= pane.block_id)
      if not mine[pane.block_id] then panes[#panes + 1] = pane end
    end
  end
  return panes
end

local SHELLS = { zsh = true, bash = true, fish = true, sh = true, nu = true, login = true }
gather.SHELLS = SHELLS

-- A tab without an agent, as one row that says what's running in it.
local function plain_tab(session_id, window, tab, session)
  local names, shells = {}, 0
  for _, pane in ipairs(tab.panes) do
    local p = ask(session_id, pane.block_id, "process")
    local name = p and p.foreground and clean(p.foreground.name) or ""
    if name == "" or SHELLS[name] then
      shells = shells + 1
    else
      names[#names + 1] = name
    end
  end
  local title = ask(session_id, window.focused_block_id or tab.panes[1].block_id, "title")
  local shown = clean(title and title.title)
  if shells > 0 then names[#names + 1] = shells == 1 and "shell" or shells .. " shells" end
  return {
    key = window.window_id,
    pid = 0,
    session_id = session_id,
    tab = tab,
    session = session,
    block_id = tab.panes[1].block_id,
    app = "",
    title = table.concat(names, ", "),
    shown = shown ~= "" and shown or nil,
    background = {},
    updated = 0,
    msg = "",
    other = true,
  }
end

-- Whether an app shows the session. Without one its tab in front is in front of nobody.
-- Commands and agents attach too, and don't look. A server that can't say counts as yes.
local function is_watched(session_id)
  local answer = rex.call("session.list_clients", { session_id = session_id })
  if not answer then return true end
  for _, client in ipairs(answer.clients or {}) do
    local kind = client.info and client.info.kind
    if client.connection_state ~= "lost" and kind ~= "cli" and kind ~= "agent" then return true end
  end
  return false
end

-- Whether a terminal that reports nothing to Rex runs the agent of a reader: by its process and
-- the title that this process gave the terminal. The title tells it from a run without a screen
-- (gemini -p), and from an editor with its name.
local function runs(reader, front, title)
  local owner = title and title.owner
  if not reader.process or not front or not owner or owner.pid ~= front.pid then return false end
  local named = false
  for _, field in ipairs { "name", "argv0", "script" } do
    local name = clean(front[field]):match("[^/]*$"):gsub("%.exe$", ""):gsub("%.js$", "")
    named = named or name == reader.process
  end
  for _, pattern in ipairs(named and reader.titles or {}) do
    if clean(title.title):find(pattern) then return true end
  end
  return false
end

-- A row for an agent that reports nothing to Rex, or nil. silent: whether it's at its prompt isn't
-- certain, so nothing may be typed into it and its tab isn't closed.
local function silent_agent(session_id, block_id, readers)
  local p = ask(session_id, block_id, "process")
  local front = p and p.foreground
  if not front or SHELLS[clean(front.name)] then return nil end
  local title = ask(session_id, block_id, "title")
  for _, reader in ipairs(readers) do
    if runs(reader, front, title) then
      return {
        key = block_id .. ":" .. front.pid,
        pid = front.pid,
        app = reader.app,
        title = clean(title.title),
        cwd = front.cwd,
        msg = "",
        silent = true,
        background = {},
        updated = 0,
      }
    end
  end
end

-- One row per agent, in every session of this server: programs that report a status, and those
-- that readers can tell without one. readers: as readers.lua sends them.
-- Also which panes are in front, whether a dashboard is, how many sessions there are, and
-- whether Rex answered none of the questions about what runs in them.
function gather.agents(attach, readers)
  readers = readers or {}
  local rows, front, visible = {}, {}, false
  local viewed, asked, answered = 0, 0, 0
  local sessions = assert(rex.call("session.list", {}))
  for _, session in ipairs(sessions.sessions or {}) do
    local watched = is_watched(session.session_id)
    -- Older servers answer only about a session this connection is attached to.
    if attach then rex.call("session.attach", { session_id = session.session_id }) end
    local view = rex.call("session.view", { session_id = session.session_id })
    if view then viewed = viewed + 1 end
    local tabs, busy = {}, {}
    local session_name = clean(session.label)
    for i, w in ipairs(view and view.windows or {}) do
      if watched and w.window_id == view.active_window_id then
        for _, layer in ipairs(w.layers or {}) do
          for _, b in ipairs(layer.state ~= "minimized" and layer.blocks or {}) do
            if b.creator_name == "asilachev.wip" then visible = true end
          end
        end
      end
      -- Rex names an unnamed tab after its ID, which says nothing.
      local name = clean(w.label)
      if name:match("^Window %x+$") then name = "" end
      local panes = panes_of(w)
      tabs[w.window_id] = { window_id = w.window_id, number = i, name = name, panes = panes }
      for _, pane in ipairs(panes) do
        -- Any pane showing in the tab in front counts as looked at.
        if watched and w.window_id == view.active_window_id and not pane.hidden then front[pane.block_id] = true end
        if #panes > 1 then
          local title = ask(session.session_id, pane.block_id, "title")
          pane.title = clean(title and title.title)
        end
      end
    end
    -- A session or terminal can close mid-scan, so a failed read only skips it.
    local listed = rex.call("session.list_blocks", { session_id = session.session_id })
    if not listed then asked = asked + 1 end
    for _, b in ipairs(listed and listed.blocks or {}) do
      if b.creator_name == "com.superlogical.terminal" then
        local status = ask(session.session_id, b.block_id, "program_status")
        asked, answered = asked + 1, answered + (status and status.records and 1 or 0)
        local by_pid = {}
        local records = status and status.records or {}
        local silent = #records == 0 and silent_agent(session.session_id, b.block_id, readers)
        if silent then
          silent.block_id, silent.session_id = b.block_id, session.session_id
          silent.tab, silent.session = tabs[b.window_id], session_name
          busy[b.window_id or ""] = true
          rows[#rows + 1] = silent
        end
        for _, r in ipairs(records) do
          local pid = r.owner and r.owner.pid or 0
          local row = by_pid[pid]
          if not row then
            local title = ask(session.session_id, b.block_id, "title")
            row = {
              key = b.block_id .. ":" .. pid,
              pid = pid,
              block_id = b.block_id,
              session_id = session.session_id,
              tab = tabs[b.window_id],
              session = session_name,
              app = r.effective_app or r.app or "program",
              title = clean(title and title.title),
              background = {},
              updated = 0,
            }
            if gather.reader_of(row, readers) then
              local p = ask(session.session_id, b.block_id, "process")
              for _, one in ipairs { p and p.foreground or {}, p and p.child or {} } do
                if one.pid == pid then row.cwd = one.cwd end
              end
            end
            by_pid[pid] = row
            busy[b.window_id or ""] = true
            rows[#rows + 1] = row
          end
          if r.id then
            if r.state == "working" then
              row.background[#row.background + 1] = clean(r.title or r.msg or "background task")
            end
          else
            row.state, row.msg = r.state, clean(r.msg or r.title)
            row.updated_at, row.kind = r.updated_at, r.kind
          end
        end
      end
    end
    for _, w in ipairs(view and view.windows or {}) do
      local tab = tabs[w.window_id]
      if not busy[w.window_id] and #tab.panes > 0 then
        rows[#rows + 1] = plain_tab(session.session_id, w, tab, session_name)
      end
    end
  end
  -- One session may have just closed, but if none can be read the list isn't empty, it's unknown.
  if viewed == 0 and #sessions.sessions > 0 then error("Rex doesn't say which tabs are open", 0) end
  return rows, front, visible, #sessions.sessions, asked > 0 and answered == 0
end

-- The reader of an agent's files, if it isn't Claude Code or unknown.
function gather.reader_of(row, readers)
  for _, reader in ipairs(row.pid > 0 and readers or {}) do
    if reader.app == row.app then return reader end
  end
end

-- Codex puts spaces instead of " | " on either side of its activity spinner.
function gather.title_of(row)
  local spinner = "\226[\160-\163][\128-\191]"
  local title = row.title:gsub("^" .. spinner .. " ", ""):gsub("^%[ . %] Action Required | ", "")
  if row.app ~= "codex" then return title end
  return (title:gsub(" " .. spinner .. " ", " | "):gsub(" " .. spinner .. "$", ""))
end

-- Whether this script runs on another machine than the Rex server it asks, as with "rex -S HOST
-- do -". What it would find in files and processes here isn't about that server's agents.
local ELSEWHERE = [[
says=$(ps -o args= -p "$1" 2>/dev/null)
case $says in
  *[Rr]ex*) ;;
  "") [ -z "$(ps -o args= -p $$ 2>/dev/null)" ] || echo elsewhere ;; # without a ps, nobody knows
  *) echo elsewhere ;;
esac
]]
function gather.elsewhere()
  local status = rex.call("server.status", {})
  if not status or not status.pid then return false end
  local r = rex.exec({ "/bin/sh", "-c", ELSEWHERE, "sh", ("%d"):format(status.pid) }, { timeout = 5 })
  return r ~= nil and r.ok and r.stdout:find("elsewhere", 1, true) ~= nil
end

-- Changes whenever an agent may have moved to another session.
function gather.mark(row) return gather.title_of(row) .. "\t" .. tostring(row.updated_at) end

-- The arguments for a reader's script, from what's known of each process: { size, file, mark }.
-- readers.lua says what they are.
function gather.reader_args(reader, rows, known)
  local args = {}
  for _, row in ipairs(rows) do
    if gather.reader_of(row, { reader }) then
      local c = known[tostring(row.pid)] or {}
      local look = c.mark ~= gather.mark(row) and "1" or "0"
      local cwd = tostring(row.cwd or "")
      if cwd:find("%c") then cwd = "" end
      args[#args + 1] = table.concat(
        { row.pid, c.size or "", look, c.file or "", row.state or "", row.updated_at or "", cwd, gather.title_of(row) },
        "\t"
      )
    end
  end
  return args
end

return gather
