#!/bin/bash
# usage: bg.sh <list script>   start runlist.sh detached, record its pid in .pids (the only pids this round ever signals)
HERE="$(cd "$(dirname "$0")" && pwd)"; cd "$HERE"
nohup setsid ./runlist.sh "$1" > /dev/null 2>&1 &
echo "$! $1 $(date +%F_%T)" >> .pids; echo $!
