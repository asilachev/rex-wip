-- Cutting, wrapping and shortening text, and the ages next to it.
local gather = require("wip.gather")

local clean = gather.clean

-- Splits after the first sentence. A dot inside "$1.5M" or "README.md" doesn't end one.
local function first_sentence(text)
  local from = 1
  while text do
    local a, b = text:find("[.!?][\"')]*%s+", from)
    if not a then return text, "" end
    local before = text:sub(1, a)
    if not (before:match("e%.g%.$") or before:match("i%.e%.$") or before:match("%f[%a]vs%.$")) then
      return clean(text:sub(1, b)), clean(text:sub(b + 1))
    end
    from = b + 1
  end
end

local NEXT = {
  "; next[:,]%s*",
  "%f[%a]Next is ",
  "%f[%a]Next step is ",
  "%f[%a]Next step: ",
  "%f[%a][Yy]our next step is ",
  "%f[%a][Tt]he next step is yours: ",
  "%f[%a][Tt]he next step is ",
}

-- "What this is. Next: what I need." becomes its two halves. Some recaps say "Next I
-- check…" or "Your next step is to…", some go on after a semicolon ("; next, …"), and
-- some put the second half in plain sentences.
local function split_recap(text)
  text = clean(text):gsub("%s*%(turn off recaps in /config%)%s*$", "")
  local from, to = text:find("%f[%a]Next[:,]%s*")
  if not from then
    from = text:find("%f[%a]Next I ")
    to = from and from + 4
  end
  for _, start in ipairs(NEXT) do
    if from then break end
    from, to = text:find(start)
  end
  if not from then return text, nil end
  local ask = text:sub(to + 1)
  ask = ask:gsub("^to ", "")
  return clean(text:sub(1, from - 1)), ask:sub(1, 1):upper() .. ask:sub(2)
end

-- Links and paths take most of a line and say little: "PR #12", "ABC-34", "notes.md".
local function shorten(text)
  return (
    clean(text)
      :gsub("https?://github%.com/[%w._-]+/[%w._-]+/pull/(%d+)[%w/#?=_-]*", "PR #%1")
      :gsub("https?://github%.com/[%w._-]+/[%w._-]+/issues/(%d+)[%w/#?=_-]*", "issue #%1")
      :gsub("https?://linear%.app/[%w_-]+/issue/(%u+%-%d+)[%w/#?=_-]*", "%1")
      :gsub("https?://([%w.-]+)[%w/._~%%#?&=+-]*", "%1")
      :gsub("[%w._-]+/[%w._-]+/[%w._/-]+", function(path)
        local name = path:match("([^/]+%.%w+)%.?$")
        return name and name .. (path:sub(-1) == "." and "." or "")
      end)
      :gsub("PR,? PR #", "PR #")
  )
end

-- Sentences keep the `code` and **bold** of the message they come from until
-- they're drawn. plain drops the marks.
local function plain(text) return (tostring(text or ""):gsub("`", ""):gsub("%*%*", "")) end

