#!/bin/bash
# CoreV7Quota with n-hat over 2 sets (9 combinations of n): sized to be exhausted inside the cap (the NH = 3 runs of
# lists/06b_boot.sh generate ~4.8 M states / min at ~45 k distinct / min)
cd "$(dirname "$0")/.."; export FORCE=1 TMO=600
Q() { local name="$1" invs="$2"; shift 2
  declare -A P=( [NH]=2 [NSet]='{4, 20, 232}' [QMode]='"min"' [FloorAlways]=FALSE [DMode]='"max"' [PayMode]='"min"' [CapG]=TRUE [Breach]=FALSE [DepAfter]=FALSE [Honest]=TRUE )
  for kv in "$@"; do k="${kv%%=*}"; v="${kv#*=}"; case "$k" in QMode|DMode|PayMode) v="\"$v\"";; esac; P[$k]="$v"; done
  args=(); for k in NH NSet QMode FloorAlways DMode PayMode CapG Breach DepAfter Honest; do args+=("$k = ${P[$k]}"); done
  ./gen7.sh CoreV7Quota "$name" "TypeOK,$invs" "" "${args[@]}"; }
QALL=InvBootDepositCap,InvBootOutflowRate,InvBootPerCkpt,InvDrainCapacity,InvNHatSmoothing
Q Q7_base_nh2 $QALL
Q Q7n_flooralways_dep_nh2 InvBootDepositCap FloorAlways=TRUE
echo "$(date +%H:%M:%S) NOTE lists/16_quota_small.sh finished" >> results.log
