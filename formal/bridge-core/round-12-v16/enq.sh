#!/bin/bash
# usage: enq.sh <lists/NAME.sh> [queue name]   copy a list into the queue (atomic: write a temp name, then mv)
HERE="$(cd "$(dirname "$0")" && pwd)"; cd "$HERE"; b="${2:-$(basename "$1")}"
cp "$1" "queue/.tmp.$b"; mv "queue/.tmp.$b" "queue/$b"; echo "queued $b"
