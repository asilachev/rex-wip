-- Sending a reply on another machine: pasted, or typed where Rex can't paste, and never both.
local support = require("test.support")
local same = support.same
local actions = require("wip.actions")

-- Runs what the other machine would, and says what it answered and what it did.
local function send(state, input_error, exec)
  local did, answer = {}, nil
  local real = { call = rex.call, exec = rex.exec, encode = rex.json.encode }
  rex.call = function(method, data)
    if method == "session.attach" then return {} end
    if input_error then return nil, input_error end
    -- As Rex 1.1 does: a block method finds what it needs only under args.
    if not data.args then return nil, 'missing properties: ["parts"] (status=400 code=bad_request)' end
    did[#did + 1] = "paste " .. data.args.parts[1].paste .. ", " .. data.args.parts[2].key
    return { bytes_written = 1 }
  end
  rex.exec = function(argv, opts)
    same("reply stays out of send arguments", table.concat(argv):find("20, please", 1, true), nil)
    did[#did + 1] = argv[2] .. " " .. (opts.stdin or argv[#argv])
    return exec or { ok = true }
  end
  rex.json.encode = function(value) return value end
  local gather = {
    ask = function() return { records = { { state = state, owner = { pid = 5 } } } } end,
  }
  local code = "local data, gather, print = ...\n" .. actions.SEND
  local run = assert((loadstring or load)(code))
  run({ session_id = "s", block_id = "b", pid = 5, text = "20, please" }, gather, function(value) answer = value end)
  rex.call, rex.exec, rex.json.encode = real.call, real.exec, real.encode
  return answer.result .. ": " .. table.concat(did, "; ")
end

local UNKNOWN = 'method not found: "input" (status=404 code=method_not_found)'
same("Rex 1.1 pastes a reply and submits it", send("done"), "sent: paste 20, please, enter")
same("Rex 1.0 types it", send("done", UNKNOWN), "sent: send 20, please; send-key enter")
same("a paste that may have arrived isn't typed too", send("done", "timed out"), "failed: ")
same("nor one that Rex refused", send("done", "status=400 code=bad_request"), "failed: ")
same(
  "typing that fails isn't submitted",
  send("done", UNKNOWN, { ok = false, stderr = "no" }),
  "failed: send 20, please"
)
same("an agent that waits for a choice gets nothing", send("blocked"), "blocked: ")
