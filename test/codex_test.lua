-- Matching Codex agents to their sessions, and reading those: codex.sh runs on made-up
-- files, and stand-in processes hold some of them open.
local support = require("test.support")
local same, drawn, now = support.same, support.drawn, support.now
local gather = require("wip.gather")
local readers = require("wip.readers")
local agents = require("wip.agents")
local config = require("wip.config")
local message = require("wip.message")

local codex = readers.LIST[1]

local function run(command)
  local pipe = assert(io.popen(command))
  local out = pipe:read("*a")
  pipe:close()
  return out
end
local function quote(word) return "'" .. word:gsub("'", "'\\''") .. "'" end

local home = run("mktemp -d"):gsub("%s+$", "")
local day = home .. "/sessions/2026/01/02"
run("mkdir -p " .. day)
local function write(path, content, mode)
  local file = assert(io.open(path, mode or "w"))
  file:write(content)
  file:close()
end

-- Session n as Codex 0.178 writes one. more goes into its first line.
local function id_of(n) return ("01a00000-0000-7000-8000-%012d"):format(n) end
local function file_of(n) return day .. "/rollout-2026-01-02T03-04-05-" .. id_of(n) .. ".jsonl" end
local function start(n, name, cwd, more)
  write(
    file_of(n),
    ('{"timestamp":"5","type":"session_meta","payload":{"id":"%s","cwd":"%s",%s"base_instructions":{"text":"%s"}}}\n'):format(
      id_of(n),
      cwd,
      more or "",
      ("x"):rep(9000)
    )
  )
  if name then
    write(
      home .. "/session_index.jsonl",
      ('{"id":"%s","thread_name":"%s","updated_at":"5"}\n'):format(id_of(n), name),
      "a"
    )
  end
end
local function item(at, kind, text)
  return ('{"timestamp":"%d","type":"event_msg","payload":{"type":"item_completed","turn_id":"t","item":{"type":"%s",'):format(
    at,
    kind
  ) .. ('"content":[{"type":"text","text":"%s"}]}}}\n'):format(text)
end

local SCRIPT = ' sh -c "$(cat wip/common.sh wip/codex.sh)" sh '
local function sh(pid, title, seen, look, file)
  local row = { app = "codex", pid = pid, title = title }
  local cached = { size = seen, file = file, mark = look == "0" and gather.mark(row) }
  local args = gather.reader_args(codex, { row }, { [tostring(pid)] = cached })
  return run("CODEX_HOME=" .. quote(home) .. SCRIPT .. quote(args[1]))
end
local function get(out, kind) return out:match("\t" .. kind .. "\t([^\n]*)\n") end
local function matched(...)
  local file = get(sh(...), "file")
  return file and tonumber(file:match("(%d+)%.jsonl$"))
end

