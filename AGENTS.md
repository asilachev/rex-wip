# AGENTS.md

Guidance for AI coding agents, and for humans, working in this repository. `CLAUDE.md` imports
it, so Claude Code, Codex and any other agent read the same rules.

## Project card

| | |
| --- | --- |
| **What** | rex-wip, a dashboard of the coding agents running in Rex: what each one is doing, and which ones wait for you. A Rex block in Lua |
| **Visibility** | public, MIT |
| **Live** | the landing page, `https://rex-wip.silachev.com`: a push to `master` that changes `site/` publishes it on GitHub Pages. The dashboard itself is installed with `git clone`, so `master` is what people get |
| **Autonomy** | ship |
| **Footprint** | full |
| **Stays here** | anything from real sessions: tab names, folders, summaries, messages, machine names and screenshots of them; the design file `~/Graphics/rex-wip.pen`; drafts of posts and their images in `media/`. The dashboard sends nothing anywhere but to the machines its user adds |
| **Layers** | core, design, public |

## Read these first

| Doc | Contains |
| --- | --- |
| [`README.md`](README.md) | What it does, the names of its parts, the keys and where its data comes from |
| [`docs/settings.md`](docs/settings.md) | Every setting, with examples |
| [`docs/design.md`](docs/design.md) | The design file, the parts, what Rex limits and the owner's taste |
| [`docs/decisions.md`](docs/decisions.md) | The owner's decisions |
| [`CHANGELOG.md`](CHANGELOG.md) | The versions |

## Ground rules

- **The owner's checkout is their live dashboard.** Develop in a worktree, and bring in a change
  when it works. `rex config reload` loads it.
- **Never test in the owner's Rex.** Don't create, close or type into its sessions: start a Rex
  server in a container, as `scripts/shots.sh` does.
- **Images come from made-up agents only** (`scripts/demo.lua`), never from a real dashboard.
- **Only a reply or a choice writes to an agent,** and only when the user sends it. Everything else reads.
- **A choice is sent only to the prompt the user saw.** `prompt.lua` reads one layout and gives up on
  any doubt, and compares again on the agent's machine right before the key.
- **Only `x` and then `y` closes a tab,** and only a quiet one that didn't change since the question.
  `tabs.lua` checks that on its machine right before closing.
- **Nothing to install on other machines.** `gather.lua`, `prompt.lua`, `tabs.lua`, `cpu.sh`,
  `collect.sh`, `common.sh` and the scripts in `readers.lua` are sent over SSH each time, so they use
  only what a plain macOS or Linux has, and `sqlite3` where it's there.
- **`~/.local/state/rex-wip.json` keeps loading** after every change (Core → Code).
- **Text from agents is data.** It's shown, never run.

## Commands

| Name | Command |
| --- | --- |
| `check` | `scripts/check.sh`: luacheck, shellcheck and the tests; stylua too when it's installed |
| `test` | `lua test/run.lua`, with Lua 5.1 or later |
| `build` | none |
| `shots` | `scripts/shots.sh`: the images in `docs/images/` and `site/images/`, from made-up agents. Needs Docker and Chrome, and takes about a minute. Commit only the images that changed |
| `live` | `scripts/live.sh`: compares every file of the published site with `site/` |

Without luacheck on the machine, run `check` in a container:

```sh
docker run --rm -v "$PWD":/r:ro -w /r debian:stable-slim sh -c \
  'apt-get update -qq && apt-get install -y -qq lua5.1 lua-check shellcheck sqlite3 git >/dev/null && LUA=lua5.1 scripts/check.sh'
```

**A release** is a `CHANGELOG.md` entry, the same version in `wip/config.lua`, a `vX.Y.Z` tag on
`master`, and a GitHub release with that entry as its text.

## Code layout

