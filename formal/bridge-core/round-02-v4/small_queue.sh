#!/bin/bash
# runs the given command lines strictly one after another (one small JVM at a time)
HERE="$(cd "$(dirname "$0")" && pwd)"; cd "$HERE"; export XMX=1500m
while IFS= read -r line; do [ -z "$line" ] && continue; case "$line" in \#*) continue;; esac; eval "$line"; done < "$1"
echo "SMALLQ DONE $1 $(date +%H:%M:%S)" >> "$HERE/smallq.log"
