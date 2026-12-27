-- How busy each machine is, and its graph.
local config = require("wip.config")

local shared, settings, demo, MACHINES = config.shared, config.settings, config.demo, config.MACHINES

local STEPS = 40 -- points of a CPU graph to keep, each shared.every seconds long

local next_read = 0 -- when this machine is read again

-- Spreads some CPU time over the steps it was used in.
local function add_use(line, from, to, seconds)
  local rate, STEP = seconds / (to - from), shared.every
  local last = math.floor(to / STEP)
  for n = math.max(math.floor(from / STEP), last - STEPS), last do
    local span = math.min(to, (n + 1) * STEP) - math.max(from, n * STEP)
    if span > 0 then
      local step = line[n] or { used = 0, span = 0 }
      step.used, step.span, line[n] = step.used + rate * span, step.span + span, step
    end
  end
  for n in pairs(line) do
    if n < last - STEPS then line[n] = nil end
  end
end

-- How often CPU use is read, in seconds. What was read before is spread again
-- over the new steps, so the graphs keep their past.
local function set_every(seconds)
  local before = shared.every
  shared.every = seconds
  next_read = math.min(next_read, rex.time.now() + seconds)
  for _, machine in ipairs(MACHINES) do
    local function again(line)
      local new, order = {}, {}
      for n in pairs(line) do
        order[#order + 1] = n
      end
      table.sort(order)
      for _, n in ipairs(order) do
        if line[n].span > 0 then add_use(new, n * before, n * before + line[n].span, line[n].used) end
      end
      return new
    end
    machine.load = machine.load and again(machine.load)
  end
end

-- Turns two readings of cpu.sh into the machine's use between them.
local function read_cpu(machine, text)
  local now, was, new = rex.time.now(), machine.cpu, { at = 0 }
  machine.load = machine.load or {}
  for line in text:gmatch("[^\n]+") do
    local what, a, b = line:match("^(%S+) (%S+) ?(%S*)$")
    if what == "at" then
      new.at = tonumber(a) or 0
    elseif what == "all" then
      new.busy, new.total = tonumber(a), tonumber(b)
    end
  end
  machine.cpu = new
  if not was or new.at <= was.at then return end
  local share = new.total and was.total and new.total > was.total and (new.busy - was.busy) / (new.total - was.total)
    or not new.total and new.busy and new.busy / 100
  if share then add_use(machine.load, now - (new.at - was.at), now, share * (new.at - was.at)) end
end

local function braille(bits) return string.char(226, 160 + math.floor(bits / 64), 128 + bits % 64) end
local LEFT, RIGHT = { 64, 4, 2, 1 }, { 128, 32, 16, 8 } -- dots from the bottom up

-- CPU use as btop draws it, a row of dots with two readings to a character, and
-- the use lately. The top is the whole machine. Nil when there's nothing to show.
local function graph(line, columns)
  local newest
  for n in pairs(line or {}) do
    newest = math.max(newest or n, n)
  end
  if not newest then return nil end
  local text, sum, counted = {}, 0, 0
  local recent = math.max(1, math.ceil(10 / shared.every)) -- the readings of the last 10 seconds
  for c = 1, columns do
    local bits = 0
    for side, dots in ipairs { LEFT, RIGHT } do
      local i = (c - 1) * 2 + side
      local step = line[newest - columns * 2 + i]
      if step and step.span > 0 then
        local value = step.used / step.span
        local height = math.max(1, math.ceil(math.min(1, value) * 4 - 0.2))
        for d = 1, height do
          bits = bits + dots[d]
        end
        if i > columns * 2 - recent then
          sum, counted = sum + value, counted + 1
        end
      end
    end
    text[c] = bits > 0 and braille(bits) or " "
  end
  return table.concat(text), counted > 0 and sum / counted or 0
end

-- This machine's CPU use, on a timer of its own so that nothing waits for it.
local function watch(now)
  local here = MACHINES[1]
  if demo or here.measuring or now < next_read or not shared.loaded then return end
  here.measuring, next_read = true, now + shared.every
  rex.after(0, function()
    local argv = { "/bin/sh", settings.dir .. "/wip/cpu.sh" }
    local r = rex.exec(argv, { timeout = 10 })
    if r and r.ok then pcall(read_cpu, here, r.stdout) end
    here.measuring = false
  end)
end

return {
  STEPS = STEPS,
  set_every = set_every,
  read_cpu = read_cpu,
  graph = graph,
  watch = watch,
}
