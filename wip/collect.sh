#!/bin/sh
# Prints what Claude Code recorded about running sessions, one "PID<TAB>KIND<TAB>VALUE" per line.
# Arguments are PID:SIZE. A transcript still SIZE bytes long is skipped, since nothing changed.
LC_ALL=C; export LC_ALL
root=${CLAUDE_CONFIG_DIR:-$HOME/.claude}
for arg; do
  pid=${arg%%:*}; seen=${arg#*:}
  meta=$root/sessions/$pid.json
  [ -f "$meta" ] || continue
  printf '%s\tsession\t' "$pid"; tr -d '\n' <"$meta"; echo
  dir=$(tr -d '\n' <"$meta" | sed -n 's/.*"cwd" *: *"\([^"\\]*\)".*/\1/p')
  printf '%s\tbranch\t%s\n' "$pid" "$([ -n "$dir" ] && GIT_OPTIONAL_LOCKS=0 git -C "$dir" symbolic-ref --short -q HEAD 2>/dev/null)"
  id=$(tr -d '\n' <"$meta" | sed -n 's/.*"sessionId" *: *"\([0-9A-Za-z-]*\)".*/\1/p')
  [ -n "$id" ] || continue
  for file in "$root"/projects/*/"$id.jsonl"; do
    [ -f "$file" ] || continue
    size=$(wc -c <"$file" | tr -d ' ')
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
    acted=$(printf '%s\n' "$replies" | tail -n 1 | grep -o '"timestamp":"[0-9T:.Z-]*"' |
      tail -n 1 | cut -d '"' -f 4)
    said=$(printf '%s\n' "$replies" | grep -F '"type":"text"' | tail -n 1)
    [ -n "$said" ] && printf '%s\tsaid\t%s\n' "$pid" "$said"
    [ -n "$acted" ] && printf '%s\tacted\t%s\n' "$pid" "$acted"
    [ -n "$recap" ] && printf '%s\trecap\t%s\n' "$pid" "$recap"
    [ -n "$prompt" ] && printf '%s\tprompt\t%s\n' "$pid" "$prompt"
    printf '%s\tsize\t%s\n' "$pid" "$size"
    break
  done
done
exit 0
