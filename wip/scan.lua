-- Keeps the list up to date while a dashboard is open, and does what the
-- dashboards ask for: replies, choices, closing a tab and jumps to one.
local config = require("wip.config")
local gather = require("wip.gather")
local prompt = require("wip.prompt")
local tabs = require("wip.tabs")
local text = require("wip.text")
local agents = require("wip.agents")
local readers = require("wip.readers")
local codex = require("wip.codex")
local memory = require("wip.memory")
local cpu = require("wip.cpu")
local remote = require("wip.remote")
local trouble = require("wip.trouble")
local actions = require("wip.actions")
local announce = require("wip.announce")

local shared, settings, demo, MACHINES = config.shared, config.settings, config.demo, config.MACHINES
local clean = text.clean
local recap_args, read_recaps, publish, rebuild = agents.recap_args, agents.read_recaps, agents.publish, agents.rebuild
local run_on = remote.run_on

-- Log on the dashboard's machine. A remote script's output must be only its JSON answer.
local function history_problem(machine, problem)
  if problem then
    rex.log("warn", ("rex-wip: can't read earlier Codex messages on %s: %s"):format(machine.name, clean(problem)))
  end
end

local function scan()
  if shared.busy then return end
  shared.busy = true
  local here, failed = MACHINES[1], nil
  local ok, err = pcall(function()
    if not shared.recalled then
      shared.recalled = true
      memory.recall()
    end
    local now = rex.time.now()
    if demo then
      if not demo.started then shared.looked_at = now - demo.AWAY end
      shared.visible = true
      for n, machine in ipairs(MACHINES) do
        local rows
        rows, machine.claude = demo.scene(now, n)
        machine.load = demo.load(math.floor(now / shared.every), cpu.STEPS, n)
        publish(machine, rows, now)
      end
      return
    end
    remote.check_scripts()
    local rows, blind
    rows, here.front, shared.visible, here.sessions, blind = gather.agents(false, readers.LIST)
    prompt.attach(gather, rows)
    tabs.attach(gather, rows)
    local args = recap_args(rows, here.claude)
    local recorded = ""
    if #args > 0 then
      local argv = { "/bin/sh", settings.dir .. "/wip/collect.sh" }
      for _, arg in ipairs(args) do
        argv[#argv + 1] = arg
      end
      local r, problem = rex.exec(argv, { timeout = 20 })
      if r and r.ok then
        recorded = r.stdout
      else
        failed = ("Can't read the agents' files on %s: %s"):format(here.name, clean(problem or r.stderr))
      end
    end
    read_recaps(here, rows, recorded)
    for _, reader in ipairs(readers.LIST) do
      local argv = { "/bin/sh", "-c", readers.common() .. readers.code(reader), "sh" }
      for _, arg in ipairs(gather.reader_args(reader, rows, here.claude)) do
        argv[#argv + 1] = arg
      end
      if #argv > 4 then
        local r, problem = rex.exec(argv, { timeout = 20 })
        if r and r.ok then
          if reader == codex then
            r.stdout, problem = codex.history(argv[3], r.stdout, 20)
            history_problem(here, problem)
          end
          readers.read(reader, here, rows, r.stdout)
        else
          failed = ("Can't read %s's files on %s: %s"):format(reader.name, here.name, clean(problem or r.stderr))
        end
      end
    end
    trouble.look(here, rows, blind, now)
    publish(here, rows, now)
  end)
  shared.busy, shared.loaded = false, true
  shared.failed = not ok and here.name .. " can't be read: " .. clean(err) or failed
  rebuild()
  -- Without what the agents recorded, who waits isn't known.
  if not shared.failed then announce.look() end
end

local READ = [[
local rows, front, _, sessions, blind = gather.agents(true, data.readers)
prompt.attach(gather, rows)
tabs.attach(gather, rows)
local elsewhere = gather.elsewhere()
if elsewhere then data.readers = {} end
local argv = { "/bin/sh", "-c", data.collect, "sh" }
for _, row in ipairs(rows) do
  if not elsewhere and row.pid > 0 and not gather.reader_of(row, data.readers) then
    argv[#argv + 1] = row.pid .. ":" .. (data.sizes[tostring(row.pid)] or "")
  end
end
local r = #argv > 4 and rex.exec(argv, { timeout = 15 })
local printed, problem = { none = "" }
for _, reader in ipairs(data.readers) do
  argv = { "/bin/sh", "-c", data.common .. reader.code, "sh" }
  for _, arg in ipairs(gather.reader_args(reader, rows, data.known)) do argv[#argv + 1] = arg end
  local x = #argv > 4 and rex.exec(argv, { timeout = 15 })
  if x and x.ok then
    if reader.app == codex.app then x.stdout, problem = codex.history(argv[3], x.stdout, 15) end
    printed[reader.app] = x.stdout
  end
end
local c = not elsewhere and rex.exec({ "/bin/sh", "-c", data.cpu }, { timeout = 10 })
print(rex.json.encode{
  rows = rows, front = front, sessions = sessions, blind = blind, recaps = r and r.stdout or "",
  printed = printed, cpu = c and c.stdout or "", elsewhere = elsewhere, history_problem = problem,
})
]]

local function scan_remote(machine)
  machine.busy, machine.asked = true, rex.time.now()
  remote.check_scripts()
  local sizes, known = { none = "" }, { none = {} }
  for pid, c in pairs(machine.claude) do
    sizes[pid] = agents.read_so_far(c)
    if c.mark then known[pid] = { size = c.size, file = c.file, mark = c.mark } end
  end
  local data = {
    collect = remote.script("collect.sh"),
    common = readers.common(),
    readers = readers.to_send(),
    cpu = remote.script("cpu.sh"),
    sizes = sizes,
    known = known,
  }
  machine.read = machine.read or ("local codex = (function()\n" .. remote.script("codex.lua") .. "\nend)()\n" .. READ)
  run_on(machine, data, machine.read, function(answer, err)
    machine.busy = false
    local now = rex.time.now()
    machine.next = now + (answer and config.REMOTE_REFRESH or 30)
    machine.problem, machine.trouble = err, nil
    if answer then
      local ok, bad = pcall(function()
        machine.front, machine.sessions = answer.front or {}, answer.sessions
        machine.elsewhere = answer.elsewhere
        history_problem(machine, answer.history_problem)
        read_recaps(machine, answer.rows, answer.recaps)
        for _, reader in ipairs(readers.LIST) do
          local printed = (answer.printed or {})[reader.app]
          if printed then readers.read(reader, machine, answer.rows, printed) end
        end
        trouble.look(machine, answer.rows, answer.blind, now)
        cpu.read_cpu(machine, answer.cpu or "")
        publish(machine, answer.rows, now)
      end)
      if not ok then machine.problem = clean(bad) end
    end
    rebuild()
    announce.look()
  end, { rows = {}, sessions = 0, recaps = "" })
end

local next_scan, last_scan = 0, 0

-- Whether to read now: for a dashboard when it's due, and seldom for notifications alone.
local function is_due(now, due, last, seldom)
  if now - shared.wanted < 5 then return now >= due end
  return announce.on() and now - last >= seldom
end

-- For the dashboards: sort again without reading anything, or read everything now.
shared.refresh = rebuild
function shared.look_again()
  if demo then
    demo.started, shared.away = nil, nil
  end
  next_scan = 0
  for _, machine in ipairs(MACHINES) do
    machine.next = machine.next and 0
  end
end

rex.every(0.5, function()
  while #shared.outbox > 0 do
    local out = table.remove(shared.outbox, 1)
    if out.close then
      actions.close_tab(out.row, out.close)
    elseif out.choice then
      actions.choose(out.row, out.choice, out.n)
    else
      actions.deliver(out.row, out.text)
    end
    next_scan = 0
  end
  local go = shared.jump
  if go then
    shared.jump = nil
    actions.go_to(go, function(ok)
      go.done, go.ok = true, ok
      shared.version = shared.version + 1
    end)
  end
  local now = rex.time.now()
  if is_due(now, next_scan, last_scan, config.AWAY_REFRESH) then
    next_scan, last_scan = now + config.REFRESH, now
    scan()
    memory.remember()
  end
  if now - shared.wanted < 5 then cpu.watch(now) end
  for _, machine in ipairs(MACHINES) do
    if
      machine.remote
      and not demo
      and not machine.busy
      and is_due(now, machine.next, machine.asked or 0, config.AWAY_REMOTE_REFRESH)
    then
      scan_remote(machine)
    end
  end
end)
