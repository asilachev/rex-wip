# Design

The reference is the design file, `~/Graphics/rex-wip.pen`, on the owner's Mac. It holds the
screens, their states, the named parts, the logo and the landing page. `README parts` and
`README row` are exported by hand to `docs/images/parts.png` and `docs/images/parts-row.png`,
`docs/images/demo.jpg` is the demo video's cover (#45), and every other image comes from
`scripts/shots.sh`.

## The parts

Use these names in code, issues and docs. The README describes each one.

| Part | Holds |
| --- | --- |
| Header | Counts, Away note, Machines |
| List | Rows in three groups: Needs you, Working, Quiet |
| Row | Dot, tab name, folder tag with the branch, machine tag, age, then three lines of text |
| Details | Summary with the running tasks, last message, what it asks or wants to do, Reply box with your reply or the choices; in that order |
| Footer | The shortcuts, the question before closing a tab, or a Notice, or a problem in red for as long as it lasts (#5). Notices and the keys for typing go before a problem |

## Colours

In every theme amber or yellow is you, blue is work, green is done and red is bad (#1). A few have no
such colour of their own, and keep to their palette (#59): work is purple in Dracula, Vesper and
Rosé Pine Dawn, and done is a second blue in the three Rosé Pines. You is yellow or orange in all of
them, work never is, and the four look different: the tests check that.
`test/theme_test.lua` asks for a contrast of 4.5:1 for text and 3:1 for faint text, dots and graphs.
Nord's dark red and tags are a little below that, because the default keeps its look. The dividers
aren't checked: they carry no meaning.

## Limits set by Rex

- A draw that takes over 250 ms is stopped, so drawing stays cheap: read and measure on timers.
- Rex picks a `{ light, dark }` colour by the scheme its client sets on the block, or else by how
  bright the block's background is. Without either it's dark.
- Rex stretches the background of the cells at the edge into the window's margin, so a highlight
  stays one column away from the edge.

## Taste

The owner's feedback, from 2026-12-26 on:

- **A list, not cards:** it fits smaller screens and suits the keyboard.
- **No tree or timeline lines** in the list.
- **Not too condensed:** a full row has a summary, in three lines. One-line rows are for the compact
  list.
- **Simple shortcuts:** single keys, such as `c` and `/`.
- **CPU use only in the header,** one graph per machine drawn like btop's, none per agent.
- **Sections in Details are divided,** with yellow headings, so they don't blend into the text.
- **A working agent's dot pulses** slowly.
- **Bright gradients** behind images, never white.
- **A window on the landing page** has a gap below it, or runs under the edge; it never ends exactly
  on it.
- **Headings on the landing page** are in Funnel Display, which the owner picked from seven fonts on
  2026-12-28. One that is a single sentence has no full stop.
- **GitHub's mark** goes before every button and menu link to GitHub.
- **No line below the last row** of a table or list, such as the keys.
- **An Oxford comma** in every list of three or more, on the landing page and in the README.
- **The demo video is a link,** never a player (#45). On the landing page it's a white button on the
  first screenshot, because its cover "seems to be blending" with the gradients around it (#48,
  2026-12-29). It's no bigger than the other buttons (#50).
- **The logo** follows the house wordmark, with a green square centred on the letters' height.
