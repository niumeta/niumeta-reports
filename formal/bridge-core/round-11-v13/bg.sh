#!/bin/bash
# usage: bg.sh   start q.sh detached, record its pid in .pids (the only pids this round ever signals, besides runs/*/jvm.pid)
HERE="$(cd "$(dirname "$0")" && pwd)"; cd "$HERE"
nohup setsid ./q.sh > q.out 2>&1 &
echo "$! q.sh $(date +%F_%T)" >> .pids; echo $!
