-- Reading messages, wrapping text and sorting agents.
local support = require("test.support")
local same, drawn, now = support.same, support.drawn, support.now
local text = require("wip.text")
local message = require("wip.message")
local agents = require("wip.agents")
local config = require("wip.config")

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

-- Names and summaries (#32)
local function named(title, tab, recorded, app)
  group_of({ title = title, tab = tab and { name = tab, window_id = "w", panes = {} }, app = app }, recorded)
  local row = config.shared.rows[1]
  return agents.name_of(config.shared.rows, row) .. " / " .. row.about
end
same("no spinner in a name, and no title twice", named("⠴ Fix login | api", nil, nil, "codex"), "Fix login | api / ")
same(
  "nor what Codex adds while it waits",
  named("[ ! ] Action Required | Fix login | api", nil, nil, "codex"),
  "Fix login | api / "
)
same(
  "the title says more than a tab's name",
  named("⠴ Fix login | api", "codex", nil, "codex"),
  "codex / Fix login | api"
)
same("but not when they're the same", named("Fix login", "Fix login"), "Fix login / ")
same("your prompt is a summary", named("⠴ Fix login | api", nil, { prompt = "Fix it" }, "codex"), "Fix login | api / Fix it")
