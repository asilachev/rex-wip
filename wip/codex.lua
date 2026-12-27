-- Codex: how to read what codex.sh prints. It has no recaps, so the summary is what it was asked for.

-- The text of a message. Its parts are { type = "text" } from you and "Text" from Codex.
-- Older versions kept it in message, and the end of a turn repeats the last one.
local function words(data)
  local payload = data.payload
  if type(payload.last_agent_message) == "string" then return payload.last_agent_message end
  if type(payload.message) == "string" then return payload.message end
  return type(payload.item.content) == "table" and payload.item.content or ""
end

return { app = "codex", name = "Codex", script = "codex.sh", words = words }