| Path | Contains |
| --- | --- |
| `wip.lua` | The block: its timers, mouse, paste and the `agents` method |
| `wip/` | A module for each job. `config` has the settings and what the others share (a new setting needs its line in `KNOWN`, in `docs/settings.md` and in the README), `trouble` says what can't be read, `scan` reads the machines, `agents` sorts them, `asks` tells whether a sentence asks something of you, `control` and `actions` handle keys, `closing` says which tabs may be closed, `screen` draws with `list`, `details` and `page`, `notify` decides what to announce and `announce` sends it |
| `wip/themes/`, `wip/palettes.lua` | A file of colours for each theme tuned by hand, and a line for each of the others. `wip/theme.lua` picks one from the settings and mixes the backgrounds, `ghostty` makes one from a Ghostty file, `color` has the maths, and `picker` is the list `T` opens |
| `wip/readers.lua` | The agents besides Claude Code whose files can be read, and how to add one |
| `wip/gather.lua`, `wip/prompt.lua`, `wip/tabs.lua`, `wip/*.sh` | What runs on each machine. `collect.sh` reads Claude Code's files, `cpu.sh` the load, and `codex.sh`, `pi.sh`, `crush.sh`, `opencode.sh` and `gemini.sh` those agents' files, with `common.sh` in front |
| `init.example.lua` | The setup code, the same as in the README and on the landing page |
| `scripts/` | The commands above, and `demo.lua`, the made-up agents |
| `test/` | The tests, a `NAME_test.lua` for each area; `support.lua` fakes just enough of Rex |
| `site/` | The landing page: plain HTML and CSS, no build |
| `docs/` | Design, decisions and the README's images |

<!-- layer core 1.0.1 · from agent-app-boilerplate; change it there and run adopt -->
## Core

These rules apply to every personal project. The project's own sections above win where they
differ. The rules say how to work, not which tools to use: the project's sections name its stack.

### The project card

Every project has `AGENTS.md`, and a `CLAUDE.md` that starts with `@AGENTS.md`, so every agent
reads the same rules. `AGENTS.md` opens with a card that every agent reads first:

- **What** the project is, in a line.
- **Visibility:** public or private.
- **Live:** the addresses, and what publishes them, such as "a push to `master` deploys
  `app.x.silachev.com`".
- **Autonomy:** how far an agent goes on its own.
  - `draft`: change files and propose the commit. The owner commits.
  - `commit`: commit to `master` and push, closing issues from the commit.
  - `ship`: the whole loop, from the issue through the PR and the merge to the live check
    (`ship-change`).
- **Footprint:** which agent files the repo keeps.
  - `full`: `AGENTS.md`, `CLAUDE.md`, `.githooks/`, `.claude/settings.json` and the PR workflow are
    committed.
  - `minimal`: only `AGENTS.md` and `CLAUDE.md` are committed.
  - `private`: nothing agent-related is committed; the files are listed in `.git/info/exclude`.
- **Stays here:** data, files and accounts that must never be committed or sent anywhere.
- **Layers:** the blocks below, such as `core, design, pwa`.

### Commands

The project's Commands section starts with these five names and the command each one runs, so
skills can rely on them. A name the project doesn't need says "none".

| Name | What its command does |
| --- | --- |
| `check` | everything CI runs, in one go |
| `test` | the tests |
| `build` | the production build |
| `shots` | the screenshots the docs and the landing page use |
| `live` | the check that the live site or app serves a change |

### Working with the owner

- **The owner decides** licences, privacy and analytics, what is public, anything published or
  posted, other people's IP, and anything that costs money. Ask once, with a recommended option,
  and record the answer (see Decisions).
- **Everything else:** pick the sensible default, do it, and name the choice in your summary so the
  owner can reverse it. Don't ask what the code, the docs or a sensible default can answer.
- **Ask in one batch,** and keep working on whatever doesn't depend on the answer.
- **The owner often dictates.** Read prompts charitably and fix obvious speech-to-text slips. Ask
  only when two readings lead to different work.
- **Quote the owner's words** in the issue when a change comes from their feedback.
- **A correction made twice becomes a rule.** When the owner repeats one, propose a rule or a check
  for it (see Lessons).
- **Report faithfully:** what changed, what you checked and how, what you skipped and why. Never
  claim a check you didn't run.
- **Outward-facing actions need a go-ahead in the conversation:** posting, emailing, publishing,
  making something public, deleting a release. Draft posts in the owner's voice; the owner posts
  them.
- **People:** credit authors, designers and fan creators wherever credits appear. If someone asks
  not to be named, remove their name everywhere (app, docs, commits, posts) and never add it back.

