-- Finding the sessions of Pi, Crush, OpenCode and Gemini CLI, and reading them: their scripts run
-- on made-up files, and stand-in processes hold the databases open. Then what the list makes of it.
local support = require("test.support")
local same, now = support.same, support.now
local gather = require("wip.gather")
local readers = require("wip.readers")
local agents = require("wip.agents")
local closing = require("wip.closing")
local config = require("wip.config")

local function run(command)
  local pipe = assert(io.popen(command))
  local out = pipe:read("*a")
  pipe:close()
  return out
end
local function quote(word) return "'" .. word:gsub("'", "'\\''") .. "'" end
local function write(path, content, mode)
  local file = assert(io.open(path, mode or "w"))
  file:write(content)
  file:close()
end
-- A folder as a process sees it: a Mac's temporary folder is behind a link.
local home = run('cd "$(mktemp -d)" && pwd -P'):gsub("%s+$", "")
local shop = home .. "/shop"
run("mkdir -p " .. quote(shop))

local NONE = 99999999
-- o: pid, seen, look, file, state, time, cwd, title
local function sh(script, o)
  local arg = table.concat({
    o.pid or NONE,
    o.seen or "",
    o.look or "1",
    o.file or "",
    o.state or "",
    o.time or "",
    o.cwd or shop,
    o.title or "",
  }, "\t")
  local env = ("HOME=%s PI_CODING_AGENT_DIR= XDG_DATA_HOME= "):format(quote(home))
  return run(env .. ('sh -c "$(cat wip/common.sh wip/%s.sh)" sh '):format(script) .. quote(arg))
end
local function get(out, kind) return out:match("\t" .. kind .. "\t([^\n]*)\n") end

-- Pi: by the second in which it reported.
local pi = home .. "/.pi/agent/sessions/--shop--"
run("mkdir -p " .. quote(pi))
local function pi_file(n) return pi .. "/2026-01-02T03-00-00-000Z_01a00000-0000-7000-8000-00000000000" .. n .. ".jsonl" end
local function pi_start(n, cwd)
  write(
    pi_file(n),
    ('{"type":"session","version":3,"id":"%d","timestamp":"2026-01-02T03:00:00.000Z","cwd":"%s"}\n'):format(n, cwd)
  )
end
local function pi_line(at, role, text, stop)
  return ('{"type":"message","id":"a","parentId":null,"timestamp":"2026-01-02T03:%s.500Z","message":{"role":"%s",'):format(
    at,
    role
  ) .. ('"content":[%s]%s}}\n'):format(
    text and '{"type":"text","text":"' .. text .. '"}' or "",
    stop and ',"stopReason":"' .. stop .. '"' or ""
  )
end
local function pi_at(at, state, file, look)
  return sh("pi", { state = state or "done", time = "2026-01-02T03:" .. at .. ".612345678Z", file = file, look = look })
end
local function pi_n(...) return tonumber((get(pi_at(...), "file") or ""):match("(%d)%.jsonl$")) end
pi_start(1, shop)
pi_start(2, shop)
pi_start(3, "/work/api")
local asked, answered = pi_line("04:05", "user", "Add paging"), pi_line("04:59", "assistant", "Done.", "stop")
write(pi_file(1), asked .. answered, "a")
write(pi_file(2), pi_line("05:30", "user", "Fix the login") .. pi_line("06:10", "assistant", nil, "aborted"), "a")
write(pi_file(3), pi_line("09:00", "assistant", "Elsewhere", "stop"), "a")
same("Pi: the session that ended when it said done", pi_n("05:00"), 1)
same("the session with the prompt it works on", pi_n("05:30", "working"), 2)
same("nothing at that moment", pi_n("08:00"), nil)
same("not a session of another folder", pi_n("09:00"), nil)
same("a new session has nothing yet", pi_n("04:59", "idle", pi_file(1)), nil)
same("an interrupted one may have been left since", pi_n("06:10", "idle"), nil)
same("the match stays without a change", pi_n("08:00", "done", pi_file(1), "0"), 1)
write(pi_file(2), pi_line("04:59", "assistant", "Me too.", "stop"), "a")
same("two at one moment are not certain", pi_n("04:59"), nil)
same("unless it was in one of them", pi_n("04:59", "done", pi_file(1)), 1)
local out = pi_at("04:05", "working")
same("Pi's prompt", get(out, "prompt") .. "\n", asked)
same("Pi's last message", get(out, "said") .. "\n", answered)
same("when it acted", get(out, "acted"), "2026-01-02T03:04:59.500Z")
same("Pi's folder and session", get(out, "folder") .. " " .. get(out, "session"):sub(-1), "shop 1")

