-- The documentation of the settings: complete, and its examples work.
local same = require("test.support").same
local config = require("wip.config")
local settings = require("wip.settings")
local theme = require("wip.theme")

local function read(path)
  local file = assert(io.open(path))
  local text = file:read("*a")
  file:close()
  return text
end

local guide, readme = read("docs/settings.md"), read("README.md")
for name in pairs(config.KNOWN) do
  same(name .. " is in docs/settings.md", guide:find("\n| `" .. name .. "` |", 1, true) ~= nil, true)
  if name ~= "dir" then same(name .. " is in the README", readme:find("\n| `" .. name .. "` |", 1, true) ~= nil, true) end
end

-- Runs each example's rex.plugin{ ... } and keeps the settings it gives.
local function given(text)
  local out = {}
  for code in text:gmatch("```lua\n(.-)```") do
    local call = code:match("rex%.plugin(%b{})")
    if call then
      local run = assert((loadstring or load)("local dir = '/demo'\nreturn " .. call))
      out[#out + 1] = run().settings
    end
  end
  return out
end
for from, text in pairs { ["docs/settings.md"] = guide, ["README.md"] = readme } do
  local examples = given(text)
  same(from .. " has two examples", #examples, 2)
  for i, example in ipairs(examples) do
    local _, wrong = settings.check(example, config.KNOWN, {})
    local _, problem = theme.resolve(example)
    same(("%s, example %d has no mistakes"):format(from, i), table.concat(wrong) .. tostring(problem), "nil")
  end
end

-- Every colour a theme sets has a name in the guide.
for name in pairs((theme.load("nord", "dark"))) do
  same("the colour " .. name .. " is explained", guide:find("`" .. name .. "`", 1, true) ~= nil, true)
end

-- The version in the footer is the latest one in the changelog.
local changes = assert(io.open("CHANGELOG.md"))
same("the version", config.VERSION, changes:read("*a"):match("\n## (%d+%.%d+%.%d+)"))
changes:close()
