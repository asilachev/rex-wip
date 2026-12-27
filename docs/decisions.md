# Decisions

The owner's decisions about this project, newest first. Decisions about how it looks are in
[`docs/design.md`](design.md).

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