-- Cuts text into words that know how to look: { text, kind, spaced }.
local function words_of(text)
  local out, at, spaced = {}, 1, false
  local function add(part, kind)
    for space, word in part:gmatch("(%s*)([^%s]*)") do
      if word ~= "" then
        out[#out + 1] = { text = word, kind = kind, spaced = (spaced or space ~= "") and #out > 0 }
        spaced = false
      elseif space ~= "" then
        spaced = true
      end
    end
  end
  local function add_plain(part)
    local from = 1
    while true do
      local a, b = part:find("#%d+", from)
      local c, d = part:find("%f[%w]%u%u+%-%d+", from)
      if c and (not a or c < a) then
        a, b = c, d
      end
      if not a then break end
      add(part:sub(from, a - 1))
      add(part:sub(a, b), "link")
      from = b + 1
    end
    add(part:sub(from))
  end
  text = tostring(text or "")
  while at <= #text do
    local a, b, code = text:find("`([^`]+)`", at)
    local c, d, strong = text:find("%*%*(.-)%*%*", at)
    if c and (not a or c < a) then
      add_plain(text:sub(at, c - 1))
      add(plain(strong), "bold")
      at = d + 1
    elseif a then
      add_plain(text:sub(at, a - 1))
      if rex.text.width(code) <= 28 and code:find("%S") then
        out[#out + 1] = {
          text = " " .. clean(code) .. " ",
          kind = "code",
          spaced = (spaced or text:sub(a - 1, a - 1):match("%s") ~= nil) and #out > 0,
        }
        spaced = false
      else
        add(code, "bold")
      end
      at = b + 1
    else
      add_plain(plain(text:sub(at)))
      break
    end
  end
  return out
end

-- Wraps words into lines of at most width. The last line allowed ends in "…".
-- Also says how many lines there would be.
local function wrap_words(text, width, limit)
  width = math.max(4, width)
  local lines, line, used = {}, {}, 0
  local function put(piece, size, spaced)
    if spaced then
      line[#line + 1], used = { text = " " }, used + 1
    end
    line[#line + 1], used = piece, used + size
  end
  local function next_line()
    lines[#lines + 1], line, used = line, {}, 0
  end
  local glued = {} -- words with no space between them stay together
  local function place_glued()
    if #glued == 0 then return end
    local size = 0
    for _, w in ipairs(glued) do
      size = size + rex.text.width(w.text)
    end
    local spaced = glued[1].spaced and used > 0
    if used > 0 and used + (spaced and 1 or 0) + size > width then
      next_line()
      spaced = false
    end
    for i, w in ipairs(glued) do
      local w_size = rex.text.width(w.text)
      if used + (spaced and 1 or 0) + w_size <= width then
        put(w, w_size, spaced and i == 1)
      else
        for n, part in ipairs(rex.text.wrap(w.text, width)) do
          if n > 1 or used > 0 then next_line() end
          put({ text = part, kind = w.kind }, rex.text.width(part))
        end
      end
      spaced = false
    end
    glued = {}
  end
  for _, word in ipairs(words_of(text)) do
    if word.spaced then place_glued() end
    glued[#glued + 1] = word
  end
  place_glued()
  if #line > 0 then next_line() end
  local total = #lines
  if limit and total > limit then
    -- As much of the next word as fits goes on the last line too.
    local last, size = lines[limit], 0
    last[#last + 1] = { text = " " }
    last[#last + 1] = lines[limit + 1][1]
    for _, w in ipairs(last) do
      size = size + rex.text.width(w.text)
    end
    while size > width - 1 and #last > 0 do
      local w = table.remove(last)
      size = size - rex.text.width(w.text)
      local room = width - 1 - size
      if room > 0 and w.kind ~= "code" and w.text ~= " " then
        last[#last + 1] = { text = rex.text.truncate(w.text, room):gsub("…$", ""), kind = w.kind }
        break
      end
    end
    last[#last + 1] = { text = "…" }
    for n = total, limit + 1, -1 do
      lines[n] = nil
    end
  end
  return lines, total
end

-- The dashboard is drawn several times a second and its text rarely changes, so
-- what was wrapped is kept. Whoever gets the lines must not change them.
local kept, count = {}, 0
local function flow(text, width, limit)
  local key = width .. "|" .. (limit or "") .. "|" .. tostring(text or "")
  local found = kept[key]
  if not found then
    if count >= 2000 then
      kept, count = {}, 0
    end
    found = { wrap_words(text, width, limit) }
    kept[key], count = found, count + 1
  end
  return found[1], found[2]
end

local function age(seconds)
  if seconds < 60 then return "now" end
  if seconds < 3600 then return math.floor(seconds / 60) .. "m" end
  if seconds < 86400 then return math.floor(seconds / 3600) .. "h" end
  return math.floor(seconds / 86400) .. "d"
end

local function long_age(seconds)
  local n, unit = math.floor(seconds / 86400), "day"
  if seconds < 3600 then
    n, unit = math.max(1, math.floor(seconds / 60)), "minute"
  elseif seconds < 86400 then
    n, unit = math.floor(seconds / 3600), "hour"
  end
  return n .. " " .. unit .. (n == 1 and "" or "s")
end

-- One character of UTF-8.
local CHAR = "[%z\1-\127\194-\244][\128-\191]*"

local function fit(text, width)
  if rex.text.width(text) <= width then return text end
  return (rex.text.truncate(text, math.max(1, width - 1)):gsub("[%s…]+$", "")) .. "…"
end

local function size_of(words)
  local size = 0
  for _, w in ipairs(words) do
    size = size + rex.text.width(w.text)
  end
  return size
end

local function decode(text)
  local ok, value = pcall(rex.json.decode, text)
  return ok and type(value) == "table" and value or nil
end

return {
  CHAR = CHAR,
  clean = clean,
  plain = plain,
  shorten = shorten,
  first_sentence = first_sentence,
  split_recap = split_recap,
  words_of = words_of,
  flow = flow,
  fit = fit,
  size_of = size_of,
  age = age,
  long_age = long_age,
  decode = decode,
}
