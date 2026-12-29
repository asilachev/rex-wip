#!/bin/sh
# Makes the screenshots for the README and the site from made-up agents (demo.lua), in a container
# with its own Rex server, so nothing of yours can show up in them. Needs Docker,
# Chrome and the JetBrains Mono Nerd Font. The parts images come from the design.
set -eu
cd "$(dirname "$0")/.."
CHROME=${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}
DOCS=$PWD/docs/images
SITE=$PWD/site/images
THEMES="rose-pine kanagawa-wave dracula catppuccin-latte"
work=$(mktemp -d)
name=rex-wip-shots-$$
trap 'docker rm -f "$name" >/dev/null 2>&1; rm -rf "$work"' EXIT
mkdir -p "$DOCS" "$SITE"

docker build -q -t rex-wip-shots - >/dev/null <<'IMAGE'
FROM debian:stable-slim
RUN apt-get update -qq && apt-get install -y -qq curl ca-certificates procps jq
RUN curl -fsSL https://pkgs.superlogical.com/rex/install.sh | sh -s -- --tarball --channel preview
IMAGE
docker run -d --name "$name" -e LC_ALL=C.UTF-8 rex-wip-shots sleep 600 >/dev/null
docker exec "$name" mkdir -p /root/.config/rex
docker cp -q . "$name:/root/.config/rex/rex-wip"
docker cp -q init.example.lua "$name:/root/.config/rex/init.lua"
docker cp -q scripts/demo.lua "$name:/root/.config/rex/rex-wip/wip/demo.lua"

docker exec -i -e THEMES="$THEMES" "$name" sh -s <<'SCENES'
set -eu
mkdir /root/shots
rex server start >/dev/null 2>&1
sleep 1
session=$(rex api call session.create '{"label":"demo"}' | jq -r '.session_id // .session.session_id')
block=$(rex api call -s "$session" session.new_block '{"flavor":"asilachev.wip.dashboard"}' | jq -r '.block_id // .block.block_id')
size() { rex block call -b "$block" resize "{\"columns\":$1,\"rows\":$2}" >/dev/null; }
key() { rex send-key -b "$block" "$@"; }
type_in() { printf %s "$1" | rex send -b "$block"; }
shot() { sleep 0.6; rex capture -b "$block" --format html >"/root/shots/$1.txt"; }
size 168 46
sleep 20 # by now one agent has finished and one has got stuck
shot list
size 124 26
shot og
size 168 46
key r
type_in "20, and load more on scroll"
shot reply
key esc
key c
size 168 26
shot compact
type_in "/web-app"
shot filter
key esc
key c
size 46 40
key right
shot phone
size 46 27
shot narrow
key left
size 46 25
shot narrow-list
key c
size 80 25
key home
key down
key down
shot compact-list
key c
size 168 37
key r # the draft from before is still there
shot answer
size 86 22
key enter
sleep 1
type_in "yes"
shot next
key esc
size 120 30
sleep 5 # until the footer's notice is gone
key home
key r
shot choice
size 67 29
shot prompt
size 46 29
shot narrow-prompt
size 120 30
key esc
type_in "/quickstart"
key up
key x
size 120 20
shot close
key esc
key esc
size 120 30
key home
type_in T
sleep 0.3
i=0
while [ $i -lt 12 ]; do key down; i=$((i + 1)); done # everforest-dark
shot picker
key esc
# Each theme starts the scene again.
config=/root/.config/rex/init.lua
cp "$config" /root/init.lua
size 84 24
for theme in $THEMES; do
  sed "s/settings = {/settings = { theme = \"$theme\", theme_background = true,/" /root/init.lua >"$config"
  rex config reload >/dev/null
  sleep 2
  shot "$theme"
done
SCENES

# page WIDTH HEIGHT: the styles around the captured cells. A cell is 8 by 18 pixels, with 10
# around the grid.
page() {
  printf '<meta charset="utf-8"><style>html,body{margin:0;background:transparent}'
  printf 'body{display:flex;flex-wrap:wrap;gap:16px}'
  printf 'main{box-sizing:border-box;width:%spx;height:%spx;padding:10px;overflow:hidden;' "$1" "$2"
  printf 'border-radius:12px;background:#2e3440;color:#d8dee9}'
  # The terminal's own yellow, blue, green and red, for the sample of the theme "rex" in the picker.
  printf ':root{--vt-palette-1:#bf616a;--vt-palette-2:#a3be8c;--vt-palette-3:#ebcb8b;--vt-palette-4:#81a1c1}'
  printf 'main *{font:inherit}main>div{font:13.5px/18px "JetBrainsMono Nerd Font Mono"!important;letter-spacing:-.1px}'
  printf 'main div div{display:inline-block!important;height:18px;vertical-align:top}</style>'
}

