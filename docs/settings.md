# Settings

Every setting is optional: with none of them you get this machine's agents in Nord colours.

- [Where they go](#where-they-go)
- [All of them](#all-of-them)
- [A full example](#a-full-example)
- [Other machines](#other-machines): `remotes`, `name`
- [Colours](#colours): `theme`, `theme_background`, `colors`
- [Notifications](#notifications): `notify`, `notify_text`
- [How often it reads](#how-often-it-reads): `refresh_seconds`, `remote_refresh_seconds`, `stale_days`
- [The shortcuts that open it](#the-shortcuts-that-open-it)
- [What it remembers by itself](#what-it-remembers-by-itself)
- [When something is wrong](#when-something-is-wrong)

## Where they go

In `~/.config/rex/init.lua`, in the `settings` table of the code you added when installing, next to `dir`. For example, to change the theme and add a machine:

```lua
rex.plugin{ name = "asilachev.wip", module = "wip", settings = {
  dir = dir,
  theme = "tokyo-night",
  remotes = { "my-server" },
} }
```

Put a comma after each one. Then load the change:

```sh
rex config reload
```

## All of them

| Setting | Takes | Default | What it does |
| --- | --- | --- | --- |
| `dir` | a path | `~/.config/rex/rex-wip`, in full | The folder rex-wip is in. The setup code sets it |
| `name` | text | `"This Mac"` | What this machine is called |
| `remotes` | a list | none | Other machines to show |
| `theme` | a name, or one for each appearance | `"nord"` | The colours |
| `theme_background` | `true` or `false` | `false` | Whether the theme also paints the background |
| `colors` | a table | none | Single colours that win over the theme's |
| `notify` | `false`, `true` or `"all"` | `false` | Notifications when an agent starts to need you |
| `notify_text` | `true` or `false` | `true` | Whether they say what the agent needs |
| `refresh_seconds` | a number | `5` | How often this machine's agents are read |
| `remote_refresh_seconds` | a number | `10` | How often the other machines are |
| `stale_days` | a number | `2` | After how many days without news an agent counts as quiet |

## A full example

The whole block, with everything set. Copy the lines you want.

```lua
if rex.plugin then -- needs Rex Server 1.1
  local dir = rex.fs.home_dir() .. "/.config/rex/rex-wip"
  package.path = package.path .. ";" .. dir .. "/?.lua"
  rex.plugin{ name = "asilachev.wip", module = "wip", settings = {
    dir = dir,

    -- Machines
    name = "laptop",
    remotes = { "my-server", "build-box" },

    -- Colours
    theme = { light = "gruvbox-light", dark = "tokyo-night" },
    theme_background = true,
    colors = { you = "#ff9e64" },

    -- Notifications
    notify = true,
    notify_text = false,

    -- Timing
    refresh_seconds = 5,
    remote_refresh_seconds = 30,
    stale_days = 7,
  } }
  require("wip.bindings"){ toggle = "ctrl+b>a", tab = "ctrl+b>shift+a" }
end
```

## Other machines

```lua
remotes = {
  "my-server",
  { name = "build-box", transport = "rex" },
}
```

**SSH is the default.** `"my-server"`, `{ name = "my-server" }` and `{ name = "my-server", transport = "ssh" }` all use SSH. Put the user, port or key in `~/.ssh/config`. Check that `ssh my-server rex version` prints Rex 1.0 or later without asking for a password.

**For a registered Rex host**, use its label from `rex hosts` and set `transport = "rex"`. The dashboard needs `rex` on its PATH, and the host needs a version of Rex that supports `rex.exec.session` with `env`. The dashboard uses an existing session to read all sessions on that machine. When the last session closes, the next scan clears the host’s rows. The dashboard never creates a session.

There's nothing else to install there. If a machine can't be reached, the dashboard keeps what it last knew and tries reading again after 30 seconds. It never retries a reply, choice or close automatically.

To show another name, or connect in another way, use a custom `command`. Leave out `transport` when you do. The command gets a Lua script on its standard input and has to pass it to `rex do -` on that machine:

```lua
remotes = {
  "my-server",
  { name = "gpu", command = { "ssh", "-o", "BatchMode=yes", "me@10.0.0.5", "rex do -" } },
}
```

**Over Tailscale** it's the same: use the machine's Tailscale name, as long as `ssh` accepts it.

```lua
remotes = { "my-server.my-tailnet.ts.net" }
```

Avoid `rex -S my-server do -` as a custom command. It lists that server's tabs, but runs the script on this machine, where the agents' files aren't. You'd get no folders, summaries or messages, and the footer says so.

`name` is what this machine is called next to the others:

```lua
name = "laptop"
```

## Colours

![The dashboard in Rosé Pine, Kanagawa Wave, Dracula, and Catppuccin Latte](images/themes.png)

| `theme` | For |
| --- | --- |
| `nord` | Dark and light: it follows the app's appearance |
| `rex` | Rex's own theme, whichever you use, in dark and light: see [below](#following-rexs-theme) |
| A dark background | `adwaita-dark`, `ayu-dark`, `ayu-mirage`, `catppuccin-frappe`, `catppuccin-macchiato`, `catppuccin-mocha`, `cobalt2`, `dracula`, `duskfox`, `everforest-dark`, `everforest-dark-hard`, `flexoki-dark`, `github-dark`, `github-dimmed`, `gruvbox-dark`, `gruvbox-dark-hard`, `gruvbox-material-dark`, `horizon`, `iceberg-dark`, `kanagawa-dragon`, `kanagawa-wave`, `melange-dark`, `monokai`, `night-owl`, `nightfox`, `one-dark`, `poimandres`, `rose-pine`, `rose-pine-moon`, `snazzy`, `solarized-dark`, `synthwave`, `tokyo-moon`, `tokyo-night`, `tokyo-storm`, `tomorrow-night`, `vesper` |
| A light background | `adwaita-light`, `ayu-light`, `catppuccin-latte`, `dayfox`, `everforest-light`, `flexoki-light`, `github-light`, `gruvbox-light`, `gruvbox-light-hard`, `gruvbox-material-light`, `iceberg-light`, `kanagawa-lotus`, `light-owl`, `melange-light`, `one-light`, `rose-pine-dawn`, `solarized-light`, `tokyo-day`, `tomorrow` |

Capitals don't matter, and a space is as good as a dash: `"Rose Pine Moon"` is `rose-pine-moon`.

One theme for both appearances, or one for each. A side you leave out is Nord:

```lua
theme = "gruvbox-dark"
theme = { light = "gruvbox-light", dark = "tokyo-night" }
```

**The background** stays Rex's, so pick a theme that suits it. To have the theme's own instead:

```lua
theme_background = true
```

**Single colours** win over the theme's:

```lua
colors = { you = "#ff9e64", card = { light = "#e6e9ef", dark = "#1b1e26" } }
```

| Name | Where you see it |
| --- | --- |
| `bright`, `text`, `soft`, `faint` | Text, from names to the quietest |
| `rule` | Lines between parts |
| `you` | Needs you, headings in the details, the edge of the reply box |
| `work`, `done`, `bad` | Working, finished, and problems |
| `link` | "5 more lines" where something is shortened |
| `folder`, `host` | The words in the folder and machine tags |
| `folder_card`, `host_card` | The backgrounds of those tags |
| `card`, `code` | The backgrounds of the selected agent and the reply box, and of code |
| `cpu` | The CPU graphs |
| `ground` | The whole background. Not set unless `theme_background` is on |
| `cursor` | The cursor in the reply box |

A colour is `"#rrggbb"`, a name such as `"red"` or `"bright_red"`, a number from 0 to 255, or `{ light = …, dark = … }` with one of those for each appearance.

### Following Rex's theme

```lua
theme = "rex"
```

The dashboard uses the 16 colours of your Rex theme, on its background, and changes with it. (`"terminal"`, its earlier name, works too.)

**If the greys look off,** turn on **Use extended theme palette** in Rex's Settings > Themes, for dark, light or both. Quieter text and the backgrounds of tags are greys that a theme doesn't list, and with this on Rex takes them from your theme too.

**For an exact match,** give the dashboard the Ghostty file you imported into Rex, as in [Making your own](#making-your-own). Then it knows the colours and mixes the rest from them. A block can't read Rex's theme by itself.

### Picking one

![The picker, with Everforest shown on the dashboard](images/picker.png)

Press `T` in the dashboard. `up` and `down` show each theme on the dashboard itself, letters find one by name, `enter` keeps it and `esc` goes back to what you had.

A theme you pick comes with its own background, in light and dark alike, and is remembered. To go back, pick **From your settings**. Changing `theme` in the Rex config also takes over again.

### Making your own

Put a file in `~/.config/rex/wip-themes/`. Its name is the theme's name, and updates of rex-wip leave it alone. Eight lines are enough:

```ini
background = #101418
foreground = #dde3ea
you = #ffcc66
work = #66aaff
done = #77dd88
bad = #ff6677
link = #66dddd
host = #cc99ff
```

Press `T` to see it. After a change, close the picker and open it again.

The rest is mixed from those, but a file can set any name from the table above except `ground`, which is `background` here. **Text stays readable:** a colour too faint for its background is made stronger, only as far as it takes.

**A Ghostty theme works as it is.** Rex imports the same files, so one file can colour both:

1. Get one, such as from [iTerm2 Color Schemes](https://github.com/mbadolato/iTerm2-Color-Schemes/tree/master/ghostty), which has over a thousand.
2. Import it in Rex, in Settings > Themes > Import Theme.
3. Copy it to `~/.config/rex/wip-themes/` and pick it with `T`, or name it in the config: `theme = "Rose Pine Moon"`. `"rose-pine-moon"` is the same.

Yellow becomes `you`, blue `work`, green `done`, red `bad`, cyan `link` and magenta `host`. Add a line such as `work = #9ccfd8` to the file to change one. A file with the name of a built-in theme wins over it.

## Notifications

```lua
notify = true
```

| `notify` | You hear about |
| --- | --- |
| `false` | Nothing |
| `true` | An agent that asked you something or has a next step for you |
| `"all"` | Those, and an agent that waits for a permission or stopped with an error |

They work on macOS, and on a Linux desktop with `notify-send`. A notification names the agent and says what it needs. Clicking it doesn't open the tab.

**What it says** can be read on the lock screen like any other. To leave only the agent's name and the kind of thing it needs:

```lua
notify_text = false
```

**When they come:**

- Not for what you can see: the tab in front, or anything while a dashboard is in front. The dashboard can't tell whether the Rex app itself is behind another app, so the tab in front there counts as seen.
- Not for agents that were already waiting when Rex started.
- At most one a minute. Several agents share one.

**With Rex's own notifications:** Rex for Mac can announce blocked, failed and finished programs by itself, while the app is in the background: see **Show system notifications**, **Blocked**, **Error** and **Done** in Settings > Notifications > Program Activity.

- Keep those on and use `notify = true`, which adds what Rex can't tell. If you get two for one agent, turn off **Done** there.
- Or have them all from here with `notify = "all"`, and turn Rex's off. On Linux, where Rex has no app, this is the one to use.

**While no dashboard is open,** your agents are still read for this: every 15 seconds here, and every minute on other machines, or less often if you set longer times below. If a notification can't be shown, such as on a server without a desktop, they stop until the next reload, and `rex server logs` says why.

## How often it reads

```lua
refresh_seconds = 5
remote_refresh_seconds = 30
```

These are for while a dashboard is open. With none open, nothing is read, unless notifications are on. A longer `remote_refresh_seconds` means fewer connections to other machines.

The CPU graphs have their own rate, which `-` and `+` change in the dashboard.

```lua
stale_days = 7
```

An agent that asked you something stays in Needs you until you answer it, or until it has had no news for this many days. Then it moves to Quiet. One that waits for a permission or stopped with an error stays, however old it is.

## The shortcuts that open it

These aren't settings, but the last line of the setup code. Change the keys there, or leave one out:

```lua
require("wip.bindings"){ toggle = "ctrl+b>a", tab = "ctrl+b>shift+a" }
```

| | |
| --- | --- |
| `toggle` | Shows the dashboard over the current tab, or hides it |
| `tab` | Opens it in a tab of its own, or goes to that tab |

`ctrl+b>a` means `ctrl+b`, then `a`. Both are also in Rex's command palette, as "WIP: Show or Hide Agents" and "WIP: Open in a Tab".

## What it remembers by itself

The full or compact list (`c`), the CPU rate (`-` and `+`) and the theme you picked (`T`) are kept as you left them, in `~/.local/state/rex-wip.json`.

## When something is wrong

- **A name it doesn't know, or a value of the wrong kind,** is named in red in the footer. That setting is left out, and the rest work.
- **A theme that doesn't exist, or a file with a mistake,** is named there too, and you get Nord. `T` says which line is wrong.
- **"Its command runs here, not there"?** Use its SSH name or a registered Rex host with `transport = "rex"`, as in [Other machines](#other-machines).
- **Nothing changed?** Run `rex config reload`. If the dashboard doesn't open at all, `rex server logs` has the reason.