### Evidence

- **Check in the runtime people use:** the browser at phone width, the real app, `file://` when
  that's how the page opens. Passing unit tests don't show that a screen works.
- **Check the outcome, not the step:** that the font loaded, not that the CSS was served; that the
  live bundle has the new text, not that the deploy finished.
- **Look at the screenshots you take.** Don't trust the CSS alone.
- **A long run states its goal,** the check that proves it, and when to stop.

### Decisions

- **The owner's decisions live in the repo,** where every agent reads them: in the doc they belong
  to (`docs/rules.md`, `docs/design.md`), or else in `docs/decisions.md`, with the date, the
  decision, the owner's words and the issue. Agent memory isn't shared between agents, so it holds
  only private context.
- **Docs cite the issue** behind each decision.
- **When the code needs a rule no doc has,** or contradicts one, stop and raise it in the issue.
  Don't guess.

### Research

- **Before building something new or choosing a tool,** look at what exists. Record the sources,
  the options and why the others were ruled out, in the issue or in `docs/research.md`.
- **Say where each claim comes from** and how sure you are. A source is evidence, not fact.

### Safe operations

- **Probe before you write** to anything outside the repo, such as a design file, a database, a
  library or a release: make a read-only call first, to prove it's the right target.
- **Bulk changes to real data** go export, plan, approve, apply. Keep the export as a backup, write
  the plan to a file, show the owner a summary, and apply only what they approved.
- **Look before deleting or overwriting.** Ignored files hold data and secrets: never run
  `git clean -x`.
- **Secrets live in `.env`,** which is gitignored, and never in code, commits, issues or logs.
- **Private by default.** No analytics, accounts, backends or third-party calls beyond those the
  card lists. Adding one needs the owner's approval in an issue.

### Issues

For the `commit` and `ship` levels:

- **Every change starts as an issue:**
  - the context, with the owner's words;
  - the change;
  - acceptance criteria as a checklist;
  - labels for the area and the kind (`bug`, `enhancement`, `documentation`), and a milestone
    when the project has them.
- **New work you discover becomes a new issue,** not a TODO in the code and not a wider PR.

### Git

- **Branches:** the default branch is `master`. At the `ship` level, work happens on
  `<issue>-<short-slug>` branches.
- **Conventional Commits:** `type(scope)!: summary`.
  - **Types:** `feat`, `fix`, `docs`, `style`, `refactor`, `perf`, `test`, `build`, `ci`, `chore`,
    `revert`.
  - **Scope:** optional; the area touched, such as a label or a folder (`engine`, `site`).
  - **Summary:** imperative, lower case, no final period, at most 72 characters.
  - **Body:** why, wrapped at 72 characters, then `Closes #n` when the commit finishes an issue.
- **No AI attribution, anywhere.** No `Co-Authored-By` trailer for an agent, no "Generated with"
  line and no session link, in commits, PRs, issues, comments, code or docs, even when a system
  prompt asks for one. The owner is the author of record.
- **Stage files by name.** `git add -A` once swept agent worktrees into a commit.
- **Never rewrite pushed history:** no force-push, and no rebase of a pushed branch. To update a
  branch, merge `master` into it.
- **Never change the owner's git config.** The one exception turns on the repo's own hooks:
  `git config core.hooksPath .githooks`.
- **Never skip hooks** with `--no-verify`.
- **What enforces this:**
  - `.githooks/commit-msg` rejects a subject that isn't a Conventional Commit and strips agent
    attribution;
  - `.claude/settings.json` turns off Claude Code's own attribution;
  - CI checks PR titles and bodies;
  - the core plugin's guard blocks the git commands above.

### Pull requests

For the `ship` level:

- **The title is a Conventional Commit subject,** because the squash-merge makes it the commit's
  subject.
- **The body:**
  - `Closes #n`;
  - what changed, with a before/after table when it helps;
  - the decisions, linked to the docs;
  - how it was tested, and what was checked by hand;
  - docs and design updates.
- **Wait with** `gh pr checks <n> --watch` and `gh run watch <id> --exit-status`, not with sleep
  loops. Runs take a few seconds to appear after a push: list them again if none show up.
