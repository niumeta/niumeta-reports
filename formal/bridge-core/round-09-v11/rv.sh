#!/bin/bash
# usage: rv.sh <from line>   print results.log compactly from that line on
cd "$(dirname "$0")"
tail -n +"$1" results.log | awk -F'|' '/ NOTE /{print substr($0,1,160); next} {print $1 "|" $2 "|" $3 "|" $4 "|" $6}' | sed 's/states generated, //; s/ distinct states found, /d /; s/ states left on queue[^|]*//; s/Model checking completed. No error has been found./OK/; s/Error: Invariant /VIOL /; s/Error: Action property /VIOL /; s/ is violated[^|]*//; s/GEN //; s/NOT FINISHED (timeout): bounded result only/BOUNDED/; s/exit=[0-9]* //; s/CoreV11D1Auth/D1B/; s/CoreV10D1Auth/D1A/' | cut -c10-170
