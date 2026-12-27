-- An agent's last message: reading its Markdown, and laying it out with its tables and code.
local text = require("wip.text")
local asks = require("wip.asks").asks

local clean, plain, first_sentence, flow, size_of = text.clean, text.plain, text.first_sentence, text.flow, text.size_of

-- The cells of a table's line, "| a | b |".
local function cells_of(line)
  local cells = {}
  line = line:gsub("\\|", "\1"):gsub("^%s*|", ""):gsub("|%s*$", "")
  for cell in (line .. "|"):gmatch("([^|]*)|") do
    cells[#cells + 1] = clean((cell:gsub("\1", "|"):gsub("<br%s*/?>", " ")))
  end
  return cells
end

-- An agent's last message: the question it ends on, if it does, and the rest of it
-- as paragraphs, tables ({ table = rows, head = bool }) and code ({ code = lines }).
local function read_message(data)
  local text = {}
  local content = data.message and data.message.content
  for _, part in ipairs(type(content) == "table" and content or {}) do
    if part.type == "text" then text[#text + 1] = part.text end
  end
  local lines, code = {}, false
  for raw in (table.concat(text, "\n") .. "\n"):gmatch("([^\n]*)\n") do
    local line = raw
    local last = lines[#lines]
    local grid = type(last) == "table" and last.table and last
    if line:match("^%s*```") then
      code = not code and { code = {} } or false
      if code then lines[#lines + 1] = code end
    elseif code then
      code.code[#code.code + 1] = line:gsub("\t", "  "):gsub("%c", "")
    elseif line:match("^%s*|") then
      if not grid then
        grid = { table = {} }
        lines[#lines + 1] = grid
      end
      if #grid.table == 1 and line:match("^[%s|:-]+$") and line:match("%-") then
        grid.head = true
      else
        grid.table[#grid.table + 1] = cells_of((line:gsub("%[([^%]]*)%]%([^%)]*%)", "%1"):gsub("~~", "")))
      end
    elseif not line:match("^%s*%-%-%-+%s*$") then
      line = line:gsub("%[([^%]]*)%]%([^%)]*%)", "%1"):gsub("~~", ""):gsub("^%s*>%s*", "")
      local heading = line:match("^%s*#+%s+(.*)")
      if heading then line = "**" .. plain(heading) .. "**" end
      line = clean((line:gsub("^%s*[-*+]%s+", "• ")))
      if line ~= "" or #lines > 0 and lines[#lines] ~= "" then lines[#lines + 1] = line end
    end
  end
  while lines[#lines] == "" do
    lines[#lines] = nil
  end
  -- A real question wins over a request that has no question mark.
  local question, at, marked
  for i = math.max(1, #lines - 3), #lines do
    local rest = type(lines[i]) == "string" and lines[i] or nil
    while rest and rest ~= "" do
      local sentence
      sentence, rest = first_sentence(rest)
      local mark = plain(sentence):match("%?[\"')]*$") ~= nil
      if mark or not marked and asks(sentence) then
        question, at, marked = sentence, i, mark
      end
    end
  end
  local lead = question and not marked and (plain(question):match(":$") or plain(question):match("%f[%a]you$"))
  if lead then
    -- "Waiting for you:" says little without the first thing after it. The message
    -- needs it to make sense, so it stays there too.
    local after = lines[at + 1] == "" and lines[at + 2] or lines[at + 1]
    if type(after) == "string" then question = question .. " " .. after:gsub("^•%s*", "") end
  elseif question then
    local a, b = lines[at]:find(question, 1, true)
    if a then
      local left = clean(lines[at]:sub(1, a - 1) .. " " .. lines[at]:sub(b + 1))
      if plain(left):match("^[%s•%d.]*$") then
        table.remove(lines, at)
      else
        lines[at] = left
      end
    end
    while lines[#lines] == "" do
      lines[#lines] = nil
    end
  end
  if question then
    question = clean((question:gsub("^•%s*", ""):gsub("^%d+%.%s+", "")))
    -- A mark that opened or closed outside the sentence would swallow the rest.
    local _, stars = question:gsub("%*%*", "")
    if stars % 2 == 1 then question = question:gsub("%*%*", "") end
  else
    -- "! command" is what you type in Claude Code to run something yourself.
    for i = math.max(1, #lines - 3), #lines do
      local command = type(lines[i]) == "table" and lines[i].code and (lines[i].code[1] or ""):match("^%s*(! .+)")
      if command then question = "Run `" .. clean(command) .. "`" end
    end
  end
  return question, lines
end

-- A table as lines of words. Wide columns wrap; when there's no room for columns
-- at all, each row becomes a short list.
local function table_lines(grid, width)
  local rows, wide, count, out = grid.table, {}, 0, {}
  for _, row in ipairs(rows) do
    count = math.max(count, #row)
    for c, cell in ipairs(row) do
      wide[c] = math.max(wide[c] or 1, size_of(flow(cell, 10000)[1] or {}))
    end
  end
  local room, total = width - 3 * (count - 1), 0
  for c = 1, count do
    total = total + wide[c]
  end
  if total > room and room < count * 8 then
    for n = grid.head and 2 or 1, #rows do
      if #out > 0 then out[#out + 1] = {} end
      for c, cell in ipairs(rows[n]) do
        local name = grid.head and plain(rows[1][c]) or ""
        if cell ~= "" then
          for _, words in ipairs((flow((name ~= "" and "**" .. name .. ":** " or "") .. cell, width))) do
            out[#out + 1] = words
          end
        end
      end
    end
    return out
  end
  local wraps = total > room
  while total > room do -- take from the widest column
    local widest = 1
    for c = 2, count do
      if wide[c] > wide[widest] then widest = c end
    end
    wide[widest], total = wide[widest] - 1, total - 1
  end
  local function rule()
    local text = {}
    for c = 1, count do
      text[c] = ("─"):rep(wide[c])
    end
    out[#out + 1] = { { text = table.concat(text, "─┼─"), kind = "rule" } }
  end
  for n, row in ipairs(rows) do
    if n == 2 and grid.head or n > 1 and wraps then rule() end
    local cells, tall = {}, 1
    for c = 1, count do
      local text = row[c] or ""
      if n == 1 and grid.head and text ~= "" then text = "**" .. plain(text) .. "**" end
      cells[c] = flow(text, wide[c])
      tall = math.max(tall, #cells[c])
    end
    for l = 1, tall do
      local line = {}
      for c = 1, count do
        local words = cells[c][l] or {}
        for _, w in ipairs(words) do
          line[#line + 1] = w
        end
        if c < count then
          line[#line + 1] = { text = (" "):rep(math.max(0, wide[c] - size_of(words))) .. " " }
          line[#line + 1] = { text = "│ ", kind = "rule" }
        end
      end
      out[#out + 1] = line
    end
  end
  return out
end

-- Code keeps its lines and indents, on a background of its own.
local function code_lines(code, width)
  local out = {}
  while #code > 1 and not code[#code]:find("%S") do
    code[#code] = nil
  end
  for _, whole in ipairs(code) do
    local line = whole
    repeat
      local part = rex.text.width(line) <= width - 2 and line or rex.text.truncate(line, width - 2):gsub("…$", "")
      if part == "" then
        line = ""
      else
        line = line:sub(#part + 1)
      end
      out[#out + 1] = { { text = " " .. part .. (" "):rep(width - 1 - rex.text.width(part)), kind = "code" } }
    until line == ""
  end
  return out
end

-- A whole message as lines of words. A table or code stands apart from the text around it.
local function message_lines(said, width)
  local all, apart = {}, false
  for _, line in ipairs(said) do
    local block = type(line) == "table"
    if (block or apart) and line ~= "" and #all > 0 and #all[#all] > 0 then all[#all + 1] = {} end
    apart = block
    local lines
    if line == "" then
      lines = { {} }
    elseif not block then
      lines = flow(line, width)
    elseif line.table then
      lines = table_lines(line, width)
    else
      lines = code_lines(line.code, width)
    end
    for _, words in ipairs(lines) do
      all[#all + 1] = words
    end
  end
  return all
end

return {
  read_message = read_message,
  message_lines = message_lines,
}
