#!/bin/bash
# usage: waitl.sh <list name fragment> [seconds]   block (tail --pid) until that runlist.sh exits or the time is up
HERE="$(cd "$(dirname "$0")" && pwd)"
p=$(ps -eo pid,args | awk -v l="$1" '$0 ~ "runlist.sh lists/"l && !/awk/ {print $1; exit}')
[ -n "$p" ] && timeout "${2:-170}" tail --pid="$p" -f /dev/null
date +%H:%M:%S; grep -c . "$HERE/results.log"
