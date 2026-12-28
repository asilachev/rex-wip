-- The shell scripts are read again when one changes on disk, and only then (#23).
local same = require("test.support").same
local remote = require("wip.remote")

local real, disk, sums, reads = rex.exec, "old", "1", 0
rex.exec = function(argv)
  if argv[1] ~= "/bin/cat" then return { ok = sums ~= nil, stdout = sums } end
  reads = reads + 1
  return { ok = true, stdout = disk }
end
local function look()
  remote.check_scripts()
  return remote.script("codex.sh") .. ", read " .. reads
end
same("a script is read once", look() .. "; " .. look(), "old, read 1; old, read 1")
disk, sums = "new", "2"
same("and again after it changed", look(), "new, read 2")
sums = nil
same("a failed look keeps what's there", look(), "new, read 2")
rex.exec = real
