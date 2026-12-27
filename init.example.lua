-- Add this to ~/.config/rex/init.lua, then run: rex config reload
if rex.plugin then -- needs Rex Server 1.1
  local dir = rex.fs.home_dir() .. "/.config/rex/rex-wip"
  package.path = package.path .. ";" .. dir .. "/?.lua"
  rex.plugin { name = "asilachev.wip", module = "wip", settings = { dir = dir } }
  require("wip.bindings") { toggle = "ctrl+b>a", tab = "ctrl+b>shift+a" }
end

-- Optional settings go next to `dir`, for example:
--   notify = true, -- a system notification when an agent asks something or has a next step for you
--   notify_text = false, -- only say who it is, not what it asks
