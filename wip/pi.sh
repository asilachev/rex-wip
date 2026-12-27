#!/bin/sh
# Prints what Pi recorded about running sessions. common.sh goes in front of it.
# shellcheck disable=SC2154,SC2034,SC2012 # fields sets them, and common.sh reads them
root=${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}
line='^\{"type":"message","id":"[^"]*","parentId":[^,]*,"timestamp":"[^"]*","message":\{"role":'

when() { sed -n 's/^{"type":"message","id":"[^"]*","parentId":[^,]*,"timestamp":"\([^"]*\)".*/\1/p'; }

# Pi keeps no file open and names none, but reports to Rex the moment it starts or ends its work,
# which is also when it writes a message. So it's the session in its folder with a message from
# that very second. An idle Pi has just started, left its session or been interrupted, and Rex
# can't tell which.
find_session() {
  [ "$state" != idle ] && [ -n "$time" ] && [ -n "$cwd" ] || return
  at=$(echo "$time" | epoch)
  fits=$(ls -t "$root"/sessions/*/*.jsonl 2>/dev/null | head -n 20 | while read -r f; do
    [ "$(cwd_of "$f")" = "$cwd" ] || continue
    tail -c 200000 "$f" | when | tail -n 50 | epoch |
      awk -v at="$at" '$1 >= at - 1 && $1 <= at + 1 { near = 1 } END { exit !near }' && echo "$f"
  done)
  if one "$fits"; then echo "$fits"; return; fi
  # Nothing new in any session leaves it in the one it was in.
  if [ -z "$fits" ] && [ "$state" != working ] || printf '%s\n' "$fits" | grep -qxF -e "$known"; then echo "$known"; fi
}
cwd_of() { head -n 1 "$1" | sed -n 's/^{"type":"session".*"cwd":"\([^"\\]*\)".*/\1/p'; }

for arg; do
  fields "$arg"
  place "$cwd"
  file=$known
  if [ "$look" = 1 ] || [ ! -f "$file" ]; then file=$(find_session); fi
  [ -f "$file" ] || continue
  [ "$file" = "$known" ] || seen=
  id=${file%.jsonl}
  say file "$file"
  say session "${id##*_}"
  added "$line\"(user|assistant)\"" "$line\"user\"" || continue
  say prompt "$(last "$line\"user\"")"
  say said "$(last "$line\"assistant\".*\\{\"type\":\"text\"")"
  say acted "$(last "$line\"assistant\"" | when)"
  say size "$size"
done
exit 0
