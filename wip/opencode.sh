#!/bin/sh
# Prints what OpenCode recorded about running sessions. common.sh goes in front of it.
# shellcheck disable=SC2154,SC2034,SC2012 # fields sets them, and common.sh reads them
base=${XDG_DATA_HOME:-$HOME/.local/share}/opencode/opencode.db

# OpenCode titles the terminal "OC | NAME", with "…" where it cuts the name. It's the only session
# of that name in its folder.
find_session() {
  case $title in 'OC | '*) name=${title#OC | } ;; *) return ;; esac
  case $name in
    *…) name=${name%…}; fits="substr(title, 1, length($(quoted "$name"))) = $(quoted "$name")" ;;
    *) fits="title = $(quoted "$name")" ;;
  esac
  found=$(query "$base" "select id from session where parent_id is null and time_archived is null
    and directory = $(quoted "$cwd") and $fits")
  if one "$found"; then echo "$found"; fi
}

said_in() {
  query "$base" "select json_object('timestamp', strftime('%Y-%m-%dT%H:%M:%SZ', time_created / 1000, 'unixepoch'),
    'text', words) from (select m.time_created, (select group_concat(json_extract(p.data, '\$.text'), char(10)) from part p
      where p.message_id = m.id and json_extract(p.data, '\$.type') = 'text'
        and coalesce(json_extract(p.data, '\$.synthetic'), 0) = 0) words
    from message m where m.session_id = $id and json_extract(m.data, '\$.role') = '$1'
    order by m.time_created desc, m.id desc limit 50) where trim(words) <> '' limit 1"
}

# done when the last message is a finished answer. working while the model writes, if this process
# asked it. Nothing while a tool runs: it may as well be waiting for your permission.
state_of() {
  query "$base" "select case
      when json_extract(data, '\$.role') = 'assistant' and (json_extract(data, '\$.finish') not in ('tool-calls', 'unknown')
        or json_extract(data, '\$.error') is not null) then 'done'
      when time_created / 1000 < $(started) then ''
      when json_extract(data, '\$.time.completed') is not null then ''
      when exists (select 1 from part p where p.message_id = message.id and json_extract(p.data, '\$.type') = 'tool'
        and json_extract(p.data, '\$.state.status') in ('pending', 'running')) then ''
      else 'working' end
    from message where session_id = $id order by time_created desc, id desc limit 1"
}

for arg; do
  fields "$arg"
  place "$cwd"
  session=$(find_session)
  [ -n "$session" ] || continue
  say file "$session"
  say session "$session"
  id=$(quoted "$session")
  say prompt "$(said_in user)"
  say said "$(said_in assistant)"
  say state "$(state_of)"
  say acted "$(query "$base" "select strftime('%Y-%m-%dT%H:%M:%SZ', max(coalesce(json_extract(data, '\$.time.completed'),
    time_created)) / 1000, 'unixepoch') from message where session_id = $id and json_extract(data, '\$.role') = 'assistant'")"
done
exit 0