-- Which session. No process has this number.
local NONE = 99999999
start(1, "Add paging", "/work/web-app")
start(2, "Fix the login", "/work/web-app")
start(3, 'Say \\"hi\\" to everyone who opens the page for the first time', "/work/web-app/src")
start(4, "Fix the login", "/work/api")
same("two in one folder are told apart by name", matched(NONE, "Add paging | web-app"), 1)
same("the same name in two folders, by folder", matched(NONE, "Fix the login | api"), 4)
same("the project can come first", matched(NONE, "api | Fix the login"), 4)
same("branch between items and progress last", matched(NONE, "Fix the login | main | api | Tasks 2/5"), 4)
same("progress after the name", matched(NONE, "⠋ api | Fix the login | Tasks 2/5"), 4)
same("when the count changes", matched(NONE, "[ ! ] Action Required | api | Fix the login | Tasks 3/5"), 4)
same("activity between items", matched(NONE, "api ⠋ Fix the login"), 4)
same("trailing activity", matched(NONE, "api | Fix the login ⠦"), 4)
same("a different visible project is also a candidate", matched(NONE, "api | Fix the login | web-app"), nil)
start(10, "api", "/work/shop")
start(11, "shop", "/work/api")
same("both orders fit different threads", matched(NONE, "api | shop"), nil)
start(12, "Plan | draft", "/work/tools")
same("an embedded multi-part name", matched(NONE, "Ready | Plan | draft | tools | main"), 12)
start(23, "tools | design", "/work/tools")
same("a project inside the name is not separate evidence", matched(NONE, "tools | design | main"), nil)
start(18, "Build | Tasks 2/5", "/work/api")
same("a literal progress suffix", matched(NONE, "api | Build | Tasks 2/5"), 18)
start(19, "Build", "/work/api")
same("a name and a progress label can look identical", matched(NONE, "api | Build | Tasks 2/5"), nil)
same("a distinct count resolves the ambiguity", matched(NONE, "api | Build | Tasks 3/5"), 19)
same("a cut name in a folder of the project", matched(NONE, 'Say "hi" to everyone who o... | web-app'), 3)
same("a cut folder", matched(NONE, "Fix the login | ap..."), 4)
same("another folder doesn't match", matched(NONE, "Add paging | api"), nil)
same("a new session has no name yet", matched(NONE, "web-app"), nil)
write(home .. "/session_index.jsonl", ('{"id":"%s","thread_name":"Paging"}\n'):format(id_of(1)), "a")
same("a renamed session has its new name", matched(NONE, "Paging | web-app"), 1)
same("and not the old one", matched(NONE, "Add paging | web-app"), nil)
start(5, "Paging", "/work/web-app")
same("two that fit are not certain", matched(NONE, "Paging | web-app"), nil)
same("without a change the match stays", matched(NONE, "Paging | web-app", "", "0", file_of(1)), 1)
same("after one it's looked for again", matched(NONE, "web-app", "", "1", file_of(1)), nil)
write(day .. "/rollout-2026-01-02T03-04-05-" .. id_of(6) .. ".jsonl", '{"kind":"something new"}\n')
write(home .. "/session_index.jsonl", ('{"id":"%s","thread_name":"Six"}\n'):format(id_of(6)), "a")
local git = "git -c user.name=a -c user.email=a@example.com -C " .. quote(home .. "/shop")
run("git init -q " .. quote(home .. "/shop") .. " && " .. git .. " commit -q --allow-empty -m x")
run(git .. " worktree add -q -b paging ../paging-tree 2>&1")
start(9, "Page it", home .. "/paging-tree")
local tree = sh(NONE, "Page it | paging-tree")
same("a worktree goes by its repository's name", get(tree, "folder"), "shop")
same("with its own branch", get(tree, "branch"), "paging")
same("another format says nothing", sh(NONE, "Six | web-app"), "")
same("nor does a missing folder", run("CODEX_HOME=/nowhere" .. SCRIPT .. quote("9\t\t1\t\t\t\t\tA | b") .. " 2>&1"), "")

