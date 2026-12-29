-- What the dashboard remembers between restarts.
local config = require("wip.config")
local text = require("wip.text")
local style = require("wip.style")

local shared, demo = config.shared, config.demo
local decode = text.decode

-- What you've seen is kept in a file, so it outlives this server.
-- It holds session IDs and times, whether the list is compact, the CPU rate and the theme you picked.
local MEMORY = (os.getenv("XDG_STATE_HOME") or rex.fs.home_dir() .. "/.local/state") .. "/rex-wip.json"

local function recall()
  if demo then return end
  local r = rex.exec({ "/bin/cat", MEMORY }, { timeout = 5 })
  local data = r and r.ok and decode(r.stdout) or {}
  if shared.compact == nil then shared.compact = data.compact == true end
  if type(data.cpu_seconds) == "number" then shared.every = math.max(1, math.min(60, math.floor(data.cpu_seconds))) end
  -- A picked theme lasts until the setting changes: then that's the newer choice.
  local theme = type(data.theme) == "table" and data.theme or {}
  if type(theme.name) == "string" and theme.over == style.configured() and not shared.theme then
    shared.theme = theme.name
  end
  local old = rex.time.now() - 30 * 86400
  for id, mark in pairs(type(data.seen) == "table" and data.seen or {}) do
    if type(mark) == "number" and mark > old and shared.seen[id] == nil then shared.seen[id] = mark end
  end
end

local function remember()
  if demo then return end
  local ids = {}
  for id, mark in pairs(shared.seen) do
    if mark > 0 then ids[#ids + 1] = id .. mark end
  end
  table.sort(ids)
  local now = table.concat(ids) .. tostring(shared.compact) .. shared.every .. tostring(shared.theme)
  if now == shared.remembered then return end
  local keep = { seen = { none = 0 }, compact = shared.compact or false, cpu_seconds = shared.every }
  if shared.theme then keep.theme = { name = shared.theme, over = style.configured() } end
  for id, mark in pairs(shared.seen) do
    if mark > 0 then keep.seen[id] = mark end
  end
  local r = rex.exec(
    { "/bin/sh", "-c", 'mkdir -p "${1%/*}" && cat > "$1.new" && mv "$1.new" "$1"', "sh", MEMORY },
    { stdin = rex.json.encode(keep), timeout = 5 }
  )
  if r and r.ok then shared.remembered = now end
end

return {
  recall = recall,
  remember = remember,
}
