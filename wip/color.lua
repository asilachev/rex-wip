-- Mixing "#rrggbb" colours, and how well one can be read on another.
local function rgb(color)
  local r, g, b = tostring(color):match("^#(%x%x)(%x%x)(%x%x)$")
  if r then return { tonumber(r, 16), tonumber(g, 16), tonumber(b, 16) } end
end

-- The colour some part of the way from one to another. Nil unless both are "#rrggbb".
local function mix(from, to, part)
  local a, b = rgb(from), rgb(to)
  if not a or not b then return nil end
  local out = "#"
  for i = 1, 3 do
    out = out .. ("%02x"):format(math.floor(a[i] + (b[i] - a[i]) * part + 0.5))
  end
  return out
end

local function luminance(color)
  local sum = 0
  for i, weight in ipairs { 0.2126, 0.7152, 0.0722 } do
    local c = rgb(color)[i] / 255
    sum = sum + weight * (c <= 0.03928 and c / 12.92 or ((c + 0.055) / 1.055) ^ 2.4)
  end
  return sum
end

-- From 1, the same, to 21, black on white, as WCAG 2 defines it.
local function contrast(a, b)
  a, b = luminance(a), luminance(b)
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05)
end

-- Whether light text suits this background better than dark text.
local function is_dark(color) return contrast(color, "#ffffff") > contrast(color, "#000000") end

return {
  mix = mix,
  contrast = contrast,
  is_dark = is_dark,
}
