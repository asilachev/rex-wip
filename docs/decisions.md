# Decisions

The owner's decisions about this project, newest first. Decisions about how it looks are in
[`docs/design.md`](design.md).

## 2026-12-29 · The demo video is on YouTube, and the page only links to it

> Shall I add it to my personal YouTube and add to the landing?

The video is on the owner's channel, at https://youtu.be/i_DCsfceE9Q. The landing page links to it
from its first screenshot (#48), and the README from the video's cover (#45). A player would load
Google's code for every visitor, and the page loads nothing from other hosts. The file stays out of
the repo, because people install with `git clone`. The cover, like the video, shows made-up agents
only.

## 2026-12-27 · What 0.2.0 adds

> let's do it all

Themes, notifications, choices, closing tabs, Codex and the rest came from one list of suggestions,
and the owner took all of it. An agent chose these parts, and the owner can change them:

- **Notifications are off by default** and leave blocked and failed programs to Rex's own (#3).
- **A choice needs `r` first,** goes only to the exact prompt that was on screen, and only Claude
  Code's prompts are read (#2).
- **Closing a tab takes `x`, then `y`,** works only on quiet tabs and has no undo (#7).
- **A click never picks a choice or confirms a close,** so on a phone both need a keyboard.
- **A lasting problem replaces the shortcuts** in the footer until it's fixed (#5).

## 2026-12-27 · Other agents than Claude Code

> shall we add support of codex, pi, gemini cli, opencode, etc ?

Codex first (#6), then the others (#9). An agent is matched to its files only when that's certain;
otherwise it shows what Rex knows. OpenCode and Gemini CLI don't tell Rex whether they work, so
nothing is typed into them and their tabs aren't closed from the dashboard.

## 2026-12-27 · No demo setting

> remove "demo" key

Made-up agents are only for the project's own screenshots, so they aren't a setting any more. They
moved from `wip/` to `scripts/demo.lua`, and `scripts/shots.sh` adds them in its container. An
installed dashboard can't show them.

## 2026-12-27 · Layers: core, design and public

> make sure repo follows standards (except visual)

The `look` layer is left out: the dashboard is drawn in a terminal's cells and has its own design.
Autonomy `ship` and footprint `full` are the owner's usual defaults; an agent chose them here, and
the owner can change them on the card. Versions start at 0.1.0 because Rex's Lua blocks are
experimental.

## 2026-12-27 · The landing page is on GitHub Pages

> Let's add it to the repo to be served using gh pages

It's plain HTML and CSS in `site/`, at `rex-wip.silachev.com`, with no build and no analytics.

## 2026-12-27 · Public, under the MIT licence

> Make proper licence. It will be open.

MIT, the owner's usual licence for code.

## 2026-12-27 · No "later"

> remove later concept

Agents can't be put off. They leave Needs you when they're answered, or after 2 days without news.

## 2026-12-25 · This machine first, others when added

> it should keep track of session on this machine only … but with ability to add remote machines if
> needed

Other machines are listed in `remotes` and read over SSH, with nothing to install on them.
