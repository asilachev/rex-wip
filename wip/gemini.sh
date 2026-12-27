#!/bin/sh
# Prints what Gemini CLI recorded about running sessions. common.sh goes in front of it.
# shellcheck disable=SC2154,SC2034,SC2012 # fields sets them, and common.sh reads them
root=$HOME/.gemini/tmp

# Gemini reports nothing to Rex, but says in its title whether it works.
state_of() {
  case $title in
    '✦ '* | '⏲ '*) echo working ;;
    '✋ '*) echo blocked ;;
    '◇ '*) echo 'done' ;;
  esac
}

# How many Gemini run in this folder, in Rex or not. Each may be two processes, the second
# started by the first.
here() {
  pids=$(printf '%s\n' "$list" | awk '
    / gemini( |$)|\/gemini( |$)|\/gemini\.js( |$)/ { up[$1] = $2 }
    END { for (p in up) if (!(up[p] in up)) print p }')
  [ -n "$pids" ] || return
  if [ -d /proc/self/cwd ]; then
    for p in $pids; do readlink "/proc/$p/cwd"; done
  else
    lsof -a -w -d cwd -p "$(echo "$pids" | tr -s ' \n' ',')" -Fn 2>/dev/null | sed -n 's/^n//p'
  fi | grep -cxF -e "$cwd"
}

# Gemini keeps no session open and names none, but writes every prompt you type to logs.json, with
# its session. So it's the one session with a prompt since the process started, if no other Gemini
# runs in the folder.
find_session() {
  for f in "$root"/*/.project_root; do
    [ -f "$f" ] && [ "$(cat "$f")" = "$cwd" ] && project=${f%/*}
  done
  [ -n "$project" ] && [ -f "$project/logs.json" ] || return
  [ "$(here)" = 1 ] || return
  since=$(started)
  ids=$(awk -F '"' '$2 == "sessionId" { id = $4 } $2 == "timestamp" { print $4, id }' "$project/logs.json" |
    tail -n 200 | epoch | awk -v since="$since" '$1 >= since { print $2 }' | sort -u)
  one "$ids" || return
  # A resumed session can have a file for each time.
  ls -t "$project"/chats/session-*-"$(printf '%.8s' "$ids")".json* 2>/dev/null | head -n 1
}

# Older versions rewrite one indented object each time. This puts each message on a line.
flat() { awk '/^    \{$/ { s = "" } { s = s $0 } /^    \},?$/ { sub(/,$/, "", s); gsub(/  +/, "", s); print s }' "$file"; }

for arg; do
  fields "$arg"
  processes
  project=
  place "$cwd"
  say state "$(state_of)"
  file=$(find_session)
  [ -f "$file" ] || continue
  [ "$file" = "$known" ] || seen=
  id=${file##*-}
  say file "$file"
  say session "gemini-${id%%.*}"
  user='^\{"id": ?"[^"]*", ?"timestamp": ?"[^"]*", ?"type": ?"user"'
  model='^\{"id": ?"[^"]*", ?"timestamp": ?"[^"]*", ?"type": ?"gemini"'
  case $file in
    *.json)
      size=$(wc -c <"$file" | tr -d ' ')
      [ "$size" = "$seen" ] && continue
      new=$(flat)
      ;;
    *) added "$user|$model" "$user" || continue ;;
  esac
  # The first one isn't yours: it describes the folder.
  say prompt "$(printf '%s\n' "$new" | grep -vF '<session_context>' | grep -E -e "$user" | tail -n 1)"
  say said "$(printf '%s\n' "$new" | grep -vE '"content": ?""' | grep -E -e "$model" | tail -n 1)"
  say acted "$(last "$model" | sed 's/^{"id": *"[^"]*", *"timestamp": *"\([^"]*\)".*/\1/')"
  say size "$size"
done
exit 0
