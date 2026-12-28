-- A command in remotes that asks another machine's Rex, but runs the script here (#32).
local same = require("test.support").same
local gather = require("wip.gather")
local trouble = require("wip.trouble")

local real = { call = rex.call, exec = rex.exec }
-- Runs the check with a ps that prints these for the server's process and for the script's own.
local function check(server, own, status)
  rex.call = function() return status or { pid = 4242 } end
  rex.exec = function(argv)
    local ps = ('ps() { if [ "$4" = 4242 ]; then echo "%s"; else echo "%s"; fi; }\n'):format(server, own)
    local file = assert(io.popen("sh -c '" .. ps .. argv[3]:gsub("'", "'\\''") .. "' sh " .. argv[5]))
    local out = file:read("*a")
    file:close()
    return { ok = true, stdout = out }
  end
  local answer = gather.elsewhere()
  rex.call, rex.exec = real.call, real.exec
  return answer
end
same("the server runs here", check("/usr/bin/rex server run", "sh"), false)
same("and in the Mac app", check("/Library/RexServer/Rex Server.app/Contents/MacOS/x", "sh"), false)
same("no such process here", check("", "sh"), true)
same("another program has its number", check("/usr/sbin/cron", "sh"), true)
same("without a ps nobody knows", check("", ""), false)
same("nor when Rex doesn't say", check("", "sh", {}), false)

local machine = { name = "my-server", remote = true, claude = {}, elsewhere = true }
trouble.look(machine, { { app = "claude-code", pid = 7, state = "done" } }, false, 1)
same("the footer says so", machine.trouble:match("^No summaries from my%-server: ") ~= nil, true)
machine.elsewhere = false
trouble.look(machine, {}, false, 1)
same("until it's put right", machine.trouble, nil)