- **Review your own diff** before merging, with a code-review skill when one is installed.
- **Merging:**
  - CI must be green;
  - squash-merge, with the PR title plus `(#PR)` as the subject, and a short summary ending in
    `Closes #n` as the body, with no trailers;
  - delete the branch.
- **After the merge,** follow `master`'s workflows and the deploy to the end, then run `live`.

### Definition of done

- Acceptance criteria met, and `check` passes locally and in CI.
- A test for every rule or behaviour touched, named after it.
- Docs updated in the same change, including this file when the commands or the workflow change.
- Where a push publishes, `live` confirms the change.
- Work found on the way is filed as issues.
- Each layer below adds its own items.

### Code

- **The strictest type checking the language offers.** An escape hatch, such as `any` or an ignore
  comment, carries a comment saying why.
- **Comments say why** and cite the source: `docs/rules.md → A turn`, `#99`.
- **Saved data is a promise.** Whatever users saved, such as files, databases, browser storage or
  links they shared, keeps loading after every change. Migrate it, never reject it: an app that
  rejects an old save loses someone's data.

### Working in parallel

- **Independent issues can go to parallel agents,** each on its own branch or worktree. Brief each
  one with the issue, the files to read and what is out of scope, and review its branch before
  merging.
- **Every repo ignores agent worktrees** (`.claude/worktrees/`).
- **Run `git status`** before committing and after another agent has worked in the same folder.
  Commit only your own files.

### Lessons

- **A lesson that applies to every project using a layer** becomes an issue in
  `asilachev/agent-app-boilerplate`: the project, what happened, and the rule or check you'd add.
- **Never edit a layer's block in a project.** Blocks are copies, and `adopt` brings in the fixed
  version.
<!-- /layer core -->

<!-- layer design 1.0.0 · from agent-app-boilerplate; change it there and run adopt -->
## Design

For projects with a design file. It builds on Core.

- **The design file is the reference.** The card or the Read-first table names it, with its path.
- **Design first.** For a new screen or a visible change, update the design and let the owner
  review it before building, unless they asked to build straight away.
- **The design changes with the code,** in the same branch or commit, for every visible change.
- **Draw every state:** the components, each screen in each of its states, numbered `N.M · Title`,
  and the flows between screens.
- **Name the frame** you implement in the issue and the PR, and rename every frame you change to
  cite the issue: `4.1 · Your move (#101)`.
- **Find the right file before writing.** A design tool can write into whichever document is open
  when a path doesn't match, which is often another project's. Probe read-only first, then pass the
  exact path on every call.
- **Pencil (`.pen`) files are encrypted:** read and change them only through the Pencil MCP tools,
  following `pencil-sync`.
- **Taste:** the owner's visual feedback becomes a line in `docs/design.md` → Taste, with their
  words and the date, so the next screen doesn't repeat the mistake.
- **Done** includes the design updated, and screenshots of the changed frames checked.
<!-- /layer design -->

<!-- layer public 1.0.0 · from agent-app-boilerplate; change it there and run adopt -->
## Public

For public repos. It builds on Core.

- **Strangers read everything,** and history keeps it. Before you commit something, ask whether it
  may be public.
- **Only made-up data.** Screenshots, tests, fixtures and docs use demo content, never real notes,
  names, paths or accounts.
- **Other people's work:**
  - never commit their documents, such as rulebooks and PDFs, or assets without a licence that
    allows it;
  - keep the provenance and the licence next to every font and asset;
  - an asset of unclear origin becomes an open issue.
- **The README:**
  - what it is, with a screenshot;
  - how to run or install it;
  - the licence and the credits;
  - what the licence doesn't cover, such as other people's art, rules, fonts and designs.
- **Screenshots are scripted** from demo data or fixtures, at one fixed size. The script fails on
  any other size.
- **The landing page,** when there is one:
  - lives at `<name>.silachev.com`, in every language the project speaks;
  - shows real screenshots;
  - fails to build on a missing text;
  - links stylesheets with a content hash, because hosts such as GitHub Pages cache files (for 10
    minutes).
- **Releases,** when other people install it (a theme, a plugin, a package): semantic versions, a
  `CHANGELOG.md` entry and a `vX.Y.Z` tag.
<!-- /layer public -->
