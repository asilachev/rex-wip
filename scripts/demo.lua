-- Made-up agents for screenshots. Nothing here reads Rex, a terminal or a file,
-- so nothing of yours can show up. Every run plays the same scene.
local prompt = require("wip.prompt")

local demo = { AWAY = 47 * 60 }
local MIN, HOUR, DAY = 60, 3600, 86400

-- finishes / blocks: seconds into the scene when the agent changes state.
-- screen: what its terminal shows then, read by the same code as a real one.
-- on = 2 puts it on the second machine. said is its last message, asks the question it ends on.
local AGENTS = {
  {
    tab = 1,
    name = "checkout",
    folder = "shop-api",
    branch = "payment-retries",
    state = "working",
    since = 26 * MIN,
    blocks = 11,
    prompt = "Retry failed card payments up to three times, then email the customer",
    what = "Adding automatic retries for failed card payments, with an email to the customer after the third.",
    doing = "Writing tests for the retry schedule",
    msg = "Wants to run the new migration on the staging database",
    screen = {
      ("─"):rep(80),
      " Bash command",
      " Create the payment_retries table on staging",
      "",
      ("╌"):rep(80),
      " npm run migrate -- --env staging --only 0042_payment_retries",
      ("╌"):rep(80),
      "",
      " Do you want to proceed?",
      " ❯ 1. Yes",
      "   2. Yes, and don't ask again for npm run migrate",
      "   3. No",
      "",
      " tab to amend · esc to cancel",
    },
    said = {
      "The retry schedule is in place: after `1 hour`, `1 day` and `3 days`. All **42 tests** pass.",
      "The retries need a new table, so the next step is the migration.",
    },
  },
  {
    tab = 3,
    name = "search",
    folder = "web-app",
    state = "done",
    ago = 9 * MIN,
    prompted = HOUR,
    prompt = "Search takes almost a second. Make it instant.",
    what = "Making product search instant. Results now load in 80 ms, down from 900 ms, using a new index.",
    said = {
      "Every search was reading the whole `products` table. I added an index and measured again, 50 searches each:",
      {
        head = true,
        table = {
          { "Page size", "Median", "On a phone" },
          { "20 results", "**80 ms**", "one screen" },
          { "50 results", "**95 ms**", "two and a half screens" },
        },
      },
    },
    asks = "Once the index is rebuilt, how many results should a page show: **20** or **50**?",
    background = { "Rebuilding the search index" },
    pane = "left",
    beside = "right",
    beside_title = "server logs",
  },
  {
    tab = 2,
    name = "login-test",
    folder = "web-app",
    branch = "fix-login-test",
    state = "working",
    since = 95,
    finishes = 6,
    prompt = "The login test fails about one time in ten. Find out why",
    what = "Finding out why the login test fails about one time in ten. It clicked before the form was ready.",
    doing = "Running the login test 200 times",
    said = {
      "The test clicked **Sign in** before the form was ready. It now waits for the form and passes 200 times out of 200.",
    },
    asks = "Shall I open a pull request?",
  },
  {
    tab = 5,
    name = "dark-mode",
    folder = "ios-app",
    branch = "dark-mode",
    state = "done",
    ago = 64 * MIN,
    prompted = 2 * HOUR,
    prompt = "Add dark mode to every screen",
    what = "Dark mode works on every screen except the calendar. People print that one, so it needs a decision.",
    said = { "Every screen now follows the system setting. The calendar is left, because people print it." },
    asks = "Should the calendar stay white when printing?",
  },
  {
    tab = 2,
    on = 2,
    name = "invoices",
    folder = "billing",
    state = "done",
    ago = 3 * HOUR,
    prompted = 4 * HOUR,
    prompt = "Show prices on invoices in the customer's currency",
    what = "Invoices now show prices in the customer's currency, at the rate of the day they paid.",
    said = {
      "Rates come from the payment itself, so an invoice never changes after it's sent. `EUR` and `USD` are done.",
    },
    asks = "Which currency do EU customers outside the euro see?",
  },
  {
    tab = 6,
    name = "emails",
    folder = "web-app",
    state = "working",
    since = 6 * MIN,
    prompt = "Translate the welcome email",
    what = "Rewriting the welcome email in four languages. English and Spanish are done, Portuguese is next.",
    doing = "Translating the Portuguese version",
  },
  {
    tab = 7,
    name = "api-docs",
    folder = "docs-site",
    state = "working",
    since = 12 * MIN,
    prompt = "Check that every code sample in the API docs runs",
    what = "Checking that all 42 code samples in the API docs run. Two needed a newer import.",
    doing = "Running sample 17 of 42",
  },
  {
    tab = 1,
    on = 2,
    name = "image-cache",
    folder = "shop-api",
    state = "working",
    since = 18 * MIN,
    prompt = "Try it with real traffic numbers before we ship it",
    what = "Load testing the image cache with 500 users at once. So far 94% of images come from the cache.",
    doing = "Load testing with 500 users",
  },
  {
    tab = 3,
    on = 2,
    name = "node-upgrade",
    folder = "infra",
    branch = "node-24",
    state = "working",
    since = 25 * MIN,
    prompt = "Upgrade us to the new Node version",
    what = "Upgrading Node in #318. All but three of the 318 tests pass on the new version.",
    doing = "Fixing `date-utils.test.ts`",
  },
  {
    tab = 4,
    name = "docs",
    folder = "docs-site",
    state = "done",
    ago = 21 * MIN,
    prompted = HOUR,
    what = "The new quickstart is published. It went from eleven steps to four, and each command was run on a clean machine.",
    prompt = "Publish it",
    said = { "Published. Every command in it was run on a clean machine." },
    pane = "left",
    beside = "right",
    beside_title = "preview server",
  },
  {
    tab = 8,
    name = "onboarding",
    folder = "ios-app",
    state = "done",
    ago = DAY,
    prompted = DAY + HOUR,
    what = "The new welcome screens are ready to try on a phone. There are three of them instead of seven.",
    prompt = "Make the welcome screens shorter",
    said = { "Three screens instead of seven." },
  },
  {
    tab = 4,
    on = 2,
    name = "pg-upgrade",
    folder = "infra",
    state = "done",
    ago = 4 * DAY,
    what = "The Postgres upgrade plan is ready and waits for a maintenance night. A rehearsal on a copy took 11 minutes.",
    ask = "Choose a night for the Postgres upgrade.",
    prompt = "Plan the Postgres upgrade",
  },
  {
    tab = 9,
    name = "analytics",
    folder = "web-app",
    state = "done",
    ago = 5 * DAY,
    what = "The dashboards moved to the new warehouse. The old one can be switched off.",
    prompt = "Move the dashboards",
  },
  {
    tab = 10,
    name = "cleanup",
    folder = "web-app",
    state = "done",
    ago = 6 * DAY,
    what = "Removed 31 unused packages in #204. Installing now takes half as long.",
    prompt = "Remove packages we don't use",
  },
}
local TABS =
  { { tab = 11, name = "monitoring", title = "btop" }, { tab = 5, on = 2, name = "scratch", title = "2 shells" } }

