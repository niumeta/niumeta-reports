#!/bin/bash
# usage: runlist.sh <list script>    one list at a time (flock .qlock), so the whole round is ONE serial queue
HERE="$(cd "$(dirname "$0")" && pwd)"
exec 7>"$HERE/.qlock"; flock 7
"$1" > "${1%.sh}.out" 2>&1
