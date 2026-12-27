# shellcheck shell=sh disable=SC2034,SC2154
# What the readers' scripts share: it goes in front of each of them. readers.lua says what the
# arguments and the printed lines are.
LC_ALL=C; export LC_ALL
PATH=$PATH:/usr/sbin:/sbin # a Mac's lsof
tab=$(printf '\t')

# Takes an argument apart.
fields() {
  rest=$1$tab
  for field in pid seen look known state time cwd title; do
    eval "$field=\${rest%%\"\$tab\"*}"
    rest=${rest#*"$tab"}
  done
}

say() { [ -z "$2" ] || printf '%s\t%s\t%s\n' "$pid" "$1" "$2"; }

one() { [ -n "$1" ] && [ "$(printf '%s\n' "$1" | wc -l)" -eq 1 ]; }

# The name and the branch of a folder. A git worktree goes by its repository's name, as in collect.sh.
place() {
  [ -n "$1" ] || return
  name=$1
  case $(git -C "$1" rev-parse --git-dir 2>/dev/null) in
    */worktrees/*)
      name=$(git -C "$1" rev-parse --git-common-dir)
      case ${name##*/} in .*) name=${name%/*} ;; *) name=${name%.git} ;; esac
      ;;
  esac
  name=${name%/}
  say folder "${name##*/}"
  printf '%s\tbranch\t%s\n' "$pid" "$(GIT_OPTIONAL_LOCKS=0 git -C "$1" symbolic-ref --short -q HEAD 2>/dev/null)"
}

# The agent's process and what it started, without the servers it shares with others: the process
# Rex knows may only be a wrapper. $list is what ps says.
processes() { list=$(ps -axo pid=,ppid=,args= 2>/dev/null); }
own() {
  printf '%s\n' "$list" | awk -v root="$pid" '
    { up[$1] = $2; if (/app-server/) shared[$1] = 1; ids[NR] = $1 }
    END { for (n = 1; n <= NR; n++) {
      for (p = ids[n]; p > 1 && p != root && !shared[p]; p = up[p]);
      if (p == root) print ids[n]
    } }'
}

# The files that some processes have open and whose path fits a sed pattern.
open_in() {
  [ -n "$1" ] || return
  if [ -d /proc/self/fd ]; then
    for p in $1; do ls -l "/proc/$p/fd" 2>/dev/null; done | sed -n "s/.* -> \\($2\\)\$/\\1/p"
  else
    lsof -a -w -p "$(echo "$1" | tr -s ' \n' ',')" -Fn 2>/dev/null | sed -n "s/^n\\($2\\)\$/\\1/p"
  fi | sort -u
}

# Puts the lines of $file that fit pattern $1 in $new, and how much is read in $size: only what was
# added since $seen. The first time that's the last 2 MB, and the whole only if no line in there
# fits $2, your prompt. One pattern, and no tail for the whole: a Mac's are slow with big files.
added() {
  size=$(wc -c <"$file" | tr -d ' ')
  [ "$size" = "$seen" ] && return 1
  from=$((${seen:-0} + 1))
  [ -z "$seen" ] && [ "$size" -gt 2000000 ] && from=$((size - 2000000))
  [ "$from" -gt "$size" ] && from=1
  # A line that's still being written waits for the next look.
  if [ -n "$(tail -c "+$size" "$file" | head -c 1)" ]; then
    size=$((size - $(tail -c "+$from" "$file" | head -c "$((size - from + 1))" | tail -n 1 | wc -c)))
    [ "$size" -ge "$from" ] || return 1
  fi
  new=$(part "$1")
  if [ -z "$seen" ] && [ "$from" -gt 1 ] && [ -z "$(last "$2")" ]; then from=1; new=$(part "$1"); fi
}
part() {
  if [ "$from" -gt 1 ]; then tail -c "+$from" "$file" | head -c "$((size - from + 1))"; else head -c "$size" "$file"; fi |
    grep -E -e "$1"
}
last() { printf '%s\n' "$new" | grep -E -e "$1" | tail -n 1; }
