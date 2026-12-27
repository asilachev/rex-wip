#!/bin/sh
# Prints what Codex recorded about running sessions. common.sh goes in front of it.
# shellcheck disable=SC2154,SC2034,SC2012 # fields sets them, and common.sh reads them
root=${CODEX_HOME:-$HOME/.codex}

# The start of a session's first line, before the long instructions in it.
head_of() { head -c 4000 "$1" 2>/dev/null | head -n 1; }
cwd_of() { head_of "$1" | sed -n 's/^{[^{]*"type":"session_meta".*[{,]"cwd":"\([^"\\]*\)".*/\1/p'; }

# Codex titles the terminal "NAME | FOLDER", with "..." where it cuts either, and keeps the names
# in an index. These are the sessions that fit $title. Old ones are compressed (.jsonl.zst), so
# they don't count.
named() {
  folder=${title##* | }
  [ "$folder" != "$title" ] && [ -f "$root/session_index.jsonl" ] || return
  NAME=${title% | *} awk '
    BEGIN { want = ENVIRON["NAME"]; if (want ~ /\.\.\.$/) cut = substr(want, 1, length(want) - 3) }
    match($0, /"id":"[0-9A-Za-z-]+"/) {
      id = substr($0, RSTART + 6, RLENGTH - 7)
      if (!match($0, /"thread_name":"([^"\\]|\\.)*"/)) next
      name = substr($0, RSTART + 15, RLENGTH - 16)
      gsub(/\\[nrt]/, " ", name); gsub(/\\"/, "\"", name); gsub(/\\\\/, "\\", name)
      gsub(/ +/, " ", name); sub(/^ /, "", name); sub(/ $/, "", name)
      names[id] = name # a renamed session is there twice, and the last one counts
    }
    END { for (id in names) if (names[id] == want || cut != "" && index(names[id], cut) == 1) print id }
  ' "$root/session_index.jsonl" | while read -r id; do
    for f in "$root"/sessions/*/*/*/rollout-*-"$id".jsonl; do
      [ -f "$f" ] || continue
      # The folder is the project, which can be above the one Codex works in.
      case $folder in
        *...) case $(cwd_of "$f")/ in */"${folder%...}"*) echo "$f" ;; esac ;;
        *) case $(cwd_of "$f")/ in */"$folder"/*) echo "$f" ;; esac ;;
      esac
    done
  done
}

# The sessions that some processes have open, without those of subagents.
sessions_in() {
  open_in "$1" '.*\/rollout-[^/]*\.jsonl' | while read -r f; do
    case $(head_of "$f") in *'"source":{"subagent"'*) ;; *) echo "$f" ;; esac
  done
}

# Which session an agent is in. Codex often keeps the sessions of all its terminals open in one
# shared "app-server", so open files alone don't tell which terminal shows which session.
find_session() {
  found=$(named)
  if one "$found"; then echo "$found"; return; fi
  [ "$look" = 1 ] || return
  processes
  own=$(own)
  mine=$(sessions_in "$own")
  if one "$mine"; then echo "$mine"; return; fi
  [ -n "$found" ] || return
  # Several sessions have this name: the one it was told to resume, or the only one that's open.
  told=$(printf '%s\n' "$found" | while read -r f; do
    id=${f%.jsonl}; id=${id##*/rollout-????-??-??T??-??-??-}
    for p in $own; do
      printf '%s\n' "$list" | awk -v p="$p" '$1 == p' | grep -qF -e " resume $id" && echo "$f" && break
    done
  done)
  if one "$told"; then echo "$told"; return; fi
  all=$(sessions_in "$(printf '%s\n' "$list" | awk '/(^|[\/ ])codex( |$)/ { print $1 }')")
  told=$(printf '%s\n' "$found" | while read -r f; do
    # By name, since the folder may be reached through a link.
    printf '%s\n' "$all" | grep -qF -e "/${f##*/}" && echo "$f"
  done)
  if one "$told"; then echo "$told"; fi
}

for arg; do
  fields "$arg"
  file=$known
  if [ "$look" = 1 ] || [ ! -f "$file" ]; then file=$(find_session); fi
  [ -f "$file" ] || continue
  [ "$file" = "$known" ] || seen=
  dir=$(cwd_of "$file")
  [ -n "$dir" ] || continue # not a format this knows
  id=${file%.jsonl}
  say file "$file"
  say session "${id##*/rollout-????-??-??T??-??-??-}"
  place "$dir"
  # Older versions wrote user_message and agent_message.
  prompt='"(item":\{"type":"UserMessage|payload":\{"type":"user_message)"'
  spoke='"(item":\{"type":"AgentMessage|payload":\{"type":"agent_message)"'
  ended='"payload":\{"type":"(task_complete|turn_aborted)"'
  added '"(item":\{"type":"(UserMessage|AgentMessage)|event_msg","payload":\{"type":"(user_message|agent_message|task_complete|turn_aborted))"' \
    "$prompt" || continue
  say prompt "$(last "$prompt")"
  say said "$(last "$spoke|\"last_agent_message\":\"")"
  say acted "$(last "$spoke|$ended" | sed -n 's/^{"timestamp":"\([0-9T:.Z-]*\)".*/\1/p')"
  say size "$size"
done
exit 0
