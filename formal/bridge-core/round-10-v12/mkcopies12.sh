#!/bin/bash
# one-off (kept for the record): modules that are the round-9 module under a round-10 name (no rule change)
cd "$(dirname "$0")"
sed 's/MODULE CoreV11VetoCap -/MODULE CoreV12VetoCap -/' ../v11/CoreV11VetoCap.tla > CoreV12VetoCap.tla
grep -c "MODULE CoreV12VetoCap" CoreV12VetoCap.tla
