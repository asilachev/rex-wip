-- What reaches out of the dashboard: opening an agent's tab, and sending it a reply or a choice,
-- and closing a tab.
local config = require("wip.config")
local text = require("wip.text")
local agents = require("wip.agents")
local remote = require("wip.remote")
local gather = require("wip.gather")
local prompt = require("wip.prompt")
local tabs = require("wip.tabs")

local shared, demo = config.shared, config.demo
local clean = text.clean
local name_of, rebuild = agents.name_of, agents.rebuild
local run_on = remote.run_on

-- A reply that didn't arrive goes back to being a draft.
local function not_sent(row, text)
  shared.answered[row.id], shared.drafts[row.id] = nil, text
  rebuild()
end

-- Focuses the agent's pane, then has the app show its tab. An app keeps its own
-- tab when something else moves the focus, so it has to be asked.
local OPEN = [[
rex.call("session.attach", { session_id = data.session_id })
local ok, err = rex.call("session.focus_block", { session_id = data.session_id, block_id = data.block_id })
local apps, client_id = 0, nil
for _, c in ipairs(ok and (rex.call("client.list", {}) or {}).clients or {}) do
  if c.info and c.info.kind == "app" and (c.info.label == data.app or not data.app) then
    apps, client_id = apps + 1, c.client_id
  end
end
if ok and apps ~= 1 then ok, err = nil, "your Rex app isn't connected to it" end
if ok then
  ok, err = rex.call("client.perform", {
    client_id = client_id, action = "session.select",
    args = { session_id = data.session_id, window_id = data.window_id },
  })
end
print(rex.json.encode{ ok = ok ~= nil and ok ~= false, err = err and tostring(err) or "" })
]]

-- Finds the dashboard's own tab in the session of the pop-over, or makes one.
local function tab_for(from)
  for _, session in ipairs(assert(rex.call("session.list", {})).sessions or {}) do
    local id, here, found = session.session_id, false, nil
    for _, b in ipairs((rex.call("session.list_blocks", { session_id = id }) or {}).blocks or {}) do
      if b.block_id == from then
        here = true
      elseif b.creator_name == config.PLUGIN and b.window_id then
        found = b
      end
    end
    if here and found then return { session_id = id, window_id = found.window_id, block_id = found.block_id } end
    if here then
      local new, err = rex.call("session.new_window", {
        session_id = id,
        window_label = "WIP",
        layout = { block = { flavor = config.FLAVOR, label = "WIP" } },
      })
      return new and { session_id = id, window_id = new.window_id, block_id = new.block_ids[1] }, err
    end
  end
  return nil, "this pop-over isn't in a session"
end

local function go_to(go, done)
  if go.tab and not demo then
    local tab, err = tab_for(go.from)
    if not tab then
      shared.say("Could not open a tab: " .. clean(err), true)
      return done(false)
    end
    go.session_id, go.window_id, go.block_id = tab.session_id, tab.window_id, tab.block_id
  end
  if demo then
    shared.say("Demo: this would open the agent's tab.")
    return done(false)
  end
  local function finish(ok, err)
    if ok then return done(true) end
    err = clean(err)
    if err:find("refused") or err:find("not accepting") then
      shared.say("Rex blocked the switch. Turn on Remote Control in Rex: Settings > General.", true)
    else
      shared.say("Could not open the tab: " .. err, true)
    end
    done(false)
  end
  -- The app showing the dashboard owns it, so that's the one to switch. The
  -- dashboard can't look this up itself: it would wait for its own answer.
  local me = rex.block(go.from)
  local size = me and me:size {}
  local client_id = size and size.owner
  if go.machine.remote then
    -- The app has its own connection to each machine, under the same name.
    local app
    for _, c in ipairs((rex.call("client.list", {}) or {}).clients or {}) do
      if c.client_id == client_id and c.info then app = c.info.label end
    end
    shared.say("Opening it on " .. go.machine.name .. "…")
    return run_on(
      go.machine,
      {
        session_id = go.session_id,
        block_id = go.block_id,
        window_id = go.window_id,
        app = app,
      },
      OPEN,
      function(answer, err)
        if answer and answer.ok then shared.note = nil end
        finish(answer and answer.ok, answer and answer.err or err)
      end
    )
  end
  local ok, err = rex.call("session.focus_block", { session_id = go.session_id, block_id = go.block_id })
  if not ok then return finish(false, err) end
  if not client_id then return done(true) end
  finish(rex.call("client.perform", {
    client_id = client_id,
    action = "session.select",
    args = { session_id = go.session_id, window_id = go.window_id },
  }))
end

local SEND = [[
rex.call("session.attach", { session_id = data.session_id })
local status = gather.ask(data.session_id, data.block_id, "program_status")
local answer = { result = "gone" }
for _, r in ipairs(status and status.records or {}) do
  if not r.id and r.owner and r.owner.pid == data.pid then
    if r.state == "blocked" then answer = { result = "blocked" } break end
    -- Rex 1.1 pastes, as the app does. Rex 1.0 doesn't know the call, so there it's typed.
    -- After any other error the text may have arrived, and typing it would send it twice.
    local pasted, problem = rex.call("com.superlogical.terminal.input", {
      session_id = data.session_id, block_id = data.block_id,
      args = { parts = { { paste = data.text }, { key = "enter" } } },
    })
    if pasted then answer = { result = "sent" } break end
    if not tostring(problem):find("method_not_found", 1, true) then
      answer = { result = "failed", err = tostring(problem) }
      break
    end
    local to = { "-s", data.session_id, "-b", data.block_id }
    local sent, err = rex.exec({ "rex", "send", to[1], to[2], to[3], to[4] }, { stdin = data.text, timeout = 8 })
    if sent and sent.ok then
      sent, err = rex.exec({ "rex", "send-key", to[1], to[2], to[3], to[4], "enter" }, { timeout = 8 })
    end
    answer = sent and sent.ok and { result = "sent" } or { result = "failed", err = tostring(err or sent.stderr) }
    break
  end
end
print(rex.json.encode(answer))
]]

