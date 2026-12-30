#!/bin/sh
# Prints what Codex recorded about running sessions. common.sh goes in front of it.
# shellcheck disable=SC2154,SC2034,SC2012 # fields sets them, and common.sh reads them
# shellcheck disable=SC2030,SC2031 # home_of tries each root in a subshell on purpose

# Each terminal can have a CODEX_HOME of its own (#28), so it's read from the agent's process. The
# process Rex knows may only be a wrapper: the topmost Codex under it counts, since Codex gives what
# it starts only a part of its environment.
codex_process() {
  top=$(printf '%s\n' "$list" | awk -v root="$pid" '
    { up[$1] = $2; ids[NR] = $1
      codex[$1] = $3 ~ /(^|\/)codex$/ || $3 ~ /(^|\/)(node|bun|[a-z]*sh)$/ && $4 ~ /(^|\/)codex(\.js)?$/ }
    END { for (n = 1; n <= NR; n++) if (codex[ids[n]]) {
      top = 0
      for (p = ids[n]; p > 1; p = up[p]) {
        if (codex[p]) top = p
        if (p == root) { print top; exit }
      }
    } }')
  echo "${top:-$pid}"
}

# The home in a process's environment, or nothing if the system doesn't show it. Only this one
# variable is ever kept: the others can be secrets.
home_in() {
  if [ -d /proc/self/fd ]; then
    [ -r "/proc/$1/environ" ] || return
    all=$(tr '\n\0' ' \n' 2>/dev/null <"/proc/$1/environ")
    [ -n "$all" ] || return
    set -- "$(printf '%s\n' "$all" | sed -n 's/^CODEX_HOME=//p' | head -n 1)"
  else
    # ps puts the environment after the arguments, with spaces between.
    args=$(ps -ww -o command= -p "$1" 2>/dev/null)
    all=$(ps -Eww -o command= -p "$1" 2>/dev/null)
    [ -n "${all#"$args"}" ] || return
    set -- "$(printf '%s\n' "${all#"$args"}" | awk '
      i = index($0, " CODEX_HOME=") {
        value = substr($0, i + 12)
        if (match(value, / [A-Za-z_][A-Za-z0-9_]*=/)) value = substr(value, 1, RSTART - 1)
        print value; exit
      }')"
  fi
  case $1 in
    "") echo "$HOME/.codex" ;;
    # One that can't be opened is still the agent's: nothing is found there, and no other is tried.
    /*) (cd "$1" 2>/dev/null && pwd -P) || echo "$1" ;;
    *) echo "/?/$1" ;; # it depends on the folder Codex started in
  esac
}

holds() { [ -d "$1" ] && [ "$(cd "$1" && pwd -P)" = "$(cd "${2%/sessions/*}" 2>/dev/null && pwd -P)" ]; }

# Where the agent keeps its sessions. If its process doesn't say, any home in use may be the one, and
# only a session found in a single one of them is certain.
home_of() {
  mine=$(home_in "$(codex_process)")
  if [ -n "$mine" ]; then echo "$mine"; return; fi
  if one "$homes"; then echo "$homes"; return; fi
  fit=$(printf '%s\n' "$homes" | while read -r root; do
    if [ "$look" != 1 ] && [ -f "$known" ] && holds "$root" "$known"; then echo "$root"; break; fi
    if [ -n "$(find_session)" ]; then echo "$root"; fi
  done)
  if one "$fit"; then echo "$fit"; fi
}

# The start of a session's first line, before the long instructions in it.
head_of() { head -c 4000 "$1" 2>/dev/null | head -n 1; }
cwd_of() { head_of "$1" | sed -n 's/^{[^{]*"type":"session_meta".*[{,]"cwd":"\([^"\\]*\)".*/\1/p'; }

# A revert can leave several transcripts for the same thread (#27). The part
# after the underscore names the rollout, not the thread.
thread_id() {
  base=${1%.jsonl}
  base=${base##*/rollout-????-??-??T??-??-??-}
  printf '%s\n' "${base%%_*}"
}

rollouts() {
  for f in "$root"/sessions/*/*/*/rollout-*-"$1"*.jsonl; do
    [ -f "$f" ] || continue
    case $f in *-"$1".jsonl|*-"$1"_*.jsonl) printf '%s\n' "$f" ;; esac
  done
}

# Check again even on a cache hit: a revert can keep the old file and title.
current() {
  path=$(query "$root/state_5.sqlite" "SELECT rollout_path FROM threads WHERE id = $(quoted "$1") AND archived = 0")
  if [ -z "$path" ]; then path=$(rollouts "$1"); fi
  if one "$path" && [ "$(thread_id "$path")" = "$1" ]; then printf '%s\n' "$path"; fi
}

# Title items are configurable (#26). A name may itself contain " | ".
# Match a run of whole items and use only the remaining ones as projects.
named() {
  [ "$title" != "${title##* | }" ] && [ -f "$root/session_index.jsonl" ] || return
  TITLE=$title awk '
    function candidates(id, name,    i, j, k, text, cut) {
      for (i = 1; i <= n; i++) {
        text = fields[i]
        for (j = i; j <= n; j++) {
          cut = text ~ /\.\.\.$/ ? substr(text, 1, length(text) - 3) : ""
          if (text == name || cut != "" && index(name, cut) == 1) {
            printf "%s", id
            for (k = 1; k <= n; k++) if (k < i || k > j) printf "\t%s", fields[k]
            print ""
          }
          if (index(name, text " | ") != 1) break
          text = text " | " fields[j + 1]
        }
      }
    }
    match($0, /"id":"[0-9A-Za-z-]+"/) {
      id = substr($0, RSTART + 6, RLENGTH - 7)
      if (!match($0, /"thread_name":"([^"\\]|\\.)*"/)) next
      name = substr($0, RSTART + 15, RLENGTH - 16)
      gsub(/\\[nrt]/, " ", name); gsub(/\\"/, "\"", name); gsub(/\\\\/, "\\", name)
      gsub(/ +/, " ", name); sub(/^ /, "", name); sub(/ $/, "", name)
      names[id] = name # a renamed session is there twice, and the last one counts
    }
    END {
      n = split(ENVIRON["TITLE"], fields, / \| /)
      for (id in names) candidates(id, names[id])
    }
  ' "$root/session_index.jsonl" | while IFS="$tab" read -r id projects; do
    [ -n "$projects" ] || continue
    rollouts "$id" | while read -r f; do
      if fits_project "$(cwd_of "$f")" "$projects"; then echo "$id"; break; fi
    done
  done | sort -u
}

# A project may be above the working folder. Split only at tabs and keep
# glob characters in project names literal.
fits_project() (
  IFS=$tab
  set -f
  for folder in $2; do
    case $folder in
      *...) case $1/ in */"${folder%...}"*) return 0 ;; esac ;;
      *) case $1/ in */"$folder"/*) return 0 ;; esac ;;
    esac
  done
  return 1
)

# The sessions that some processes have open, without those of subagents.
sessions_in() {
  open_in "$1" '.*\/rollout-[^/]*\.jsonl' | while read -r f; do
    case $(head_of "$f") in *'"source":{"subagent"'*) ;; *) thread_id "$f" ;; esac
  done | sort -u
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
  told=$(printf '%s\n' "$found" | while read -r id; do
    for p in $own; do
      printf '%s\n' "$list" | awk -v p="$p" '$1 == p' | grep -qF -e " resume $id" && echo "$id" && break
    done
  done)
  if one "$told"; then echo "$told"; return; fi
  pids=$(printf '%s\n' "$list" | awk '/(^|[\/ ])codex( |$)/ { print $1 }')
  open=$(sessions_in "$pids" | grep -xF -e "$found")
  if one "$open"; then echo "$open"; fi
}

# Older versions wrote user_message and agent_message.
prompt='"(item":\{"type":"UserMessage|payload":\{"type":"user_message)"'
spoke='"(item":\{"type":"AgentMessage|payload":\{"type":"agent_message)"'
ended='"payload":\{"type":"(task_complete|turn_aborted)"'
events='"(item":\{"type":"(UserMessage|AgentMessage)|event_msg","payload":\{"type":"(user_message|agent_message|task_complete|turn_aborted))"'

messages() {
  added "$events" "$prompt" "${1-}" || return 1
  question=$(last "$prompt")
  answer=$(last "$spoke|\"last_agent_message\":\"")
  say prompt "$question"
  say said "$answer"
  say acted "$(last "$spoke|$ended" | sed -n 's/^{"timestamp":"\([0-9T:.Z-]*\)".*/\1/p')"
}

