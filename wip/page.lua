-- A page is a list of lines, each with pieces at some x. It's as tall as it needs.
local text = require("wip.text")
local style = require("wip.style")

local fit = text.fit
local look, dress = style.look, style.dress

local function put(page, y, x, pieces)
  page.lines[y] = page.lines[y] or {}
  table.insert(page.lines[y], { x = x, pieces = pieces })
  page.height = math.max(page.height, y)
end

local function put_right(page, y, right, text, style) put(page, y, right - rex.text.width(text) + 1, { style(text) }) end

local function print_page(screen, page, x, y, top, height)
  for n = 1, height do
    for _, part in ipairs(page.lines[top + n] or {}) do
      screen:print(x + part.x - 1, y + n - 1, unpack(part.pieces))
    end
  end
end

-- Tags: the machine when it isn't this one and, with where, the folder and its
-- branch. The usual branches say nothing, so they're left to the details. When
-- it's tight the branch goes first, then the folder.
local USUAL = { main = true, master = true, develop = true }
local function tags_of(row, room, on, filter, where)
  local out, used = {}, 0
  local function size(text) return rex.text.width(text) + 3 end
  local function tag(text, kind)
    out[#out + 1] = look("text", nil, on)(" ")
    for _, piece in ipairs(dress({ { text = " " .. text .. " ", kind = kind } }, "text", on, filter)) do
      out[#out + 1] = piece
    end
    used = used + size(text)
  end
  local host = row.machine.remote and size(row.machine.name) <= room and row.machine.name
  room = room - (host and size(host) or 0)
  if where and row.folder then
    local left = room - size(row.folder .. " · ")
    if row.branch and not USUAL[row.branch] and left >= 8 then
      tag(row.folder .. " · " .. fit(row.branch, math.min(left, 28)), "folder")
    elseif size(row.folder) <= room then
      tag(row.folder, "folder")
    end
  end
  if host then tag(host, "host") end
  return out, used
end

return {
  put = put,
  put_right = put_right,
  print_page = print_page,
  tags_of = tags_of,
}
