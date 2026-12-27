-- The folder and branch of an agent, read by collect.sh from made-up sessions.
local support = require("test.support")
local same = support.same

local function run(command)
  local pipe = assert(io.popen(command))
  local out = pipe:read("*a")
  pipe:close()
  return out
end

local home = run("cd \"$(mktemp -d)\" && pwd -P"):gsub("\n", "")
local function sh(script) return run("cd '" .. home .. "' && { " .. script .. "\n} 2>&1") end
local function write(path, content)
  local file = assert(io.open(home .. "/" .. path, "w"))
  file:write(content)
  file:close()
end

sh [[
mkdir -p sessions projects/p plain/notes
export GIT_CONFIG_GLOBAL=/dev/null GIT_AUTHOR_NAME=a GIT_AUTHOR_EMAIL=a@b GIT_COMMITTER_NAME=a GIT_COMMITTER_EMAIL=a@b
for repo in shop blog; do
  git init -q $repo && git -C $repo symbolic-ref HEAD refs/heads/main && git -C $repo commit -q --allow-empty -m one
done
mkdir -p shop/web/src blog/posts
git -C shop worktree add -q -b fix/cart .claude/worktrees/tidy-otter
git clone -q --bare shop store.git && git -C store.git worktree add -q -b sale ../sale-tree
]]

-- One line of a transcript, with a folder inside a message and one of its own.
local LINE = '{"type":"user","message":{"input":{"cwd":"/elsewhere"},"text":"\\"cwd\\":\\"/no\\""},"cwd":"%s/%s"}\n'
local function line(folder) return LINE:format(home, folder) end
local function start(folder)
  write("sessions/7.json", ('{"pid":7,"sessionId":"s-1","cwd":"%s/%s"}\n'):format(home, folder))
end
local function collect(seen)
  local out = run(("CLAUDE_CONFIG_DIR='%s' /bin/sh wip/collect.sh '7:%s'"):format(home, seen or ""))
  local function value(kind) return out:match("7\t" .. kind .. "\t([^\n]*)\n") end
  return value("folder") .. " " .. value("branch"), value("size"), value("cwd")
end
-- Started in one folder, then the transcript names the others.
local function after(from, ...)
  start(from)
  local lines = {}
  for i, folder in ipairs { ... } do
    lines[i] = line(folder)
  end
  write("projects/p/s-1.jsonl", table.concat(lines) .. '{"type":"mode"}\n')
  return (collect())
end

local TREE = "shop/.claude/worktrees/tidy-otter"
same("an agent that stays", after("shop", "shop"), "shop main")
same("a move into a worktree", after("shop", "shop", TREE), "shop fix/cart")
same("deep in a worktree", (sh("mkdir -p " .. TREE .. "/web") and after("shop", TREE .. "/web")), "shop fix/cart")
same("and back out", after("shop", TREE, "shop"), "shop main")
same("started in a worktree", after(TREE, TREE), "shop fix/cart")
same("a worktree of a bare repository", after("plain", "sale-tree"), "store sale")
sh "printf 'gitdir: ../store.git/worktrees/sale-tree\\n' >sale-tree/.git"
same("a worktree that names its repository by a relative path", after("plain", "sale-tree"), "store sale")
same("a move within the repository", after("shop/web", "shop/web/src"), "web main")
same("a move to another repository", after("shop", "blog/posts"), "blog main")
same("a move to a folder without git", after("shop", "plain/notes"), "notes ")
same("a folder that's gone", after("shop", "shop/.claude/worktrees/gone"), "shop main")
same("a start that's gone too", after("gone", "gone"), "gone ")
sh "git -C blog checkout -q --detach"
same("no branch checked out", after("blog", "blog"), "blog ")

-- Later looks read only what's new, and remember the folder.
after("shop", TREE)
local _, size, cwd = collect()
local seen = size .. ":" .. cwd
same("nothing new keeps the folder", (collect(seen)), "shop fix/cart")
sh "echo '{\"type\":\"mode\"}' >>projects/p/s-1.jsonl"
same("nor does news without a folder change it", (collect(seen)), "shop fix/cart")
sh "rm projects/p/s-1.jsonl"
same("a new session has only its start", (collect()), "shop main")

-- The dashboard hands back what was read.
local agents = require("wip.agents")
local machine, rows = { claude = {} }, { { pid = 7 } }
same("the first look has nothing to hand back", agents.recap_args(rows, machine.claude)[1], "7:")
agents.read_recaps(machine, rows, "7\tfolder\tshop\n7\tbranch\tfix/cart\n7\tcwd\t/a b/c:d\n7\tsize\t12\n")
same("the folder is kept", machine.claude["7"].folder, "shop")
same("the next look has the size and folder", agents.recap_args(rows, machine.claude)[1], "7:12:/a b/c:d")

os.execute("rm -r '" .. home .. "'")
