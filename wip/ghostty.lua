-- Themes from Ghostty's files, which Rex imports too: a background, a foreground and the
-- terminal's 16 colours. A file can also name the dashboard's own colours, so a few lines are enough.
local color = require("wip.color")

local mix, contrast = color.mix, color.contrast

-- The terminal colour behind each of ours. The bright version of it is 8 further on.
local ACCENTS = { bad = 1, done = 2, you = 3, work = 4, host = 5, link = 6 }
-- What a file can say besides Ghostty's own words.
local OWN = { cursor = true }
for name in
  ("bright text soft faint rule you work done bad link folder host folder_card host_card card code cpu"):gmatch("%S+")
do
  OWN[name] = true
end

local function hex(value)
  local digits = value:match("^#?(%x+)$")
  if digits and #digits == 3 then digits = digits:gsub(".", "%0%0") end
  return digits and #digits == 6 and "#" .. digits:lower() or nil
end

-- A file's text as { background, foreground, [0] to [15], own = { ... } }, or nil and what's wrong.
local function parse(text)
  local palette, n = { own = {} }, 0
  for line in (text .. "\n"):gmatch("(.-)\r?\n") do
    n = n + 1
    local key, value = line:match("^%s*([%w_-]+)%s*=%s*(.-)%s*$")
    if key then
      value = value:match('^"(.*)"$') or value
      local index, of = value:match("^(%d+)%s*=%s*(.+)$")
      local wrong = ("line %d: %s isn't a colour such as #1a1b26"):format(n, value)
      if key == "palette" then
        if not index or not hex(of) then return nil, wrong end
        palette[tonumber(index)] = hex(of)
      elseif key == "background" or key == "foreground" or OWN[key] then
        if not hex(value) then return nil, wrong end
        if OWN[key] then
          palette.own[key] = hex(value)
        else
          palette[key] = hex(value)
        end
      end
    end
  end
  if not palette.background then return nil, "there's no background" end
  if not palette.foreground then return nil, "there's no foreground" end
  for name, index in pairs(ACCENTS) do
    if not palette[index] and not palette.own[name] then
      return nil, ("there's no %s, and no palette colour %d for it"):format(name, index)
    end
  end
  return palette
end

-- The colour, moved towards black or white only as far as it takes to be read on each
-- background: { background, least contrast } pairs.
local function readable(from, pole, on)
  for step = 0, 20 do
    local now, fine = mix(from, pole, step / 20), true
    for _, back in ipairs(on) do
      fine = fine and contrast(now, back[1]) >= back[2]
    end
    if fine then return now end
  end
  return pole
end

-- The dashboard's colours. Everything the palette doesn't have is mixed from its background and text,
-- and whatever is too faint to read is strengthened: the numbers are those of test/theme_test.lua.
local function colors(palette)
  local ground, own = palette.background, palette.own or {}
  local pole = color.is_dark(ground) and "#ffffff" or "#000000"
  local out = { ground = ground }
  local text = readable(own.text or palette.foreground, pole, { { ground, 6.5 } })
  out.text = text
  -- On a background halfway between black and white, a tint towards the text would leave too little
  -- contrast, so it goes the other way.
  local halfway = contrast(ground, pole) < 7.5
  local tint = halfway and (pole == "#ffffff" and "#000000" or "#ffffff") or text
  out.card, out.code = own.card or mix(ground, tint, 0.08), own.code or mix(ground, tint, 0.12)
  local both = { { ground, 4.5 }, { out.card, 4.5 } }
  out.bright = readable(own.bright or mix(text, pole, 0.4), pole, both)
  out.soft = readable(own.soft or mix(text, ground, 0.2), pole, both)
  out.faint = readable(own.faint or mix(text, ground, 0.42), pole, { { ground, 3 }, { out.card, 3 } })
  out.rule = own.rule or mix(ground, text, 0.25)

  -- The usual version of a colour if it reads well as it is, or else the bright one, or else a stronger one.
  local function accent(name, on)
    local index = ACCENTS[name]
    local usual = own[name] or palette[index]
    local bright = not own[name] and palette[index + 8]
    if bright and readable(usual, pole, on) ~= usual and readable(bright, pole, on) == bright then return bright end
    return readable(usual, pole, on)
  end
  -- A tag's word sits on a tint of its own colour.
  local function tag(name, from)
    local word, back = from, nil
    for _ = 1, 20 do
      back = own[name .. "_card"] or halfway and out.code or mix(ground, word, 0.12)
      if contrast(word, back) >= 4.5 then break end
      word = mix(word, pole, 0.08)
    end
    out[name], out[name .. "_card"] = word, back
  end
  out.done = accent("done", both)
  tag("folder", own.folder or out.done)
  tag("host", accent("host", both))
  out.work, out.link = accent("work", both), accent("link", both)
  out.bad = accent("bad", both)
  out.you = accent("you", {
    { ground, 4.5 },
    { out.card, 4.5 },
    { out.code, 4.5 },
    { out.folder_card, 4.5 },
    { out.host_card, 4.5 },
  })
  out.cpu, out.cursor = own.cpu or out.work, own.cursor or text
  return out
end

-- The same from a line of wip/palettes.lua.
local function from_line(line)
  local palette, all = { own = {} }, {}
  for name, value in line:gmatch("(%a+)=(%x+)") do
    palette.own[name] = "#" .. value
  end
  for value in line:gsub("%a+=%x+", ""):gmatch("%x+") do
    all[#all + 1] = "#" .. value
  end
  palette.background, palette.foreground = all[1], all[2]
  for i = 1, 6 do
    palette[i], palette[i + 8] = all[i + 2], all[i + 8]
  end
  return palette
end

return {
  parse = parse,
  from_line = from_line,
  colors = colors,
}