# picture NAME WIDTH HEIGHT FOLDER: takes NAME.html as a picture. Each has its own profile, since
# Chrome otherwise keeps the size of the window before, and cuts the picture.
picture() {
  "$CHROME" --headless --disable-gpu --hide-scrollbars --force-device-scale-factor=2 \
    --default-background-color=00000000 --user-data-dir="$work/chrome-$1" \
    --window-size="$2,$3" --screenshot="$4/$1.png" "file://$work/$1.html" >/dev/null 2>&1
  got=$(sips -g pixelWidth -g pixelHeight "$4/$1.png" | awk '/pixel/ { printf "%s ", $2 }')
  [ "$got" = "$(($2 * 2)) $(($3 * 2)) " ] || { echo "$1.png has the wrong size: $got" >&2; exit 1; }
}

# render NAME COLUMNS ROWS FOLDER
render() {
  width=$(($2 * 8 + 20)) height=$(($3 * 18 + 20))
  {
    page "$width" "$height"
    # A theme's own background goes around the grid too.
    ground=
    [ "$1" != picker ] || ground=$(grep -o 'background-color: rgb([^)]*)' "$work/$1.txt" | head -n 1)
    printf '<main style="%s">' "$ground"
    cat "$work/$1.txt"
    printf '</main>'
  } >"$work/$1.html"
  picture "$1" "$width" "$height" "$4"
}

# The themes, two by two in one picture. Each has its own background, also around the grid.
render_themes() {
  {
    page 692 452
    for theme in $THEMES; do
      ground=$(grep -o 'background-color: rgb([^)]*)' "$work/$theme.txt" | head -n 1)
      printf '<main style="%s">' "$ground"
      cat "$work/$theme.txt"
      printf '</main>'
    done
  } >"$work/themes.html"
  picture themes 1400 920 "$DOCS"
  cp "$DOCS/themes.png" "$SITE/themes.png"
}

# The picture of a link to the landing page, with its gradient and headline.
render_og() {
  {
    page 1012 488
    printf '<style>@font-face{font-family:F;font-weight:300 800;src:url("file://%s/site/fonts/FunnelDisplay-latin.woff2")}' "$PWD"
    printf 'body{display:block;height:675px;background:radial-gradient(40%% 45%% at 0 100%%,#00a9dc,#00a9dc00),'
    printf 'linear-gradient(60deg,#0b6bf2,#5b45f5 50%%,#a834ea)}'
    printf 'h1{margin:0;padding:26px 0 22px;text-align:center;color:#fff;font:700 56px/1.1 F;letter-spacing:-.025em}'
    printf 'main{zoom:1.1;margin:0 auto;box-shadow:0 20px 56px #0b102680}</style><h1>Know what every agent needs</h1><main>'
    cat "$work/og.txt"
    printf '</main>'
  } >"$work/og.html"
  picture og 1200 675 site
}

docker cp -q "$name:/root/shots/." "$work/"

# Four at a time, so the computer stays usable.
jobs=
together() {
  "$@" &
  jobs="$jobs $!"
  # shellcheck disable=SC2086 # one word for each job
  set -- $jobs
  [ $# -lt 4 ] || finish
}
finish() {
  for job in $jobs; do wait "$job" || exit 1; done
  jobs=
}
together render list 168 46 "$DOCS"
together render reply 168 46 "$DOCS"
together render compact 168 26 "$DOCS"
together render filter 168 26 "$DOCS"
together render phone 46 40 "$DOCS"
together render choice 120 30 "$DOCS"
together render close 120 20 "$DOCS"
together render picker 120 30 "$DOCS"
together render_themes
together render answer 168 37 "$SITE"
together render next 86 22 "$SITE"
together render compact-list 80 25 "$SITE"
together render narrow 46 27 "$SITE"
together render prompt 67 29 "$SITE"
together render narrow-prompt 46 29 "$SITE"
together render_og
together render narrow-list 46 25 "$SITE"
finish
echo "Screenshots are in docs/images and site/images."
