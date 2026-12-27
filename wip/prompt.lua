-- Reads the numbered choices an agent waits on from its terminal, and presses one.
-- Like gather.lua, this file also runs on the other machines: it may use only what
-- Rex 1.0 has, and must not print.
--
-- A wrong guess here could approve something nobody approved. So it knows one
-- layout, the one Claude Code draws, and anything else isn't read at all:
--
--   ──────────────────────────  a line across the pane, from its first column
--    Bash command               what it wants to do
--    make deploy
--
--    Do you want to proceed?    the question
--    ❯ 1. Yes                   the choices: pressing a digit picks one at once
--      2. No
--
--    tab to amend · esc to cancel
local prompt = {}

local RULE, DASHES, POINTER = "─", "╌", "❯"

-- The keys named in the last line tell how the prompt works. While you write into
-- one of its choices, the first two aren't there, and a digit would be text.
local function footer_fits(line, kind)
  line = line:lower()
  local function has(text) return line:find(text, 1, true) ~= nil end
  if not has("esc to cancel") then return false end
  if kind == "permission" then return has("to amend") or has("enter to confirm") end
  -- Several questions at once, or several answers to one, need more than a digit.
  return kind == "question" and has("enter to select") and not has("to switch") and not has("to toggle")
end

local function only(line, char) return line ~= "" and line:gsub(char, "") == "" end

-- A sign that part of the prompt isn't on the screen.
local function is_cut(line)
  return line:find("%d+ more line") or line:find("… +", 1, true) or line:find("to expand", 1, true) or line:find("…$")
end

-- "   2. No" as the column of its number, the number, the label and whether it's pointed at.
local function read_option(line)
  local space, n, label = line:match("^( *)(%d+)%. +(.+)$")
  if n then return #space, tonumber(n), label, false end
  space, n, label = line:match("^( *)" .. POINTER .. " (%d+)%. +(.+)$")
  if n then return #space + 2, tonumber(n), label, true end
end