local replied, closed = {}, {}

function demo.restart(now)
  demo.started, replied, closed = now, {}, {}
end

function demo.reply(id, text, now) replied[id] = { text = text, at = now } end

function demo.close(id) closed[id] = true end

-- Rows and recaps in the same form as the real ones, so the real code sorts and draws them.
function demo.scene(now, machine)
  if not demo.started then demo.restart(now) end
  local t, rows, claude = now - demo.started, {}, {}
  for i, a in ipairs(AGENTS) do
    local id = "demo-" .. i
    if (a.on or 1) == machine and not closed[id] then
      local state, updated, msg, choice = a.state, demo.started - (a.ago or 0), a.doing, nil
      local prompted = demo.started - (a.since or a.prompted or (a.ago or 0) + HOUR)
      if a.finishes and t >= a.finishes then
        state, updated = "done", demo.started + a.finishes
      elseif a.blocks and t >= a.blocks then
        state, updated, msg = "blocked", demo.started + a.blocks, a.msg
        choice = a.screen and prompt.read(table.concat(a.screen, "\n"), "permission")
      end
      local c = {
        name = a.name,
        folder = a.folder,
        branch = a.branch or "main",
        session = id,
        what = a.what,
        ask = a.ask,
        prompt = a.prompt,
        prompted = prompted,
        recapped = now,
        acted = updated,
      }
      if state ~= "working" then
        c.said, c.question, c.said_at = a.said, a.asks, updated
      end
      local background = a.background or {}
      if replied[id] then
        state, msg, background, choice = "working", "Working on your answer", {}, nil
        c.prompt, c.prompted, c.question = replied[id].text, replied[id].at, nil
        c.said, c.said_at = a.said, updated
      end
      claude[tostring(i)] = c
      local panes = { { block_id = id, place = a.pane } }
      if a.beside then panes[2] = { block_id = id .. "-beside", place = a.beside, title = a.beside_title } end
      rows[#rows + 1] = {
        key = id,
        pid = i,
        block_id = id,
        session_id = "demo",
        app = "claude-code",
        title = a.name,
        tab = { window_id = id, number = a.tab, name = a.name, panes = panes },
        look = { mark = state, runs = { [id .. "-beside"] = a.beside_title } },
        background = background,
        state = state,
        msg = msg or "",
        choice = choice,
        updated = updated,
      }
    end
  end
  for i, tab in ipairs(TABS) do
    local id = "demo-tab-" .. i
    if (tab.on or 1) == machine and not closed[id] then
      rows[#rows + 1] = {
        key = id,
        pid = 0,
        block_id = id,
        session_id = "demo",
        app = "",
        title = tab.title,
        tab = { window_id = id, number = tab.tab, name = tab.name, panes = { { block_id = id } } },
        look = { mark = "", runs = { [id] = tab.title } },
        background = {},
        updated = 0,
        msg = "",
        other = true,
      }
    end
  end
  return rows, claude
end

-- Made-up CPU use, in the form the dashboard keeps.
function demo.load(last, steps, machine)
  local load = {}
  for n = last - steps, last do
    local wave = 0.55
      + 0.3 * math.sin(n * 0.16 + machine * 2)
      + 0.2 * math.sin(n * 0.43 + machine)
      + 0.12 * math.sin(n * 1.7 + machine * 3)
    load[n] = { used = 0.35 * math.max(0, wave), span = 1 }
  end
  return load
end

return demo
