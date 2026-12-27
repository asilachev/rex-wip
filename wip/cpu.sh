#!/bin/sh
# Prints how busy this machine is: "at NOW" in seconds, then "all BUSY TOTAL" so far,
# or "all PERCENT" on a Mac.
LC_ALL=C; export LC_ALL
if [ -r /proc/stat ]; then
  awk '{ print "at", $1 }' /proc/uptime
  awk 'NR == 1 { for (i = 2; i <= 9; i++) all += $i; print "all", all - $5 - $6, all }' /proc/stat
else
  echo "at $(date +%s)"
  /bin/ps -axo %cpu= | awk -v cores="$(sysctl -n hw.ncpu)" '{ load += $1 } END { print "all", load / cores }'
fi