# codex.lua requests only the bytes retained from this exact predecessor.
if [ "$1" = prefix ]; then
  pid=$2 root=$3 id=$4 previous=$5 end=$6
  [ "$previous" = "$id" ] || previous=${id}_$previous
  set -- "$root"/sessions/*/*/*/rollout-*-"$previous".jsonl
  [ "$#" = 1 ] && [ -f "$1" ] || exit 0
  file=$1 seen=
  messages "$end" || exit 0
  say meta "$(head -n 1 "$file")"
  exit 0
fi

processes
homes=$({
  echo "${CODEX_HOME:-$HOME/.codex}"
  for arg; do pid=${arg%%"$tab"*}; home_in "$(codex_process)"; done
} | while read -r home; do if [ -d "$home" ]; then (cd "$home" && pwd -P); fi; done | sort -u)

for arg; do
  fields "$arg"
  root=$(home_of)
  [ -n "$root" ] || continue
  id=
  if [ "$look" != 1 ] && [ -f "$known" ]; then
    id=$(thread_id "$known")
    [ -n "$(current "$id")" ] || id= # it may be from another home
  fi
  [ -n "$id" ] || id=$(find_session)
  [ -n "$id" ] || continue
  file=$(current "$id")
  [ -f "$file" ] || continue
  [ "$file" = "$known" ] || seen=
  dir=$(cwd_of "$file")
  [ -n "$dir" ] || continue # not a format this knows
  say file "$file"
  say session "$id"
  place "$dir"
  messages || continue
  if [ -z "$seen" ] && { [ -z "$question" ] || [ -z "$answer" ]; }; then
    case $file in
      *-"$id"_*.jsonl)
        rollout=${file%.jsonl}
        say history "$root$tab$id$tab${rollout##*_}$tab$(head -n 1 "$file")"
        ;;
    esac
  fi
  say size "$size"
done
exit 0
