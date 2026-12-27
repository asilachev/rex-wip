#!/bin/sh
# Makes the screenshots for the README and the site from made-up agents (demo.lua), in a container
# with its own Rex server, so nothing of yours can show up in them. Needs Docker,
# Chrome and the JetBrains Mono Nerd Font. The parts images come from the design.
set -eu
cd "$(dirname "$0")/.."
CHROME=${CHROME:-/Applications/Google Chrome.app/Contents/MacOS/Google Chrome}
DOCS=$PWD/docs/images
SITE=$PWD/site/images
work=$(mktemp -d)
name=rex-wip-shots-$$
trap 'docker rm -f "$name" >/dev/null 2>&1; rm -rf "$work"' EXIT
mkdir -p "$DOCS" "$SITE"

docker build -q -t rex-wip-shots - >/dev/null <<'IMAGE'
FROM debian:stable-slim
RUN apt-get update -qq && apt-get install -y -qq curl ca-certificates procps jq
RUN curl -fsSL https://pkgs.superlogical.com/rex/install.sh | sh -s -- --tarball --channel preview
IMAGE
docker run -d --name "$name" -e LC_ALL=C.UTF-8 rex-wip-shots sleep 300 >/dev/null
docker exec "$name" mkdir -p /root/.config/rex
docker cp -q . "$name:/root/.config/rex/rex-wip"
docker cp -q init.example.lua "$name:/root/.config/rex/init.lua"
docker cp -q scripts/demo.lua "$name:/root/.config/rex/rex-wip/wip/demo.lua"

docker exec -i "$name" sh -s <<'SCENES'
set -eu
rex server start >/dev/null 2>&1
sleep 1
session=$(rex api call session.create '{"label":"demo"}' | jq -r '.session_id // .session.session_id')
block=$(rex api call -s "$session" session.new_block '{"flavor":"asilachev.wip.dashboard"}' | jq -r '.block_id // .block.block_id')
size() { rex block call -b "$block" resize "{\"columns\":$1,\"rows\":$2}" >/dev/null; }
key() { rex send-key -b "$block" "$@"; }
type_in() { printf %s "$1" | rex send -b "$block"; }
shot() { sleep 0.6; rex capture -b "$block" --format html >"/root/$1.html"; }
size 168 46
sleep 20 # by now one agent has finished and one has got stuck
shot list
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
SCENES

# render NAME COLUMNS ROWS FOLDER: a cell is 8 by 18 pixels, with 10 around the grid.
render() {
  docker cp -q "$name:/root/$1.html" "$work/$1.txt"
  width=$(($2 * 8 + 20)) height=$(($3 * 18 + 20))
  {
    printf '<meta charset="utf-8"><style>html,body{margin:0;background:transparent}'
    printf 'main{box-sizing:border-box;width:%spx;height:%spx;padding:10px;overflow:hidden;' "$width" "$height"
    printf 'border-radius:12px;background:#2e3440;color:#d8dee9}'
    printf 'main *{font:inherit}main>div{font:13.5px/18px "JetBrainsMono Nerd Font Mono"!important;letter-spacing:-.1px}'
    printf 'main div div{display:inline-block!important;height:18px;vertical-align:top}</style><main>'
    cat "$work/$1.txt"
    printf '</main>'
  } >"$work/$1.html"
  "$CHROME" --headless --disable-gpu --hide-scrollbars --force-device-scale-factor=2 \
    --default-background-color=00000000 --user-data-dir="$work/chrome" \
    --window-size="$width,$height" --screenshot="$4/$1.png" "file://$work/$1.html" >/dev/null 2>&1
  got=$(sips -g pixelWidth -g pixelHeight "$4/$1.png" | awk '/pixel/ { printf "%s ", $2 }')
  [ "$got" = "$((width * 2)) $((height * 2)) " ] || { echo "$1.png has the wrong size: $got" >&2; exit 1; }
}
render list 168 46 "$DOCS"
render reply 168 46 "$DOCS"
render compact 168 26 "$DOCS"
render filter 168 26 "$DOCS"
render phone 46 40 "$DOCS"
render answer 168 37 "$SITE"
render next 86 22 "$SITE"
render compact-list 80 25 "$SITE"
render narrow 46 27 "$SITE"
render narrow-list 46 25 "$SITE"
echo "Screenshots are in docs/images and site/images."
