# Changelog

Versions follow [semantic versioning](https://semver.org). While Rex's Lua blocks are
experimental, versions stay below 1.0.

## Unreleased

### Added

- The footer shows the version when there's room.
- `T` picks a theme, and shows each one on the dashboard as you move (#54).
- Your own themes: a few lines, or a Ghostty theme file as it is, in `~/.config/rex/wip-themes/`.
  Colours too faint to read are made stronger (#54).
- 51 more themes, 58 in all: Dracula, Everforest, Kanagawa, One, Rosé Pine, Solarized and others (#55).
- `theme = "rex"` follows Rex's own theme. It's `terminal` under a clearer name, and the docs say how
  to match it exactly (#56).

### Improvements

- Add a registered Rex host to `remotes` with `{ name = "build-box", transport = "rex" }`.
  The dashboard reads folders, prompts and messages on that host. SSH remains the default (#42).
- When the last session on a Rex host closes, the dashboard clears its agents on the next scan.
  If the host is unreachable, the dashboard keeps the last list and tries again (#42).
- Replies sent through `rex send` on older hosts no longer appear in process arguments (#42).

## 0.2.1 · 2026-12-28

### Fixed

- Codex agents keep their summary when the terminal's title puts the project first, or shows the
  progress of tasks (#26). Thanks to [novadev94](https://github.com/novadev94).
- An update that changes only the shell scripts is used without restarting Rex (#23).
- An agent's name no longer has the spinner of its terminal's title in it, and the title isn't
  repeated as its summary (#32).
- With a command in `remotes` that runs the script on this machine, such as `rex -S HOST do -`, the
  dashboard says why summaries are missing, and never looks for them in this machine's files (#32).
  The settings explain what to use, also over Tailscale.

## 0.2.0 · 2026-12-27

### Added

- Answer a Claude Code permission prompt or question from the dashboard: `r`, then the number of the
  choice (#2).
- Close a quiet agent's tab with `x`, then `y` (#7).
- Notifications when an agent starts to need you, on macOS and Linux: `notify` and `notify_text`.
  They're off until you turn them on (#3).
- Seven themes: `theme` picks one, or one for each appearance, and `theme_background` paints its
  background (#1).
- Codex agents show their folder, branch, last message and question, and are sorted by what needs
  you (#6). So do Pi, Crush, OpenCode and Gemini CLI, as far as each one's files allow (#9). The
  README has a table of what works with which.
- The dashboard says when it can't read Claude Code's files or Rex, and names a wrong setting (#5).
- [`docs/settings.md`](docs/settings.md) explains every setting, with examples.

### Changed

- Needs you also lists agents that ask without a question mark, such as "Tell me which one you want"
  (#4).
- The folder tag follows an agent into a git worktree or another repository (#8).
- The default colours are readable in a light app (#1).

### Fixed

- Replies to agents on other machines are pasted, not typed, on Rex 1.1 (#17).

### Removed

- The `demo` setting. It's ignored if it's still there.

## 0.1.0 · 2026-12-27

The first version: a list of agents sorted by what needs you, with summaries, details, replies,
a filter, a compact list, CPU graphs for each machine, other machines over SSH, and a layout for
phones.
