#!/bin/bash
# usage: waitq.sh <seconds>   block (tail --pid, no polling loop) until the JVM that is running now exits or <seconds> pass;
# prints the time and the last result line
HERE="$(cd "$(dirname "$0")" && pwd)"
p=$(ps -eo pid,args | awk '/java .*tlc2.TLC/ && !/awk/ && !/timeout/ {print $1; exit}')
[ -n "$p" ] && timeout "${1:-170}" tail --pid="$p" -f /dev/null
date +%H:%M:%S; tail -1 "$HERE/results.log" | cut -c1-118
