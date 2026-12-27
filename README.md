# rex-wip

One dashboard for all the coding agents you have running in [Rex](https://www.superlogical.com/rex): what each one is doing, and which ones are waiting for you. You can answer them from there too. There's a tour on [its page](https://rex-wip.silachev.com/).

![The dashboard: a list of agents sorted by what needs you, with one agent's details on the right](docs/images/list.png)

It's a Rex block written in Lua, not a separate app. It covers the tabs on your machine and, over SSH, on any others you add.

- **Sorted by what needs you.** Agents that asked something or want a permission come first, then the ones at work, then the rest.
- **A summary of every agent,** taken from Claude Code's own recaps, or from what you asked Codex for, so you don't have to open a tab to remember what it was for.
- **Answer in place.** Type a reply or pick a choice, and it goes on to the next agent that's waiting.
- **Works with the keyboard, the mouse and a phone.**

## Install

You need Rex Server 1.1, a preview version at the moment. Its Lua blocks are experimental, so an update of Rex may break this.

```sh
git clone https://github.com/asilachev/rex-wip ~/.config/rex/rex-wip
```

Add this to `~/.config/rex/init.lua` (it's also in [`init.example.lua`](init.example.lua)):

```lua
if rex.plugin then -- needs Rex Server 1.1
  local dir = rex.fs.home_dir() .. "/.config/rex/rex-wip"
  package.path = package.path .. ";" .. dir .. "/?.lua"
  rex.plugin{ name = "asilachev.wip", module = "wip", settings = { dir = dir } }
  require("wip.bindings"){ toggle = "ctrl+b>a", tab = "ctrl+b>shift+a" }
end
```

Then load it, and press `ctrl+b` `a`:

```sh
rex config reload
```

To update it later, run `git -C ~/.config/rex/rex-wip pull` and reload again. [`CHANGELOG.md`](CHANGELOG.md) says what's new.

To let `enter` open an agent's tab, turn on **Remote Control** in the Rex app (Settings > General). The app only changes tabs when asked directly.

## The parts

![The parts of the dashboard with their names](docs/images/parts.png)

**Header**

- **Counts:** how many agents need you, work or are quiet.
- **Away note:** what finished or got stuck while no dashboard was in front, for 5 minutes or more. It shows for a minute.
- **Machines:** each machine with its CPU graph and load, out of all its cores.

**List,** in three groups:

- **Needs you:** the agent wants a permission choice, ended its last message on a question or a request ("Tell me which one you want", a `! command` to run), or has a next step for you in its latest recap. This goes by the wording, so it's sometimes wrong; in doubt, the agent is listed here.
- **Working.**
- **Quiet:** everything else, including agents with no news for 2 days and tabs without an agent.

**Details** of the selected agent: its summary, the background tasks it's running, its last message with tables and code, what it asks, and the box for your reply. A long message is shortened to keep the reply box in view; `right` shows the rest.

**Footer:** the shortcuts, which you can also click, or a notice such as "Sent to search". A problem shows there too: Claude Code's files or Rex can't be read, or a setting is wrong.

### A row

![A row up close, and what the colours of its dot mean](docs/images/parts-row.png)

The folder tag shows where the agent works, and its git branch unless that's `main`, `master` or `develop`. It follows an agent that moves to another repository or a git worktree, and a worktree goes by its repository's name. Below the name come three lines: the question or the summary, then some context in the room that's left. The dot pulses while the agent works.

### Replying

![A reply being typed below the agent's question](docs/images/reply.png)

A reply is pasted into the agent's prompt and submitted, so it joins any draft you left there.

### Choosing

![A permission prompt with its command and three numbered choices](docs/images/choice.png)

When Claude Code asks for a permission, or asks a question with choices, the details show what it wants, such as the exact command, and the choices. Press `r`, then the number of one. Without `r` first, a number only goes to a tab, as always.

Just before the number is sent, the agent's terminal is read again, on its own machine. If the prompt is gone or differs in any way from what you saw, nothing is sent and the footer says so. A prompt too long for the window takes a number only after you've scrolled through it with `down`.

Some prompts still have to be answered in the agent's tab, and `enter` takes you there: several questions at once, several answers to one, a choice that takes your own words, a sign-in, a prompt too long for its terminal, and prompts of other agents or versions that don't look the way the dashboard expects.

### Closing a tab

![The question before a tab is closed, naming what closes with it](docs/images/close.png)

`x` on a quiet agent, or on a tab without one, asks whether to close its tab and names what else runs in it. `y` closes the tab and ends everything in it, and any other key keeps it. There's no undo.

A tab stays open when something in it works or waits for you, when a dashboard is open in it, or when anything in it changed after you were asked. That's checked on its own machine just before closing.

### Compact list and filter

![The compact list, one line for each agent](docs/images/compact.png)

![The list filtered to the agents that match "web-app"](docs/images/filter.png)

### Narrow windows and phones

Below 100 columns the list and the details take turns.

<img src="docs/images/phone.png" width="320" alt="An agent's details on a phone-sized screen">

## Keys

| Key | Does |
| --- | --- |
| `ctrl+b` `a` | Shows the dashboard over any tab, or hides it |
| `ctrl+b` `shift+a` | Goes to the dashboard's own tab, or opens one |
| `up` `down` or `k` `j` | Moves |
| `enter` | Goes to the agent's tab and pane |
| `r` | Writes a reply. `enter` sends it and goes on to the next agent that needs you, `tab` skips one, `esc` stops and keeps the draft |
| `r`, then `1` to `9` | Picks a choice of an agent that waits for one, and goes on to the next agent. `esc` stops |
| `/` | Filters as you type, by tab, folder, branch, machine or text. `up` and `down` end the typing and keep the filter, `esc` clears it |
| `c` | Switches between the full and the compact list |
| `x`, then `y` | Closes the tab of a quiet agent, or one without an agent |
| `right` `left` | Shows all of a long message and moves through it, or goes back. In narrow windows, opens and closes the agent |
| `tab` | Jumps to the next group |
| `pageup` `pagedown` | Moves by about a screen |
| `1` to `9` | Goes to that tab, on the selected agent's machine |
| `t` | Moves the pop-over into its own tab |
| `-` `+` | Changes how often CPU use is read, from 1 to 60 seconds |
| `g` | Refreshes |
| `esc` | Clears the filter, then closes the pop-over |

A click selects an agent, and a second click goes to its tab.

## Settings

All of them are optional and go next to `dir` in `~/.config/rex/init.lua`, then `rex config reload`:

```lua
rex.plugin{ name = "asilachev.wip", module = "wip", settings = {
  dir = dir,
  remotes = { "my-server" }, -- other machines, by SSH name
  theme = { light = "gruvbox-light", dark = "tokyo-night" },
  notify = true, -- tell me when an agent starts to need me
} }
```

| Setting | Default | |
| --- | --- | --- |
| `remotes` | none | [Other machines](docs/settings.md#other-machines) to show |
| `name` | `"This Mac"` | What this machine is called |
| `theme` | `"nord"` | The [colours](docs/settings.md#colours): one of seven themes, or one for each appearance |
| `theme_background` | `false` | `true` paints the theme's own background |
| `colors` | none | Single colours that win over the theme's |
| `notify` | `false` | `true` or `"all"` sends [notifications](docs/settings.md#notifications) |
| `notify_text` | `true` | `false` keeps what the agent needs out of them |
| `refresh_seconds` | `5` | How often this machine's agents are [read](docs/settings.md#how-often-it-reads) |
| `remote_refresh_seconds` | `10` | How often the other machines are |
| `stale_days` | `2` | After how many days without news an agent counts as quiet |

**[`docs/settings.md`](docs/settings.md)** explains each one, with examples, what other machines need, every colour's name, how to add a theme and what to do when something is wrong.

![The dashboard in Tokyo Night, Gruvbox dark, Catppuccin Mocha and Catppuccin Latte](docs/images/themes.png)

## Your data

- Which agents run, and whether they work, comes from Rex. Summaries, messages and questions come from the agents' own files, which are only read: Claude Code's in `~/.claude`, and Codex's in `~/.codex` (the names of its sessions in `session_index.jsonl`, and the running ones in `sessions/`). Choices come from the screen of the agent's terminal. Other agents show their title and status message only.
- Codex has no recaps, so its summary is your last prompt. A Codex agent is matched to its session by its terminal's title, or by the files it has open. When that isn't certain, such as with two sessions of the same name in one folder, it shows its title and status only; `/rename` in Codex tells them apart.
- Nothing is sent anywhere, except between your machine and the ones you add.
- What you've looked at is kept in `~/.local/state/rex-wip.json`: session IDs and times, your choice of list and the CPU rate.
- Agents can read the list too, with `rex block call -b BLOCK agents '{}'`.

## Development

`wip.lua` is the block, and `wip/` has a module for each job. `gather.lua`, `prompt.lua`, `tabs.lua`, `collect.sh`, `cpu.sh`, `common.sh` and the script of each agent in `readers.lua` are also what runs on your other machines, sent over SSH each time. `readers.lua` says how to add an agent.

```sh
scripts/check.sh   # lint and tests, the same as CI
scripts/shots.sh   # the screenshots, from made-up agents in a container
scripts/live.sh    # compares the published site with site/
```

`site/` is the landing page. It's plain HTML and CSS, and a push to `master` publishes it. Its fonts, Inter and Geist Mono, are under the SIL Open Font License ([sources and licences](site/fonts/SOURCES.md)).

After a change, `rex config reload` updates the dashboards that are open.

## Licence

[MIT](LICENSE), for everything but the fonts in `site/fonts`. This is an unofficial project, not made by the people behind Rex or Claude Code. The colours are from [Nord](https://www.nordtheme.com), [Catppuccin](https://github.com/catppuccin/palette), Tokyo Night ([VS Code](https://github.com/tokyo-night/tokyo-night-vscode-theme) and [Neovim](https://github.com/folke/tokyonight.nvim)) and [Gruvbox](https://github.com/morhetz/gruvbox), some of them darker or lighter so that text stays readable, and the graphs are drawn the way [btop](https://github.com/aristocratos/btop) draws them.