-- Which session, from the files a process has open. The stand-in's wrapper is the known process.
if run("command -v ps") ~= "" and run("[ -d /proc/self/fd ] || command -v lsof; echo $?"):match("0%s*$") then
  local held = {}
  local function hold(name, ...)
    local files = ""
    for n, session in ipairs { ... } do
      files = files .. " " .. (n + 2) .. "<" .. quote(file_of(session))
    end
    -- A script, since some systems' sleep won't run under another name.
    write(home .. "/" .. name, "#!/bin/sh\nwhile :; do sleep 1; done\n")
    run("chmod +x " .. quote(home .. "/" .. name))
    local command = "CODEX_HOME=" .. quote(home) .. " " .. quote(home .. "/" .. name) .. " 60" .. files .. " & echo $$; wait"
    local pid = run(
      "sh -c "
        .. quote(command)
        .. " >"
        .. quote(home .. "/pid")
        .. " 2>/dev/null & sleep 0.3; cat "
        .. quote(home .. "/pid")
    )
    held[#held + 1] = tonumber(pid)
    return tonumber(pid)
  end
  start(7, nil, "/work/web-app", '"source":{"subagent":{"other":"review"}},')
  start(8, nil, "/work/web-app")
  same("its own open file, and no subagent's", matched(hold("codex", 7, 8), "web-app"), 8)
  same("two open files are not certain", matched(hold("codex", 2, 8), "web-app"), nil)
  same("a shared server's files aren't its own", matched(hold("codex-app-server", 8), "web-app"), nil)
  same("of two with one name, the open one", matched(NONE, "Paging | web-app"), nil)
  hold("codex", 5)
  same("once it is open", matched(NONE, "Paging | web-app"), 5)
  for _, pid in ipairs(held) do
    run("pkill -P " .. pid .. " 2>/dev/null; true")
  end
end

-- What's read
local function add(n, text) write(file_of(n), text, "a") end
add(4, item(10, "UserMessage", "Fix it") .. item(20, "AgentMessage", "Done. Shall I merge?"))
local out = sh(NONE, "Fix the login | api")
same("the prompt", get(out, "prompt"), (item(10, "UserMessage", "Fix it"):gsub("\n", "")))
same("the last message", get(out, "said"), (item(20, "AgentMessage", "Done. Shall I merge?"):gsub("\n", "")))
same("the folder", get(out, "folder"), "api")
same("the session", get(out, "session"), id_of(4))
local size = get(out, "size")
same("nothing new, nothing read", get(sh(NONE, "Fix the login | api", size, "0", file_of(4)), "size"), nil)
local line = item(30, "UserMessage", "Yes")
add(4, line:sub(1, 40))
out = sh(NONE, "Fix the login | api", size, "0", file_of(4))
same("half a line waits", (get(out, "prompt") or "none") .. (get(out, "size") or size), "none" .. size)
add(4, line:sub(41))
out = sh(NONE, "Fix the login | api", size, "0", file_of(4))
same("until it's whole", get(out, "prompt"), (line:gsub("\n", "")))
same("and only what's new is read", get(out, "said"), nil)
add(4, (('{"type":"response_item","payload":{"type":"other","text":"%s"}}\n'):format(("y"):rep(999))):rep(2100))
same("a prompt far back in a long session", get(sh(NONE, "Fix the login | api"), "prompt"), (line:gsub("\n", "")))

-- Two terminals with a CODEX_HOME each, and a session with the same title in both (#28).
local first = home
local lua = run("command -v " .. quote(arg[-1] or "lua")):gsub("%s+$", "")
local function open_codex(where, wrapped)
  local command = "env " .. (where and "CODEX_HOME=" .. quote(where) or "-u CODEX_HOME") .. " HOME=" .. quote(first)
  -- Lua under Codex's name: a Mac hides the environment of its own programs, such as sh.
  command = command .. " " .. quote(first .. "/bin/codex") .. " -e 'os.execute(\"sleep 20\")'"
  if wrapped then command = "sh -c " .. quote(command .. "; :") end
  return tonumber(run(command .. " >/dev/null 2>&1 & echo $!"))
end
if run("command -v ps") ~= "" and lua ~= "" then
  run("mkdir -p " .. quote(first .. "/bin") .. " && ln -s " .. quote(lua) .. " " .. quote(first .. "/bin/codex"))
  local TITLE = "Twin | api"
  local function a_home(name, n, prompt)
    home = first .. "/" .. name
    day = home .. "/sessions/2026/01/02"
    run("mkdir -p " .. quote(day))
    start(n, "Twin", "/work/api")
    add(n, item(50, "UserMessage", prompt))
    return home, file_of(n)
  end
  local _, plain_file = a_home(".codex", 21, "In the usual home")
  local other, other_file = a_home("other home", 22, "In the other home")
  -- What's printed about each of some agents, by their process.
  local function look(agents, server)
    local args = {}
    for i, one in ipairs(agents) do
      args[i] = quote(table.concat({ one.pid, "", one.file and "0" or "1", one.file or "", "", "", "", TITLE }, "\t"))
    end
    local from = " HOME=" .. quote(first) .. (server and " CODEX_HOME=" .. quote(server) or "")
    local printed, by = run("env -u CODEX_HOME" .. from .. SCRIPT .. table.concat(args, " ")), {}
    for i, one in ipairs(agents) do
      local prompt = ("\n" .. printed):match("\n" .. one.pid .. "\tprompt\t([^\n]*)") or "none"
      by[i] = prompt:match("In the %w+ home") or prompt
    end
    return table.concat(by, ", ")
  end
  local a, b, c = { pid = open_codex() }, { pid = open_codex(other) }, { pid = open_codex(other, true) }
  run "sleep 0.3"
  local BOTH = "In the usual home, In the other home"
  same("each terminal has its own home", look { a, b }, BOTH)
  same("in any order, also behind a wrapper", look { c, a }, "In the other home, In the usual home")
  same("whatever the server's own home is", look({ a, b }, other), BOTH)
  same("the usual home alone", look { a }, "In the usual home")
  a.file, b.file = other_file, plain_file
  same("a match from one home isn't reused for another", look { a, b }, BOTH)
  a.file, b.file = plain_file, other_file
  same("and stays in its own", look { a, b }, BOTH)
  a.file, b.file = nil, nil
  same("if its process doesn't say and both homes fit, neither is shown", look { { pid = NONE }, b }, "none, In the other home")
  same("with one home there's no doubt", look { { pid = NONE } }, "In the usual home")
  local lost = { pid = open_codex(first .. "/not here") }
  run "sleep 0.3"
  same("a home that can't be opened isn't mistaken for another", look { lost, a }, "none, In the usual home")
  for _, one in ipairs { a, b, c, lost } do
    run("pkill -P " .. one.pid .. " 2>/dev/null; kill " .. one.pid .. " 2>/dev/null; true")
  end
  home = first
end
run("rm -rf " .. quote(first))

-- What the list makes of it. Here the "JSON" is a name for a table.
local decode = rex.json.decode
local function event(at, payload) return { timestamp = tostring(at), payload = payload } end
local function text_item(kind, words)
  return { type = "item_completed", item = { type = kind, content = { { type = "text", text = words } } } }
end
local EVENTS = {
  ask = event(now - 90, text_item("UserMessage", "Fix the login page")),
  yes = event(now - 10, { type = "user_message", message = "Yes" }),
  commentary = event(now - 80, text_item("AgentMessage", "Looking.")),
  final = event(now - 60, { type = "task_complete", last_agent_message = "Fixed.\n\nShall I merge?" }),
  odd = { payload = { type = "item_completed", item = { type = "UserMessage", content = "?" } } },
}
rex.json.decode = function(value) return EVENTS[value] end
local here = config.MACHINES[1]
local function row_after(title, printed, updated)
  local row = {
    key = "k",
    pid = 7,
    title = title,
    app = "codex",
    msg = "",
    state = "done",
    updated_at = tostring(updated or now - 60),
    background = {},
  }
  local args = gather.reader_args(codex, { row }, here.claude)
  readers.read(codex, here, { row }, printed)
  agents.publish(here, { row }, now)
  agents.rebuild()
  return config.shared.rows[1], args[1]
end
here.claude = {}
local FILE = "7\tfile\t/s/rollout-2026-01-02T03-04-05-" .. id_of(4) .. ".jsonl\n7\tfolder\tapi\n7\tbranch\tlogin\n"
local ALL = FILE .. "7\tprompt\task\n7\tsaid\tfinal\n7\tacted\t" .. (now - 60) .. "\n7\tsize\t500\n"
local row, arg = row_after("⠙ Fix the login | api", ALL)
same("the spinner isn't part of the name", arg, "7\t\t1\t\tdone\t" .. (now - 60) .. "\t\tFix the login | api")
same("a Codex question needs you", row.group .. ": " .. row.needs, "needs: Shall I merge?")
same("the summary is what it was asked for", row.summary, "Fix the login page")
same("the message", drawn(message.message_lines(row.said, 40)), "Fixed.")
same("folder and branch", row.folder .. " " .. row.branch, "api login")
row, arg = row_after("[ ! ] Action Required | Fix the login | api", FILE)
same(
  "a known session isn't searched for",
  arg,
  "7\t500\t0\t/s/rollout-2026-01-02T03-04-05-"
    .. id_of(4)
    .. ".jsonl\tdone\t"
    .. (now - 60)
    .. "\t\tFix the login | api"
)
same("and stays known", row.question, "Shall I merge?")
row, arg = row_after("Fix the login | api", FILE .. "7\tprompt\tyes\n", now - 5)
same("news make it look again", arg:match("^7\t500\t(%d)"), "1")
same("an answer in Codex settles the question", row.question, nil)
row = row_after("Fix the login | api", FILE .. "7\tprompt\todd\n7\tsaid\todd\n7\tsaid\tunknown\n")
same("odd events change nothing", row.summary, "Yes")
row = row_after("api", "")
same("no match, no old summary", row.summary .. (row.folder or ""), "")
same(
  "Claude Code's script skips Codex",
  #agents.recap_args({ { pid = 7, app = "codex" }, { pid = 8, app = "claude-code" } }, {}),
  1
)
rex.json.decode = decode
here.claude = {}
