-- Tests for the parts that need no Rex: reading messages, wrapping text, sorting agents.
-- Run from the project's folder: lua test/run.lua
unpack = unpack or table.unpack
package.path = "./?.lua;" .. package.path

-- Just enough of Rex. Every character here counts as one cell wide.
local CHAR = "[%z\1-\127\194-\244][\128-\191]*"
local function width(text) return select(2, text:gsub(CHAR, "")) end
local function truncate(text, size)
  if width(text) <= size then return text end
  local out, n = {}, 0
  for c in text:gmatch(CHAR) do
    n = n + 1
    if n > size then break end
    out[n] = c
  end
  return table.concat(out)
end
local function wrap(text, size)
  local out = {}
  while text ~= "" do
    out[#out + 1] = truncate(text, size)
    text = text:sub(#out[#out] + 1)
  end
  return out
end
local now = 1000000
rex = {
  settings = { demo = true }, -- a setting of older versions
  text = { width = width, truncate = truncate, wrap = wrap },
  time = { now = function() return now end, parse = tonumber },
  tui = {
    style = function()
      return function(text) return text end
    end,
  },
  fs = { home_dir = function() return "/home/me" end },
  json = { decode = function(value) return value end },
}

local text = require("wip.text")
local message = require("wip.message")
local agents = require("wip.agents")
local config = require("wip.config")

local failed, ran = 0, 0
local function same(what, got, want)
  ran = ran + 1
  if got == want then return end
  failed = failed + 1
  io.stderr:write(("FAIL %s\n  got:  %s\n  want: %s\n"):format(what, tostring(got), tostring(want)))
end

-- Lines of words as plain text.
local function drawn(lines)
  local out = {}
  for i, words in ipairs(lines) do
    local line = {}
    for n, word in ipairs(words) do
      line[n] = word.text
    end
    out[i] = (table.concat(line):gsub("%s+$", ""))
  end
  return table.concat(out, "\n")
end
local function read(said) return message.read_message { message = { content = { { type = "text", text = said } } } } end

-- Text
same("a sentence ends at a dot", (text.first_sentence("It works. Next one.")), "It works.")
same("a dot in a name doesn't end it", (text.first_sentence("See README.md for more. Yes.")), "See README.md for more.")
same("nor does e.g.", (text.first_sentence("Use one, e.g. this. Then stop.")), "Use one, e.g. this.")
same("a pull request link is shortened", text.shorten("See https://github.com/a/b/pull/12/files"), "See PR #12")
same("words wrap", drawn((text.flow("one two three", 8))), "one two\nthree")
same("a cut line ends in dots", drawn((text.flow("one two three four", 8, 1))), "one two…")
same("ages", text.age(59) .. text.age(60) .. text.age(7200) .. text.age(172800), "now1m2h2d")
local what, ask = text.split_recap("Adding search. Next: merge the PR.")
same("a recap's summary", what, "Adding search.")
same("a recap's next step", ask, "Merge the PR.")

-- Messages
local question, said = read("All done.\n\nShall I open a PR?")
same("the closing question is found", question, "Shall I open a PR?")
same("and taken out of the message", drawn(message.message_lines(said, 40)), "All done.")
same("no question, none found", (read("All done.")), nil)
local TABLE = "Two left:\n| Name | Note |\n|---|:-:|\n| a\\|b | first |\n| c | |\nThat's all."
question, said = read(TABLE)
same("a table has no question", question, nil)
same(
  "a table keeps its columns",
  drawn(message.message_lines(said, 40)),
  "Two left:\n\nName │ Note\n─────┼──────\na|b  │ first\nc    │\n\nThat's all."
)
same(
  "without room it becomes a list",
  drawn(message.message_lines(said, 10)),
  "Two left:\n\nName: a|b\nNote:\nfirst\n\nName: c\n\nThat's\nall."
)
question, said = read("```sh\nif true; then\n    echo hi?\nfi\n```")
same("a question in code isn't one", question, nil)
same("code keeps its indents", drawn(message.message_lines(said, 40)), " if true; then\n     echo hi?\n fi")

-- Settings
same("an installed dashboard has no made-up agents", config.demo, nil)

-- Groups
local here = config.MACHINES[1]
local function group_of(fields, recorded)
  local row = {
    key = "k",
    pid = 1,
    title = "t",
    app = "claude-code",
    msg = "",
    state = "done",
    updated = now - 60,
    background = {},
  }
  for k, v in pairs(fields) do
    row[k] = v
  end
  here.claude = { ["1"] = recorded or {} }
  agents.publish(here, { row }, now)
  agents.rebuild()
  return config.shared.rows[1].group
end
same("a question needs you", group_of({}, { question = "Shall I?", said_at = now }), "needs")
same(
  "an answered question doesn't",
  group_of({}, { question = "Shall I?", said_at = now - 50, prompted = now }),
  "quiet"
)
same("a permission choice needs you", group_of { state = "blocked" }, "needs")
same("your next step needs you", group_of({}, { ask = "Merge the PR.", recapped = now }), "needs")
same("the agent's next step doesn't", group_of({}, { ask = "I check the logs.", recapped = now }), "quiet")
same("a background task is work", group_of { background = { "Building" } }, "working")
same(
  "an old question is quiet",
  group_of({ updated = now - 3 * 86400 }, { question = "Shall I?", said_at = now }),
  "quiet"
)

print(("%d checks, %d failed"):format(ran, failed))
os.exit(failed == 0 and 0 or 1)