-- The databases. Without sqlite3 there's less to see, but no error.
local has_sqlite = run("command -v sqlite3") ~= ""
  and run("command -v ps") ~= ""
  and run("[ -d /proc/self/fd ] || command -v lsof; echo $?"):match("0%s*$")
local db, open_db = home .. "/shop/.crush/crush.db", home .. "/.local/share/opencode/opencode.db"
run(("mkdir -p %s %s"):format(quote(home .. "/shop/.crush"), quote(home .. "/.local/share/opencode")))
same(
  "OpenCode without a database says only where it is",
  sh("opencode", { title = "OC | Paging" }):match("\tfile\t"),
  nil
)
if has_sqlite then
  -- Keeps a database open, as the agent does: that's when its -wal and -shm files are there.
  local function hold(path, sql)
    write(home .. "/made.sql", "pragma journal_mode=wal;\n" .. sql)
    local command = ("(cat %s; while [ ! -e %s ]; do sleep 1; done) | sqlite3 %s >/dev/null 2>&1 & echo $$; wait"):format(
      quote(home .. "/made.sql"),
      quote(home .. "/stop"),
      quote(path)
    )
    run(("sh -c %s >%s 2>/dev/null & sleep 1"):format(quote(command), quote(home .. "/pid")))
    return tonumber((run("cat " .. quote(home .. "/pid"))))
  end
  -- 2026-01-02T03:04:05Z
  local T = 1767323045
  local crush = hold(db, (([[
create table sessions(id text, parent_session_id text, title text, updated_at integer, created_at integer);
create table messages(id text, session_id text, role text, parts text, created_at integer, updated_at integer, finished_at integer);
insert into sessions values ('one', null, 'x', 0, 0), ('two', null, 'x', 0, 0), ('sub', 'one', 'x', 0, 0);
insert into messages values
 ('a', 'one', 'user', '[{"type":"text","data":{"text":"Add \"paging\""}}]', T, T, null),
 ('b', 'one', 'assistant', '[{"type":"text","data":{"text":"Done.\nMerge?"}},{"type":"finish","data":{"reason":"stop"}}]', T+1, T+60, T+60),
 ('c', 'sub', 'assistant', '[]', T+59, T+60, T+60),
 ('d', 'two', 'user', '[{"type":"text","data":{"text":"Fix it"}}]', T+200, T+200, null),
 ('e', 'two', 'assistant', '[{"type":"finish","data":{"reason":"canceled"}}]', T+201, T+230, T+230);
]]):gsub("%f[%w]T%f[%W]", tostring(T))))
  local function crush_at(seconds, state, file, look)
    local time = ("2026-01-02T03:%02d:%02d.9Z"):format(4 + math.floor((5 + seconds) / 60), (5 + seconds) % 60)
    return sh("crush", { pid = crush, state = state or "done", time = time, file = file, look = look })
  end
  local function crush_in(...) return get(crush_at(...), "session") end
  same("Crush: the session that ended when it said done", crush_in(60), "one")
  same("and the one it works on", crush_in(200, "working"), "two")
  same("a new Crush session has nothing yet", crush_in(60, "idle"), nil)
  same("an interrupted Crush session may have been left since", crush_in(230, "idle"), nil)
  same("at another moment nothing is certain", crush_in(400), nil)
  same("a permission doesn't change the session", crush_in(400, "working", db .. "#one"), "one")
  out = crush_at(60)
  same("Crush's prompt", get(out, "prompt"), '{"timestamp":"2026-01-02T03:04:05Z","text":"Add \\"paging\\""}')
  same("Crush's last message", get(out, "said"), '{"timestamp":"2026-01-02T03:05:05Z","text":"Done.\\nMerge?"}')
  same("an empty message says nothing", get(crush_at(200, "working"), "said"), nil)

  local function message(id, session, at, data, part)
    return ("insert into message values ('%s', '%s', %d, '%s');\n"):format(id, session, at * 1000, data)
      .. (part and ("insert into part values ('%s', '%s', %d, '%s');\n"):format(id, session, at * 1000, part) or "")
  end
  local soon = os.time() + 1000 -- after the process started
  local function text_part(words) return '{"type":"text","text":"' .. words .. '"}' end
  local ASK, STOP = '{"role":"user"}', '{"role":"assistant","finish":"stop","time":{"completed":' .. (T + 9) .. "000}}"
  local opencode = hold(
    open_db,
    [[
create table session(id text, parent_id text, directory text, title text, time_archived integer);
create table message(id text, session_id text, time_created integer, data text);
create table part(message_id text, session_id text, time_created integer, data text);
]]
      .. ("insert into session values ('done', null, '%s', 'Paging', null), ('asks', null, '%s', 'It''s a long name', null),"):format(
        shop,
        shop
      )
      .. ("('twin', null, '%s', 'Twin', null), ('twin2', null, '%s', 'Twin', null), ('else', null, '/x', 'Else', null),"):format(
        shop,
        shop
      )
      .. ("('writes', null, '%s', 'Writes', null), ('old', null, '%s', 'Old', null);\n"):format(shop, shop)
      .. message("1", "done", T, ASK, text_part("Add paging"))
      .. message("2", "done", T + 1, STOP, text_part("Added."))
      .. message("3", "asks", soon, ASK, text_part("Run it"))
      .. message("4", "asks", soon + 1, '{"role":"assistant"}', '{"type":"tool","state":{"status":"running"}}')
      .. message("5", "writes", soon, ASK, text_part("Write"))
      .. message("6", "writes", soon + 1, '{"role":"assistant"}', text_part("I'm"):gsub("'", "''"))
      .. message("7", "old", T, ASK, text_part("Before a crash"))
  )
  local function oc(title) return sh("opencode", { pid = opencode, title = title }) end
  same("OpenCode: the session of its title", get(oc("OC | Paging"), "session"), "done")
  same("a name that's cut, with a quote in it", get(oc("OC | It's a lo…"), "session"), "asks")
  same("two with one name are not certain", get(oc("OC | Twin"), "session"), nil)
  same("one in another folder isn't it", get(oc("OC | Else"), "session"), nil)
  same("a new one has no name", get(oc("OpenCode"), "session"), nil)
  out = oc("OC | Paging")
  same("OpenCode's prompt", get(out, "prompt"), '{"timestamp":"2026-01-02T03:04:05Z","text":"Add paging"}')
  same("OpenCode's last message", get(out, "said"), '{"timestamp":"2026-01-02T03:04:06Z","text":"Added."}')
  same("a finished answer is done", get(out, "state"), "done")
  same("a tool may wait for permission", get(oc("OC | It's a lo…"), "state"), nil)
  same("writing is working", get(oc("OC | Writes"), "state"), "working")
  same("a prompt from before it started isn't", get(oc("OC | Old"), "state"), nil)
  write(home .. "/stop", "")
  run("sleep 1.5; rm -f " .. quote(open_db) .. "-*") -- a Mac's sqlite3 leaves them
  same("a closed database isn't opened", get(oc("OC | Paging"), "session"), nil)
  same("nor are files made next to it", run("ls " .. quote(home .. "/.local/share/opencode")), "opencode.db\n")
