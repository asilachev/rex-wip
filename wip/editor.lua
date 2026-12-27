-- One line of text with a cursor, drawn by the dashboard.
local text = require("wip.text")

local CHAR = text.CHAR

local function editor(text) return { text = text or "", at = #(text or "") } end

local function insert(field, text)
  field.text = field.text:sub(1, field.at) .. text .. field.text:sub(field.at + 1)
  field.at = field.at + #text
end

local function edit(field, event)
  local before, after = field.text:sub(1, field.at), field.text:sub(field.at + 1)
  local last, next_char = before:match("(" .. CHAR .. ")$") or "", after:match("^" .. CHAR) or ""
  if #last > 1 or last == "" then
    for c in before:gmatch(CHAR) do
      last = c
    end
  end
  local word = before:match("%S*%s*$") or ""
  local key = event.key
  if key == "left" or key == "ctrl+b" then
    field.at = field.at - #last
  elseif key == "right" or key == "ctrl+f" then
    field.at = field.at + #next_char
  elseif key == "home" or key == "ctrl+a" then
    field.at = 0
  elseif key == "end" or key == "ctrl+e" then
    field.at = #field.text
  elseif key == "alt+left" or key == "alt+b" or key == "ctrl+left" then
    field.at = field.at - #word
  elseif key == "alt+right" or key == "alt+f" or key == "ctrl+right" then
    field.at = field.at + #(after:match("^%s*%S*") or "")
  elseif key == "backspace" or key == "shift+backspace" then
    field.text, field.at = before:sub(1, #before - #last) .. after, field.at - #last
  elseif key == "delete" then
    field.text = before .. after:sub(#next_char + 1)
  elseif key == "ctrl+w" or key == "alt+backspace" then
    field.text, field.at = before:sub(1, #before - #word) .. after, field.at - #word
  elseif key == "ctrl+u" then
    field.text, field.at = after, 0
  elseif key == "ctrl+k" then
    field.text = before
  elseif event.text and event.text ~= "" and not event.text:match("^%c") then
    insert(field, event.text)
  else
    return false
  end
  return true
end

-- The text in rows of at most width, broken between words, with where the cursor
-- is. A space may stand one past the end, and so may the cursor.
local function rows_of(field, width)
  local chars, starts, used, space, cursor, at = {}, { 1 }, 0, nil, nil, 0
  for c in field.text:gmatch(CHAR) do
    if at == field.at then cursor = #chars + 1 end
    chars[#chars + 1], at = c, at + #c
    local size = rex.text.width(c)
    if used + size > width and not (c == " " and used <= width) then
      local cut = space and space + 1 or #chars
      starts[#starts + 1], used, space = cut, 0, nil
      for n = cut, #chars - 1 do
        used = used + rex.text.width(chars[n])
      end
    end
    if c == " " then space = #chars end
    used = used + size
  end
  cursor = cursor or #chars + 1
  local rows, cy, cx = {}, 1, 1
  for n, from in ipairs(starts) do
    rows[n] = table.concat(chars, "", from, (starts[n + 1] or #chars + 1) - 1)
    if cursor >= from then
      cy, cx = n, 1 + rex.text.width(table.concat(chars, "", from, cursor - 1))
    end
  end
  return rows, cy, cx
end

return {
  editor = editor,
  insert = insert,
  edit = edit,
  rows_of = rows_of,
}