-- The prompt at the end of a screen, or nil when any of it is in doubt:
--   text: all of it, to compare with later; what: lines saying what it wants
--   question; options: { label, more = lines below it, own = it takes your own words }
function prompt.read(screen, kind)
  local lines = {}
  for line in (tostring(screen or "") .. "\n"):gmatch("([^\n]*)\n") do
    lines[#lines + 1] = (line:gsub("%s+$", ""))
  end
  while lines[#lines] == "" do
    lines[#lines] = nil
  end
  local last, first = #lines, nil
  if last == 0 or not footer_fits(lines[last], kind) then return nil end
  for i = last, 1, -1 do
    if #lines[i] >= 20 * #RULE and only(lines[i], RULE) then
      first = i
      break
    end
  end
  if not first then return nil end
  for i = first, last do
    if lines[i]:find("%c") or is_cut(lines[i]) then return nil end
  end

  -- The choices, from the last one up to number 1.
  local options, column, pointed, below, at = {}, nil, 0, {}, last - 1
  while at > first do
    local line = lines[at]
    local col, n, label, on = read_option(line)
    if n and (not column or col == column) then
      column = col
      if #options > 0 and n ~= options[1].n - 1 or n > 9 or n < 1 then return nil end
      for _, more in ipairs(below) do
        if #more:match("^ *") < column + 3 then return nil end
      end
      if label:find("^%[.?.?.?%]") then return nil end -- a box to tick
      local option = { n = n, label = label, more = {} }
      for i, more in ipairs(below) do
        option.more[i] = more:match("^ *(.*)")
      end
      local words = label:lower()
      option.own = kind == "question"
        and (words:find("^type something") or words:find("^other") or words:find("^chat about")) ~= nil
      table.insert(options, 1, option)
      below, pointed = {}, pointed + (on and 1 or 0)
      if n == 1 then break end
    elseif line ~= "" then
      table.insert(below, 1, line)
    end
    at = at - 1
  end
  if #options < 2 or options[1].n ~= 1 or pointed ~= 1 then return nil end

  -- Above them the question, and above that what it's about.
  at = at - 1
  while at > first and lines[at] == "" do
    at = at - 1
  end
  local question = {}
  while at > first and lines[at] ~= "" and not only(lines[at], DASHES) do
    table.insert(question, 1, lines[at]:match("^ *(.*)"))
    at = at - 1
  end
  local asked = table.concat(question, " ")
  if asked == "" or kind == "permission" and not asked:find("%?$") then return nil end
  local what, said = {}, 0
  for i = first + 1, at do
    local line = lines[i]
    if only(line, DASHES) then line = "" end
    if line ~= "" then said = said + 1 end
    if line ~= "" or #what > 0 and what[#what] ~= "" then what[#what + 1] = (line:gsub("^ ", "")) end
  end
  while what[#what] == "" do
    what[#what] = nil
  end
  -- A permission says what it's for: a title, and at least a line more.
  if said < (kind == "permission" and 2 or 1) then return nil end
  if kind == "question" and (what[1]:find("Submit", 1, true) or what[1]:find("←", 1, true)) then return nil end
  what[1] = what[1]:gsub("%s%s%s+ctrl%+.*$", "")
  return { kind = kind, text = table.concat(lines, "\n", first, last), what = what, question = asked, options = options }
end

-- What's on a terminal now, without its scrollback. Rex 1.0 sends that too.
local function look(gather, session_id, block_id, kind)
  if kind ~= "permission" and kind ~= "question" then return nil end
  local screen = gather.ask(session_id, block_id, "format", {
    trim = true,
    area = { from = { tag = "active", x = 0, y = 0 } },
  })
  return screen and not screen.id and prompt.read(screen.content, kind) or nil
end

-- Adds the choices to the rows that wait for one. Only Claude Code's: in another
-- program that looks the same, a digit could do something else. The time of the
-- report tells two prompts with the same words apart.
function prompt.attach(gather, rows)
  for _, row in ipairs(rows) do
    if row.app == "claude-code" and row.state == "blocked" and row.updated_at then
      row.choice = look(gather, row.session_id, row.block_id, row.kind)
      if row.choice then row.choice.at = row.updated_at end
    end
  end
end

-- Whether two readings are of the same prompt, unchanged to the letter.
function prompt.same(a, b) return a ~= nil and b ~= nil and a.kind == b.kind and a.at == b.at and a.text == b.text end

-- Presses the digit of a choice, if the agent still shows the very prompt that was
-- picked from. data: session_id, block_id, pid, n and choice, as prompt.attach made it.
function prompt.answer(gather, data)
  local status, root = gather.ask(data.session_id, data.block_id, "program_status"), nil
  for _, r in ipairs(status and status.records or {}) do
    if not r.id then root = r end
  end
  if not root or not root.owner or root.owner.pid ~= data.pid then return { result = "gone" } end
  if root.state ~= "blocked" then return { result = "changed" } end
  local now = look(gather, data.session_id, data.block_id, root.kind)
  if now then now.at = root.updated_at end
  if not prompt.same(now, data.choice) then return { result = "changed" } end
  local option = now.options[data.n]
  if not option or option.own then return { result = "changed" } end
  local key = tostring(data.n)
  local sent, err = rex.call("com.superlogical.terminal.input", {
    session_id = data.session_id,
    block_id = data.block_id,
    args = { parts = { { key = key } } },
  })
  if sent then return { result = "sent" } end
  -- Pressed a second time, a digit could answer the next prompt. So only a Rex that
  -- doesn't know the call, which is 1.0, gets it another way.
  if not tostring(err):find("method_not_found", 1, true) then return { result = "failed", err = tostring(err) } end
  local ran, problem =
    rex.exec({ "rex", "send-key", "-s", data.session_id, "-b", data.block_id, key }, { timeout = 8 })
  if ran and ran.ok then return { result = "sent" } end
  return { result = "failed", err = tostring(problem or ran and ran.stderr) }
end

return prompt