end

-- Gemini CLI: the only one in its folder, and the prompts typed since it started.
local gemini = home .. "/.gemini/tmp/shop"
run("mkdir -p " .. quote(gemini .. "/chats"))
write(gemini .. "/.project_root", shop)
if run("command -v ps") ~= "" and run("[ -d /proc/self/cwd ] || command -v lsof; echo $?"):match("0%s*$") then
  write(home .. "/gemini", "#!/bin/sh\nwhile :; do sleep 1; done\n")
  run("chmod +x " .. quote(home .. "/gemini"))
  local held = {}
  local function open_gemini()
    local pid = run(
      ("cd %s && { %s >/dev/null 2>&1 & echo $!; sleep 0.3; }"):format(quote(shop), quote(home .. "/gemini"))
    ):match("%d+")
    held[#held + 1] = pid
    return pid
  end
  local function stamp(seconds) return os.date("!%Y-%m-%dT%H:%M:%S.000Z", os.time() + seconds) end
  local function log(...)
    local entries = {}
    for _, e in ipairs { ... } do
      entries[#entries + 1] = ('  {\n    "sessionId": "%s",\n    "messageId": 0,\n    "type": "user",\n'):format(e[1])
        .. ('    "message": "x",\n    "timestamp": "%s"\n  }'):format(stamp(e[2]))
    end
    write(gemini .. "/logs.json", "[\n" .. table.concat(entries, ",\n") .. "\n]")
  end
  local pid = open_gemini()
  local function gem(title, seen, file)
    return sh("gemini", { pid = pid, title = title or "◇ Ready (shop)", seen = seen, file = file })
  end
  local new, old =
    gemini .. "/chats/session-2026-01-02T03-04-aaaaaaaa.jsonl",
    gemini .. "/chats/session-2026-01-02T03-04-bbbbbbbb.json"
  local ask = '{"id":"1","timestamp":"2026-01-02T03:04:05.000Z","type":"user","content":[{"text":"Add paging"}]}'
  local answer = '{"id":"2","timestamp":"2026-01-02T03:04:09.000Z","type":"gemini","content":"Added."}'
  write(
    new,
    '{"sessionId":"aaaaaaaa-1","kind":"main"}\n{"id":"0","timestamp":"2026-01-02T03:04:04.000Z","type":"user",'
      .. '"content":[{"text":"<session_context>"}]}\n'
      .. ask
      .. "\n"
      .. answer
      .. '\n{"id":"3","timestamp":"2026-01-02T03:04:10.000Z","type":"gemini","content":"","toolCalls":[]}\n'
  )
  write(
    old,
    '{\n  "sessionId": "bbbbbbbb-1",\n  "messages": [\n    {\n      "id": "1",\n'
      .. '      "timestamp": "2026-01-02T03:04:05.000Z",\n      "type": "user",\n      "content": [\n        {\n'
      .. '          "text": "Old one"\n        }\n      ]\n    },\n    {\n      "id": "2",\n'
      .. '      "timestamp": "2026-01-02T03:04:09.000Z",\n      "type": "gemini",\n      "content": "Old answer"\n    }\n  ]\n}'
  )
  log({ "bbbbbbbb-1", -900 }, { "aaaaaaaa-1", 2 })
  out = gem()
  same("Gemini: the session prompted since it started", get(out, "file"), new)
  same("Gemini's prompt, without its own", get(out, "prompt"), ask)
  same("its last message with words", get(out, "said"), answer)
  same("and when it acted", get(out, "acted"), "2026-01-02T03:04:10.000Z")
  same("nothing new in Gemini's file", get(gem(nil, get(out, "size"), new), "size"), nil)
  same("ready is done", get(out, "state"), "done")
  same("working", get(gem("✦ Working… (shop)"), "state"), "working")
  same("a question of its own", get(gem("✋ Action Required (shop)"), "state"), "blocked")
  same("a title that says neither", get(gem("Gemini CLI (shop)"), "state"), nil)
  log({ "bbbbbbbb-1", 2 })
  out = gem()
  same("an older version's file", get(out, "prompt"):match('"text": "([^"]*)"'), "Old one")
  same("and its last message", get(out, "said"):match('"content": "([^"]*)"'), "Old answer")
  log({ "bbbbbbbb-1", 2 }, { "aaaaaaaa-1", 3 })
  same("two sessions since then are not certain", get(gem(), "file"), nil)
  log { "bbbbbbbb-1", -900 }
  same("nor is one from before", get(gem(), "file"), nil)
  log { "aaaaaaaa-1", 2 }
  open_gemini()
  same("two in one folder are not certain", get(gem(), "file"), nil)
  same("but their titles are", get(gem(), "state"), "done")
  run("kill " .. table.concat(held, " "))
end
run("rm -rf " .. quote(home))

-- Telling an agent that reports nothing by its process and title.
local call, block = rex.call, rex.block
local panes = {}
rex.block = nil
rex.call = function(what, args)
  if what == "session.list" then return { sessions = { { session_id = "s", label = "" } } } end
  if what == "session.list_clients" then return { clients = {} } end
  if what == "session.view" then
    local windows = {}
    for n in ipairs(panes) do
      windows[n] = {
        window_id = "w" .. n,
        label = "",
        layers = { { kind = "tiled", blocks = {}, layout = { block_id = tostring(n), rect = { 0, 0, 1, 1 } } } },
      }
    end
    return { windows = windows }
  end
  if what == "session.list_blocks" then
    local blocks = {}
    for n in ipairs(panes) do
      blocks[n] = { block_id = tostring(n), window_id = "w" .. n, creator_name = "com.superlogical.terminal" }
    end
    return { blocks = blocks }
  end
  local pane = panes[tonumber(args.block_id)]
  return pane[what:match("%w+[%w_]*$")] or {}
end
local function pane(front, title, owner, records)
  return {
    process = { foreground = front },
    title = { title = title, owner = { pid = owner or front.pid } },
    program_status = { records = records or {} },
  }
end
local GEMINI = { pid = 5, name = "node", argv0 = "node", script = "/usr/local/bin/gemini", cwd = "/work/web-app" }
local OPEN = { pid = 6, name = "opencode.exe", argv0 = "opencode", cwd = "/work/web-app" }
panes = {
  pane(GEMINI, "◇  Ready (web-app)      "),
  pane(OPEN, "OC | Add paging"),
  pane(GEMINI, ""),
  pane(GEMINI, "◇  Ready (web-app)", 4),
  pane({ pid = 7, name = "vim", argv0 = "vim" }, "OpenCode"),
  pane({ pid = 8, name = "node", argv0 = "pi", cwd = "/work/api" }, "π - api", 8, {
    { app = "pi", state = "done", updated_at = "5", owner = { pid = 8 } },
  }),
}
local rows = gather.agents(false, readers.LIST)
local apps = {}
for n, row in ipairs(rows) do
  apps[n] = (row.other and "tab" or row.app .. (row.silent and "!" or "")) .. " " .. (row.cwd or "-")
end
table.sort(apps)
same(
  "Gemini and OpenCode by process and title, not a run without a screen, an old title or an editor",
  table.concat(apps, ", "),
  "gemini! /work/web-app, opencode! /work/web-app, pi /work/api, tab -, tab -, tab -"
)
rex.call, rex.block = call, block

-- What the list makes of it. Here the "JSON" is a name for a table.
local decode = rex.json.decode
local WORDS = {
  ask = { timestamp = tostring(now - 90), content = { { text = "Add paging" } } },
  final = { timestamp = tostring(now - 60), content = "Added.\n\nShall I merge?" },
}
rex.json.decode = function(value) return WORDS[value] end
local here, reader = config.MACHINES[1], readers.LIST[5]
local function row_after(printed)
  local row = {
    key = "k",
    pid = 7,
    app = "gemini",
    title = "◇ Ready (web-app)",
    msg = "",
    silent = true,
    background = {},
    updated = 0,
    tab = { window_id = "w", number = 1, name = "", panes = {} },
    look = { runs = {} },
  }
  readers.read(reader, here, { row }, printed)
  agents.publish(here, { row }, now)
  agents.rebuild()
  return config.shared.rows[1]
end
here.claude = {}
local PLACE = "7\tfolder\tweb-app\n7\tbranch\tpaging\n"
local row = row_after(PLACE .. "7\tstate\tworking\n")
same("a state from its title", row.group .. " " .. row.folder .. " " .. row.branch, "working web-app paging")
local ALL = "7\tfile\t/f\n7\tsession\tgemini-a\n7\tprompt\task\n7\tsaid\tfinal\n7\tacted\t" .. (now - 60) .. "\n"
row = row_after(PLACE .. "7\tstate\tdone\n" .. ALL)
same("a question of an agent without a status", row.group .. ": " .. row.needs, "needs: Shall I merge?")
same("and its summary", row.summary .. " " .. row.id, "Add paging gemini-a")
same("nothing is typed into it", agents.can_type(row), false)
row = row_after(PLACE .. "7\tfile\t/f\n")
same("without a state it's quiet about it", row.state, nil)
row = row_after(PLACE)
same("no session, no old words", row.summary .. (row.prompt or ""), "◇ Ready (web-app)")
same(
  "its tab isn't closed from here",
  closing.refusal(config.shared.rows, row),
  "An agent in this tab doesn't tell Rex whether it works. Close it there."
)
rex.json.decode = decode
here.claude = {}
