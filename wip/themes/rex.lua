-- The colours of Rex's own theme, whatever they are (#56). A block can't read them, so they can't be
-- mixed, and the backgrounds are greys of the 256-colour palette. Rex takes those from its theme too
-- when "Use extended theme palette" is on. So are the quieter texts: "bright_black" is unreadable in many palettes.
-- There's no ground: the background is always Rex's.
local function with(greys)
  greys.text, greys.you, greys.work, greys.done = "default", "yellow", "blue", "green"
  greys.bad, greys.link, greys.host = "red", "cyan", "magenta"
  greys.folder_card, greys.host_card = greys.code, greys.code
  return greys
end

return {
  dark = with {
    bright = "bright_white",
    cursor = "white",
    soft = 250,
    faint = 246,
    rule = 240,
    card = 236,
    code = 238,
  },
  light = with {
    bright = "black",
    cursor = "black",
    soft = 239,
    faint = 243,
    rule = 250,
    card = 254,
    code = 253,
  },
}
