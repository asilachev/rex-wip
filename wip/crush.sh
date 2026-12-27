#!/bin/sh
# Prints what Crush recorded about running sessions. common.sh goes in front of it.
# shellcheck disable=SC2154,SC2034,SC2012 # fields sets them, and common.sh reads them

# Crush keeps the sessions of a folder in one database, which it has open. It reports to Rex the
# moment it starts or ends its work, and that's when it writes a message too. So it's the session
# with a message from that very second. An idle Crush has just started, left its session
# or been interrupted, and Rex can't tell which. FILE is DATABASE#SESSION.
find_session() {
  [ "$state" != idle ] && [ -n "$time" ] || return
  if [ "$look" = 1 ] || [ -z "$known" ]; then
    processes
    base=$(open_in "$(own)" '.*\/crush\.db')
  fi
  one "$base" || return
  at=$(echo "$time" | epoch)
  fits=$(query "$base" "select distinct m.session_id from messages m join sessions s on s.id = m.session_id
    where s.parent_session_id is null and ($at between m.created_at - 1 and m.created_at + 1
      or $at between m.updated_at - 1 and m.updated_at + 1 or $at between m.finished_at - 1 and m.finished_at + 1)")
  if one "$fits"; then echo "$base#$fits"; return; fi
  # It goes on after a permission without a new message. A new session would have one.
  if [ -z "$fits" ] || printf '%s\n' "$fits" | grep -qxF -e "${known##*#}"; then echo "$known"; fi
}

said_in() {
  query "$base" "select json_object('timestamp', strftime('%Y-%m-%dT%H:%M:%SZ', $2, 'unixepoch'), 'text', words) from (
    select created_at, updated_at, finished_at, (select group_concat(json_extract(value, '\$.data.text'), char(10))
      from json_each(parts) where json_extract(value, '\$.type') = 'text') words
    from messages where session_id = $id and role = '$1' order by created_at desc, rowid desc limit 50)
    where trim(words) <> '' limit 1"
}

for arg; do
  fields "$arg"
  place "$cwd"
  file=$known
  if [ "$look" = 1 ] || [ -z "$file" ]; then file=$(find_session); fi
  [ -n "$file" ] || continue
  base=${file%#*}
  [ "$(query "$base" 'select 1')" = 1 ] || continue # what was read before may be old by now
  say file "$file"
  say session "${file##*#}"
  id=$(quoted "${file##*#}")
  say prompt "$(said_in user created_at)"
  say said "$(said_in assistant 'coalesce(finished_at, updated_at)')"
  say acted "$(query "$base" "select strftime('%Y-%m-%dT%H:%M:%SZ', max(updated_at), 'unixepoch') from messages
    where session_id = $id and role = 'assistant'")"
done
exit 0
