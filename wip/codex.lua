-- Codex: how to read what codex.sh prints. It has no recaps, so the summary is what it was asked for.

-- The text of a message. Its parts are { type = "text" } from you and "Text" from Codex.
-- Older versions kept it in message, and the end of a turn repeats the last one.
local function words(data)
  local payload = data.payload
  if type(payload.last_agent_message) == "string" then return payload.last_agent_message end
  if type(payload.message) == "string" then return payload.message end
  return type(payload.item.content) == "table" and payload.item.content or ""
end

-- A revert keeps the thread ID but can refer to an older rollout for part
-- of the visible history (#27). Decode metadata on the agent's machine so
-- base instructions and other session details never enter the SSH response.
local function metadata(line, id)
  local ok, data = pcall(rex.json.decode, line)
  if not ok or type(data) ~= "table" or data.type ~= "session_meta" then return end
  if type(data.payload) == "table" and data.payload.id == id then return data.payload end
end

local function history(script, printed, timeout)
  if not printed:find("\thistory\t", 1, true) then return printed end
  local lines, have, problem = {}, {}, nil
  local function keep(pid, kind, line)
    have[pid] = have[pid] or {}
    if not have[pid][kind] then
      have[pid][kind] = true
      lines[#lines + 1] = line
    end
  end

  for line in printed:gmatch("[^\n]+") do
    local pid, kind, value = line:match("^(%d+)\t(%a+)\t(.*)$")
    if kind == "history" then
      local root, id, current, header = value:match("^([^\t]+)\t([^\t]+)\t([^\t]+)\t(.*)$")
      local meta = metadata(header, id)
      local visited = { [current] = true }
      while meta and not (have[pid].prompt and have[pid].said) do
        local base = meta.history_base
        if type(base) ~= "table" then break end
        -- Despite the field name, history_base.thread_id identifies a rollout.
        local previous, limit = base.thread_id, base.end_byte_offset
        if type(previous) ~= "string" or not previous:match("^[%x%-]+$") or visited[previous] then break end
        if type(limit) ~= "number" or limit <= 0 or limit % 1 ~= 0 then break end
        visited[previous] = true
        local argv = { "/bin/sh", "-c", script, "sh", "prefix", pid, root, id, previous, tostring(limit) }
        local r, err = rex.exec(argv, { timeout = timeout })
        if not r or not r.ok then
          -- codex.sh prints size last. Skip it so this agent retries on the next scan.
          have[pid].size = true
          problem = err or (r.timed_out and "timed out" or r.stderr)
          break
        end
        meta = metadata(r.stdout:match("\tmeta\t([^\n]+)"), id)
        if not meta then break end
        for row in r.stdout:gmatch("[^\n]+") do
          local field = row:match("^%d+\t(%a+)\t")
          if field ~= "meta" then keep(pid, field, row) end
        end
      end
    else
      keep(pid, kind, line)
    end
  end
  return table.concat(lines, "\n") .. "\n", problem
end

return { app = "codex", name = "Codex", script = "codex.sh", words = words, history = history }
