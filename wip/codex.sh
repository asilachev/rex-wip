#!/bin/sh
# Prints what Codex recorded about running sessions, one "PID<TAB>KIND<TAB>VALUE" per line.
# An argument is PID, SIZE, LOOK, FILE and TITLE with tabs between them. FILE is the session matched
# before and SIZE how much of it is read; both may be empty. LOOK is 1 when the agent changed since,
# so it may be in another session now. Prints nothing about an agent whose session isn't certain.
LC_ALL=C; export LC_ALL
PATH=$PATH:/usr/sbin:/sbin # a Mac's lsof
root=${CODEX_HOME:-$HOME/.codex}
tab=$(printf '\t')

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
open_in() {
  [ -n "$1" ] || return
  if [ -d /proc/self/fd ]; then
    for p in $1; do ls -l "/proc/$p/fd" 2>/dev/null; done | sed -n 's/.* -> \(.*\/rollout-[^/]*\.jsonl\)$/\1/p'
  else
    lsof -a -w -p "$(echo "$1" | tr -s ' \n' ',')" -Fn 2>/dev/null | sed -n 's/^n\(.*\/rollout-[^/]*\.jsonl\)$/\1/p'
  fi | sort -u | while read -r f; do
    case $(head_of "$f") in *'"source":{"subagent"'*) ;; *) echo "$f" ;; esac
  done
}

one() { [ -n "$1" ] && [ "$(printf '%s\n' "$1" | wc -l)" -eq 1 ]; }

# Which session an agent is in. Codex often keeps the sessions of all its terminals open in one
# shared "app-server", so open files alone don't tell which terminal shows which session.
find_session() {
  found=$(named)
  if one "$found"; then echo "$found"; return; fi
  [ "$look" = 1 ] || return
  list=$(ps -axo pid=,ppid=,args= 2>/dev/null)
  # What it started counts too, since the process Rex knows may only be a wrapper.
  own=$(printf '%s\n' "$list" | awk -v root="$pid" '
    { up[$1] = $2; if (/app-server/) shared[$1] = 1; ids[NR] = $1 }
    END { for (n = 1; n <= NR; n++) {
      for (p = ids[n]; p > 1 && p != root && !shared[p]; p = up[p]);
      if (p == root) print ids[n]
    } }')
  mine=$(open_in "$own")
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
  all=$(open_in "$(printf '%s\n' "$list" | awk '/(^|[\/ ])codex( |$)/ { print $1 }')")
  told=$(printf '%s\n' "$found" | while read -r f; do
    # By name, since the folder may be reached through a link.
    printf '%s\n' "$all" | grep -qF -e "/${f##*/}" && echo "$f"
  done)
  if one "$told"; then echo "$told"; fi
}

for arg; do
  pid=${arg%%"$tab"*}; arg=${arg#*"$tab"}
  seen=${arg%%"$tab"*}; arg=${arg#*"$tab"}
  look=${arg%%"$tab"*}; arg=${arg#*"$tab"}
  known=${arg%%"$tab"*}; title=${arg#*"$tab"}
  file=$known
  if [ "$look" = 1 ] || [ ! -f "$file" ]; then file=$(find_session); fi
  [ -f "$file" ] || continue
  [ "$file" = "$known" ] || seen=
  dir=$(cwd_of "$file")
  [ -n "$dir" ] || continue # not a format this knows
  printf '%s\tfile\t%s\n' "$pid" "$file"
  # A git worktree goes by its repository's name, as in collect.sh.
  name=$dir
  case $(git -C "$dir" rev-parse --git-dir 2>/dev/null) in
    */worktrees/*)
      name=$(git -C "$dir" rev-parse --git-common-dir)
      case ${name##*/} in .*) name=${name%/*} ;; *) name=${name%.git} ;; esac
      ;;
  esac
  name=${name%/}
  printf '%s\tfolder\t%s\n' "$pid" "${name##*/}"
  printf '%s\tbranch\t%s\n' "$pid" "$(GIT_OPTIONAL_LOCKS=0 git -C "$dir" symbolic-ref --short -q HEAD 2>/dev/null)"
  size=$(wc -c <"$file" | tr -d ' ')
  [ "$size" = "$seen" ] && continue
  # Read what was added since the last look; the first time that's the last 2 MB, and the whole
  # session only if there's no prompt in there. Older versions wrote user_message and agent_message.
  # One pattern, and no tail for the whole: a Mac's grep and tail are slow with big files.
  events() {
    if [ "$1" -gt 1 ]; then tail -c "+$1" "$file" | head -c "$((size - $1 + 1))"; else head -c "$size" "$file"; fi |
      grep -E '"(item":\{"type":"(UserMessage|AgentMessage)|event_msg","payload":\{"type":"(user_message|agent_message|task_complete|turn_aborted))"'
  }
  last() { printf '%s\n' "$new" | grep -F "$@" | tail -n 1; }
  prompts() { last -e '"item":{"type":"UserMessage"' -e '"payload":{"type":"user_message"'; }
  from=$((${seen:-0} + 1))
  [ -z "$seen" ] && [ "$size" -gt 2000000 ] && from=$((size - 2000000))
  [ "$from" -gt "$size" ] && from=1
  # A line that's still being written waits for the next look.
  if [ -n "$(tail -c "+$size" "$file" | head -c 1)" ]; then
    size=$((size - $(tail -c "+$from" "$file" | head -c "$((size - from + 1))" | tail -n 1 | wc -c)))
    [ "$size" -ge "$from" ] || continue
  fi
  new=$(events "$from")
  prompt=$(prompts)
  if [ -z "$prompt$seen" ] && [ "$from" -gt 1 ]; then new=$(events 1); prompt=$(prompts); fi
  said=$(last -e '"item":{"type":"AgentMessage"' -e '"payload":{"type":"agent_message"' -e '"last_agent_message":"')
  acted=$(last -e '"item":{"type":"AgentMessage"' -e '"payload":{"type":"agent_message"' \
    -e '"payload":{"type":"task_complete"' -e '"payload":{"type":"turn_aborted"' |
    sed -n 's/^{"timestamp":"\([0-9T:.Z-]*\)".*/\1/p')
  [ -n "$prompt" ] && printf '%s\tprompt\t%s\n' "$pid" "$prompt"
  [ -n "$said" ] && printf '%s\tsaid\t%s\n' "$pid" "$said"
  [ -n "$acted" ] && printf '%s\tacted\t%s\n' "$pid" "$acted"
  printf '%s\tsize\t%s\n' "$pid" "$size"
done
exit 0
