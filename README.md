# rex-wip

One dashboard for all the coding agents you have running in [Rex](https://www.superlogical.com/rex): what each one is doing, and which ones are waiting for you. You can answer them from there too. There's a tour on [its page](https://rex-wip.silachev.com/).

![The dashboard: a list of agents sorted by what needs you, with one agent's details on the right](docs/images/list.png)

It's a Rex block written in Lua, not a separate app. It covers the tabs on your machine and, over SSH, on any others you add.

- **Sorted by what needs you.** Agents that asked something or want a permission come first, then the ones at work, then the rest.
- **A summary of every agent,** taken from Claude Code's own recaps, or from what you asked the others for, so you don't have to open a tab to remember what it was for.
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

When Claude Code asks for a permission, or asks a question with choices, the details show what it wants, such as the exact command, and the choices. Press `r`, then the number of one. Without `r` first, a number only goes to a tab, as always.

Just before the number is sent, the agent's terminal is read again, on its own machine. If the prompt is gone or differs in any way from what you saw, nothing is sent and the footer says so. A prompt too long for the window takes a number only after you've scrolled through it with `down`.

Some prompts still have to be answered in the agent's tab, and `enter` takes you there: several questions at once, several answers to one, a choice that takes your own words, a sign-in, a prompt too long for its terminal, and prompts of other agents or versions that don't look the way the dashboard expects.

### Closing a tab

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

All of them are optional and go next to `dir`. The dashboard names a setting it doesn't know or can't use:

| Setting | Default | |
| --- | --- | --- |
| `remotes` | none | Other machines, by SSH name: `{ "my-server" }` |
| `name` | `"This Mac"` | What this machine is called |
| `refresh_seconds` | `5` | How often this machine's agents are read |
| `remote_refresh_seconds` | `10` | How often the others are |
| `stale_days` | `2` | After how many days without news an agent counts as quiet |
| `notify` | `false` | `true` sends a [notification](#notifications) when an agent starts to need you, `"all"` also when it's blocked or failed |
| `notify_text` | `true` | `false` keeps what the agent asks out of the notification |
| `theme` | `"nord"` | The colours: a [theme](#themes), or one for each appearance of the app |
| `theme_background` | `false` | `true` paints the theme's own background instead of leaving Rex's |
| `colors` | none | Single colours that win over the theme's, by the names in [`wip/themes/nord.lua`](wip/themes/nord.lua), for example `{ card = "#1b1e26" }` |

### Themes

| Theme | For |
| --- | --- |
| `nord` | Dark and light: it follows the app's appearance |
| `terminal` | Dark and light, with your terminal's own 16 colours, and greys for quieter text and backgrounds |
| `catppuccin-mocha`, `tokyo-night`, `gruvbox-dark` | A dark background |
| `catppuccin-latte`, `gruvbox-light` | A light background |

To follow the app's appearance with two of them, give both:

```lua
theme = { light = "gruvbox-light", dark = "tokyo-night" }
```

A theme changes the text and highlights, and the background stays Rex's. So pick one that suits it, or set `theme_background = true`.

**To add a theme,** copy [`wip/themes/gruvbox-dark.lua`](wip/themes/gruvbox-dark.lua) in the same folder and change its 12 colours; the file's name is the theme's. The backgrounds of tags, code and the selected agent are mixed from them, unless the file sets `card`, `code`, `folder_card` or `host_card`. A file can also hold two sets, `light` and `dark`, as `nord.lua` does. `scripts/check.sh` tells you when a text is too faint to read.

**Other machines** need SSH keys that work without a password, and Rex 1.0 or later. There's nothing to install on them. If one can't be reached, the dashboard says so and keeps what it last knew.

### Notifications

With `notify = true`, a system notification says which agent asked you something or has a next step for you, and what it is. It works on macOS, and on a Linux desktop with `notify-send`. Clicking it doesn't open the tab.

- **Not for what you can see:** nothing comes for the tab in front, while a dashboard is in front, or for agents that were already waiting when Rex started. The dashboard can't tell whether the Rex app itself is behind another app, so the tab in front there counts as seen.
- **At most one a minute.** Several agents share one.
- **On the lock screen** it can be read like any other. `notify_text = false` leaves only the tab's name.
- **It reads your agents while no dashboard is open,** every 15 seconds, and other machines every minute. If a notification can't be shown, such as on a server without a desktop, that stops until the next reload, and `rex server logs` says why.

Rex for Mac can announce blocked, failed and finished programs by itself, while the app is in the background: see **Show system notifications**, **Blocked**, **Error** and **Done** in Settings > Notifications > Program Activity. Keep those on, and `notify = true` adds what Rex can't tell. If you get two for one agent, turn off notifications for **Done** there. If you'd rather have them all from here, or you're on Linux, where Rex has no app, use `notify = "all"` and turn Rex's off.

## Which agents it knows

| | Works or waits | Your prompt and its last message | Questions it ends with | Choices | Reply and close its tab |
| --- | --- | --- | --- | --- | --- |
| **Claude Code** | yes | yes, with its recaps | yes | yes | yes |
| **Codex** | yes | yes | yes | in its tab | yes |
| **Pi** | yes | yes | yes | in its tab | yes |
| **Crush** | yes | yes, with `sqlite3` | yes, with `sqlite3` | in its tab | yes |
| **OpenCode** | while it writes and when it's done, with `sqlite3` | yes, with `sqlite3` | yes, with `sqlite3` | in its tab, and it can't say that it waits | in its tab |
| **Gemini CLI** | yes, from its title | yes, for the only one in a folder | the same | in its tab | in its tab |
| **Others that report to Rex** | yes | no | no | in its tab | yes |

`sqlite3` comes with macOS, and is a package on most Linux systems. It has to be on the machine where the agent runs.

- **Nothing is guessed.** An agent that can't be matched to one session for certain shows its title and status only.
- **Codex** is matched by its terminal's title, or by the files it has open. With two sessions of the same name in one folder, `/rename` in Codex tells them apart.
- **Pi and Crush** are matched by the moment they start or finish their work, so one that you've just opened, resumed or interrupted shows its session from your next prompt on.
- **OpenCode** is matched by its title and folder. While it runs a tool it may as well be waiting for your permission, so it's shown as quiet.
- **Gemini CLI** is matched when it's the only one in its folder, from your first prompt on. It writes a prompt down when it answers, so the summary can lag.
- **OpenCode and Gemini CLI** don't tell Rex when they're at their prompt, so nothing is typed into them, and their tabs aren't closed from here.

## Your data

- Which agents run, and whether they work, comes from Rex. Summaries, messages and questions come from the agents' own files, which are only read: Claude Code's in `~/.claude`, Codex's in `~/.codex` (the names of its sessions in `session_index.jsonl`, and the running ones in `sessions/`), Pi's in `~/.pi/agent/sessions`, Crush's in the `crush.db` it has open, OpenCode's in `~/.local/share/opencode/opencode.db` and Gemini CLI's in `~/.gemini/tmp`. Choices come from the screen of the agent's terminal. Other agents show their title and status message only.
- Only Claude Code writes recaps, so the summary of the others is your last prompt.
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
