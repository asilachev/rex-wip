-- Tells whether a sentence asks something of you. Agents often ask without a question
-- mark: "Tell me which one you want." These rules come from measuring real endings (#4).
-- In doubt a sentence asks: a row too many costs a glance, a hidden question costs hours.
local text = require("wip.text")

local plain, first_sentence, split_recap = text.plain, text.first_sentence, text.split_recap

-- A next step can be yours ("Merge the PR") or the agent's ("I check…").
local function is_yours(step)
  local s = plain(step):lower()
  return s ~= ""
    and not (
      s:match("^i ")
      or s:match("^i'")
      or s:match("^wait")
      or s:match("^nothing")
      or s:match("^none")
      or s:match("^the agent")
      or (s:match("^it ") and not s:match("^it needs"))
      or s:match("^claude ")
    )
end

local WHAT = { when = 1, once = 1, which = 1, what = 1, whether = 1, how = 1, where = 1, who = 1 }

-- "Tell me when it's done", "Say yes and I'll start". Not "Tell me if you'd rather…" or
-- "If you meant the other one, tell me": those are offers, and the agent is done without
-- an answer. Nor "the check will tell me whether it worked".
local function wants_word(s)
  if s:match("^if ") or s:match(" if you tell me") or s:match(" will tell me") then return false end
  for _, verb in ipairs { "tell me", "let me know", "reply", "say" } do
    local rest = s:match("%f[%a]" .. verb .. " (.*)")
    local word = rest and rest:match("^%a+")
    if word and word ~= "if" then
      if rest:find("and i'll ", 1, true) or WHAT[word] and verb ~= "reply" and verb ~= "say" then return true end
    end
  end
  return false
end

-- "Still waiting on you", "it's waiting for your approval". Not "it went from running to
-- waiting for you", which only describes something.
local function waits(s)
  local before, word = s:match("^(.-)waiting (%a+) your?%f[%A]")
  if word ~= "on" and word ~= "for" then return false end
  local verb = before:match("([%a']+) $") or ""
  return before == "" or verb == "still" or verb == "is" or verb == "are" or verb:match("'s$") ~= nil
end

local function asks(sentence)
  local s = plain(sentence):lower():gsub("’", "'"):gsub("^[%s•]+", "")
  if s:match("%?[\"')]*$") then return true end
  return wants_word(s)
    or s:match("^if you agree") ~= nil
    or s:match("^if you're happy with") ~= nil
    or waits(s)
    or s:match("questions? .*%f[%a]still open") ~= nil
    or s:match("questions? .*%f[%a]still stands?") ~= nil
end

-- What a recap is about, and its next step: "Next: …", or else a sentence that asks.
local function read_recap(content)
  local what, step = split_recap(content)
  local rest = not step and what or ""
  while rest ~= "" do
    local sentence
    sentence, rest = first_sentence(rest)
    if asks(sentence) then step = sentence end
  end
  return what, step
end

return { asks = asks, is_yours = is_yours, read_recap = read_recap }
