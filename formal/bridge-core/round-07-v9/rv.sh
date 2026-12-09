#!/bin/bash
# usage: rv.sh <from line> [wait seconds]  -- optionally block (tail --pid) on the master queue, then print results.log compactly
cd "$(dirname "$0")"
if [ -n "${2:-}" ]; then p=$(ps -eo pid,args | awk '$2 == "/bin/bash" && $3 == "./runlist.sh" && /10_master/ {print $1; exit}'); [ -n "$p" ] && timeout "$2" tail --pid="$p" -f /dev/null; fi
date +%H:%M:%S
tail -n +"$1" results.log | awk -F'|' '/ NOTE /{print substr($0,1,120); next} {print $1 "|" $2 "|" $3 "|" $4 "|" $6}' | sed 's/states generated, //; s/ distinct states found, /d /; s/ states left on queue[^|]*//; s/Model checking completed. No error has been found./OK/; s/Error: Invariant /VIOL /; s/Error: Action property /VIOL /; s/ is violated[^|]*//; s/GEN CoreV9D1Auth //; s/GEN //; s/NOT FINISHED (timeout): bounded result only/BOUNDED/; s/exit=[0-9]* //' | cut -c1-140
