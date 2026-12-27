-- Tests for the parts that need no Rex. Each area has its own test/NAME_test.lua.
-- Run from the project's folder: lua test/run.lua [NAME...]
package.path = "./?.lua;" .. package.path
local support = require("test.support")

local names = arg and #arg > 0 and arg or {}
if #names == 0 then
  for file in assert(io.popen("ls test/*_test.lua")):lines() do
    names[#names + 1] = file:match("([^/]+)_test%.lua$")
  end
end
for _, name in ipairs(names) do
  require("test." .. name .. "_test")
end

local ran, failed = support.counts()
print(("%d checks, %d failed"):format(ran, failed))
os.exit(failed == 0 and ran > 0 and 0 or 1)
