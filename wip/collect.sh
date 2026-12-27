#!/bin/sh
# Prints what Claude Code recorded about running sessions, one "PID<TAB>KIND<TAB>VALUE" per line.
# Arguments are PID:SIZE:FOLDER, as printed the last time. A transcript still SIZE bytes long is
# skipped, since nothing changed, and the agent is still in FOLDER.
LC_ALL=C; export LC_ALL
root=${CLAUDE_CONFIG_DIR:-$HOME/.claude}

# Prints the name of the folder an agent works in, and its git branch. $1 is where the session
# started, $2 where the agent is now. A git worktree goes by its repository's name, and so does
# another repository. A move within the folder's own repository changes nothing.
# It reads git's files itself, because starting git for every agent takes far longer.
place() {
  dir=$2 name=$1 branch='' git='' head=''
  [ -d "$dir" ] || dir=$1 # a worktree that's gone, for example
  if [ -d "$dir" ]; then
    top=$dir
    while [ "${top#/}" != "$top" ] && [ ! -e "$top/.git" ]; do top=${top%/*}; done
    [ -e "$top/.git" ] && git=$top/.git
    if [ -f "$git" ]; then # in a worktree or a submodule it's a file that names the real one
      read -r git <"$git"
      git=${git#gitdir: }
      case $git in /*) ;; *) git=$(cd "$top/$git" 2>/dev/null && pwd) ;; esac
    fi
    [ -f "$git/HEAD" ] && read -r head <"$git/HEAD"
    if [ -f "$git/commondir" ]; then # only a worktree added to a repository has this
      name=${git%/worktrees/*}
      case ${name##*/} in .*) name=${name%/*} ;; *) name=${name%.git} ;; esac
    elif [ -z "$head" ]; then
      name=$dir
    else
      case $1/ in "$top"/*) ;; *) name=$top ;; esac
    fi
    case $head in
      # What git leaves there when it stores branches its newer way.
      'ref: refs/heads/.invalid')
        branch=$(GIT_OPTIONAL_LOCKS=0 git -C "$dir" symbolic-ref --short -q HEAD 2>/dev/null)
        ;;
      'ref: refs/heads/'*) branch=${head#ref: refs/heads/} ;;
    esac
  fi
  name=${name%/}
  printf '%s\tfolder\t%s\n%s\tbranch\t%s\n' "$pid" "${name##*/}" "$pid" "$branch"
}

for arg; do
  pid=${arg%%:*}; seen=${arg#*:}; now=${seen#*:}; seen=${seen%%:*}
  meta=$root/sessions/$pid.json
  if [ ! -f "$meta" ]; then
    # Over SSH or in a container, an agent's files are there and not here.
    name=$(ps -o comm= -p "$pid" 2>/dev/null)
    case ${name##*/} in
      ssh | autossh | mosh* | et | docker* | podman* | kubectl | limactl | orb* | tmux* | screen | zellij)
        printf '%s\telsewhere\t%s\n' "$pid" "${name##*/}"
        ;;
    esac
    continue
  fi
  session=$(tr -d '\n' <"$meta")
  printf '%s\tsession\t%s\n' "$pid" "$session"
  start=$(printf '%s\n' "$session" | sed -n 's/.*"cwd" *: *"\([^"\\]*\)".*/\1/p')
  id=$(printf '%s\n' "$session" | sed -n 's/.*"sessionId" *: *"\([0-9A-Za-z-]*\)".*/\1/p')
  for file in "$root"/projects/*/"${id:-none}.jsonl"; do
    [ -f "$file" ] || continue
    size=$(($(wc -c <"$file")))
    [ "$size" = "$seen" ] && break
    # Read what was added since the last look. The first time, that's the last
    # 2 MB, and the whole transcript only if there's no recap in there.
    from=$((${seen:-0} + 1))
    [ -z "$seen" ] && [ "$size" -gt 2000000 ] && from=$((size - 2000000))
    [ "$from" -gt "$size" ] && from=1
    recap=$(tail -c "+$from" "$file" | grep -F '"subtype":"away_summary"' | tail -n 1)
    [ -z "$recap$seen" ] && [ "$from" -gt 1 ] &&
      recap=$(grep -F '"subtype":"away_summary"' "$file" | tail -n 1)
    prompt=$(tail -c "+$from" "$file" | grep -F '"type":"last-prompt"' | tail -n 1)
    replies=$(tail -c "+$from" "$file" | grep -F '"type":"assistant"')
    # Without any, the format may have changed, so make sure.
    [ -z "$replies$seen" ] && [ "$from" -gt 1 ] &&
      replies=$(grep -F '"type":"assistant"' "$file" | tail -n 1)
    acted=$(printf '%s\n' "$replies" | tail -n 1 | grep -o '"timestamp":"[0-9T:.Z-]*"' |
      tail -n 1 | cut -d '"' -f 4)
    said=$(printf '%s\n' "$replies" | grep -F '"type":"text"' | tail -n 1)
    # The line's own folder comes after its message, so the last one in it counts.
    moved=$(tail -c "+$from" "$file" | grep -F '"cwd":"' | tail -n 1 |
      sed -n 's/.*"cwd":"\([^"\\]*\)".*/\1/p')
    [ -n "$moved" ] && now=$moved
    [ -n "$said" ] && printf '%s\tsaid\t%s\n' "$pid" "$said"
    [ -n "$acted" ] && printf '%s\tacted\t%s\n' "$pid" "$acted"
    [ -n "$recap" ] && printf '%s\trecap\t%s\n' "$pid" "$recap"
    [ -n "$prompt" ] && printf '%s\tprompt\t%s\n' "$pid" "$prompt"
    printf '%s\tcwd\t%s\n' "$pid" "$now"
    printf '%s\tsize\t%s\n' "$pid" "$size"
    break
  done
  place "$start" "${now:-$start}"
done
exit 0
