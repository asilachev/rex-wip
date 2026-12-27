-- What the tests share: just enough of Rex to load the modules, and a way to compare.
unpack = unpack or table.unpack
package.path = "./?.lua;" .. package.path

-- Every character here counts as one cell wide.
local CHAR = "[%z\1-\127\194-\244][\128-\191]*"
local function width(text) return select(2, text:gsub(CHAR, "")) end
local function truncate(text, size)
  if width(text) <= size then return text end
  local out, n = {}, 0
  for c in text:gmatch(CHAR) do
    n = n + 1
    if n > size then break end
    out[n] = c
  end
  return table.concat(out)
end
local function wrap(text, size)
  local out = {}
  while text ~= "" do
    out[#out + 1] = truncate(text, size)
    text = text:sub(#out[#out] + 1)
  end
  return out
end
local now = 1000000
rex = {
  settings = { demo = true }, -- a setting of older versions
  text = { width = width, truncate = truncate, wrap = wrap },
  time = { now = function() return now end, parse = tonumber },
  tui = {
    style = function()
      return function(text) return text end
    end,
  },
  fs = { home_dir = function() return "/home/me" end },
  json = { decode = function(value) return value end },
}

local failed, ran = 0, 0
local function same(what, got, want)
  ran = ran + 1
  if got == want then return end
  failed = failed + 1
  io.stderr:write(("FAIL %s\n  got:  %s\n  want: %s\n"):format(what, tostring(got), tostring(want)))
end

-- Lines of words as plain text.
local function drawn(lines)
  local out = {}
  for i, words in ipairs(lines) do
    local line = {}
    for n, word in ipairs(words) do
      line[n] = word.text
    end
    out[i] = (table.concat(line):gsub("%s+$", ""))
  end
  return table.concat(out, "\n")
end

return {
  now = now,
  same = same,
  drawn = drawn,
  counts = function() return ran, failed end,
}
