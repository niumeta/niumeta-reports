#!/bin/bash
# usage: capre.sh <limit seconds> <regex> <reason>   (as capcur.sh, the run is selected by a regular expression)
# If the JVM running now belongs to one of the named runs: wait (tail --pid, at most 165 s) and, once it has run for
# <limit> seconds, stop it by PID and write a NOTE (its result line then reads "NOT FINISHED": bounded, stopped by hand).
HERE="$(cd "$(dirname "$0")" && pwd)"; lim="$1"; re="$2"; why="${3:-queue time}"
read -r pid et cfg <<<"$(ps -eo pid,etimes,args | awk '/java .*tlc2.TLC/ && !/awk/ && !/timeout/ {for(i=1;i<=NF;i++) if($i=="-config") c=$(i+1); print $1, $2, c; exit}')"
[ -z "${pid:-}" ] && { date +%H:%M:%S; echo idle; exit 0; }
run="${cfg#MC_}"; run="${run%.cfg}"; hit=0; [[ "$run" =~ $re ]] && hit=1
if [ $hit = 1 ]; then
  left=$(( lim - et )); [ $left -gt 165 ] && left=165
  [ $left -gt 0 ] && timeout "$left" tail --pid="$pid" -f /dev/null
  et2=$(ps -o etimes= -p "$pid" 2>/dev/null | tr -d ' ')
  if [ -n "$et2" ] && [ "$et2" -ge "$lim" ]; then kill "$pid"; echo "$(date +%H:%M:%S) NOTE $run stopped by PID after ${et2}s ($why; its result line is a bounded result, not a timeout)" >> "$HERE/results.log"; echo "stopped $run"; fi
else
  timeout 165 tail --pid="$pid" -f /dev/null
fi
date +%H:%M:%S; echo "cur=$run"; grep -c . "$HERE/results.log"