-- Types a reply into an agent's terminal, if that agent is still there to read it.
local function deliver(row, text)
  if demo then
    demo.reply(row.id, text, rex.time.now())
    return shared.say("Sent to " .. name_of(shared.rows, row))
  end
  if row.machine.remote then
    shared.say("Sending to " .. name_of(shared.rows, row) .. "…")
    return run_on(
      row.machine,
      {
        session_id = row.session_id,
        block_id = row.block_id,
        pid = row.pid,
        text = text,
      },
      SEND,
      function(answer, err)
        local result = answer and answer.result
        if result == "sent" then
          shared.say("Sent to " .. name_of(shared.rows, row))
        elseif result == "blocked" then
          not_sent(row, text)
          shared.say("Not sent: it's now waiting for a choice. Press enter to answer it in its tab.")
        elseif result == "gone" then
          not_sent(row, text)
          shared.say("Not sent: " .. name_of(shared.rows, row) .. " is no longer running.")
        else
          not_sent(row, text)
          shared.say("Maybe not sent, so check it: " .. clean(answer and answer.err or err), true)
        end
        row.machine.next = 0
      end
    )
  end
  local handle = rex.block(row.block_id)
  local status = handle and handle:program_status {}
  for _, r in ipairs(status and status.records or {}) do
    if not r.id and r.owner and r.owner.pid == row.pid then
      if r.state == "blocked" then
        not_sent(row, text)
        shared.say("Not sent: it's now waiting for a choice. Press enter to answer it in its tab.")
        return
      end
      local ok, err = handle:input { parts = { { paste = text }, { key = "enter" } } }
      if not ok then not_sent(row, text) end
      shared.say(ok and "Sent to " .. name_of(shared.rows, row) or "Not sent: " .. clean(err))
      return
    end
  end
  not_sent(row, text)
  shared.say("Not sent: " .. name_of(shared.rows, row) .. " is no longer running.")
end

local CHOOSE = [[
rex.call("session.attach", { session_id = data.session_id })
print(rex.json.encode(prompt.answer(gather, data)))
]]

-- Presses a choice in an agent's terminal, if it still shows the prompt it was picked
-- from. The machine it runs on checks that and presses it in one step.
local function choose(row, choice, n)
  local name = name_of(shared.rows, row)
  if demo then
    demo.reply(row.id, choice.options[n].label, rex.time.now())
    return shared.say("Sent to " .. name)
  end
  local function finish(answer, err)
    local result = answer and answer.result
    if result == "sent" then return shared.say("Sent to " .. name) end
    shared.answered[row.id] = nil
    rebuild()
    if result == "changed" then
      shared.say("Not sent: " .. name .. " no longer shows that prompt.", true)
    elseif result == "gone" then
      shared.say("Not sent: " .. name .. " is no longer running.")
    else
      shared.say("Maybe not sent, so check it: " .. clean(answer and answer.err or err), true)
    end
  end
  local data = { session_id = row.session_id, block_id = row.block_id, pid = row.pid, n = n, choice = choice }
  if not row.machine.remote then return finish(prompt.answer(gather, data)) end
  shared.say("Sending to " .. name .. "…")
  run_on(row.machine, data, CHOOSE, function(answer, err)
    finish(answer, err)
    row.machine.next = 0
  end)
end

local CLOSE = [[
rex.call("session.attach", { session_id = data.session_id })
print(rex.json.encode(tabs.close(gather, data)))
]]

-- Closes a row's tab, if it's still as it was when you were asked (mark). The machine
-- it runs on checks that and closes it in one step.
local function close_tab(row, mark)
  local name, id = name_of(shared.rows, row), row.tab.window_id
  local function finish(answer, err)
    local result = answer and answer.result
    if result == "closed" or result == "gone" then
      local left = {}
      for _, other in ipairs(row.machine.rows) do
        if not other.tab or other.tab.window_id ~= id then left[#left + 1] = other end
      end
      row.machine.rows = left
      rebuild()
      shared.say(result == "closed" and "Closed " .. name or name .. " was closed already.")
    elseif result == "changed" then
      shared.say("Not closed: something changed in " .. name .. ".", true)
    else
      shared.say("Maybe not closed, so check it: " .. clean(answer and answer.err or err), true)
    end
  end
  if demo then
    demo.close(row.id)
    return finish { result = "closed" }
  end
  local data = { session_id = row.session_id, window_id = id, mark = mark }
  if not row.machine.remote then return finish(tabs.close(gather, data)) end
  shared.say("Closing " .. name .. "…")
  run_on(row.machine, data, CLOSE, function(answer, err)
    finish(answer, err)
    row.machine.next = 0
  end)
end

return {
  go_to = go_to,
  deliver = deliver,
  choose = choose,
  close_tab = close_tab,
  SEND = SEND, -- for the tests
}
