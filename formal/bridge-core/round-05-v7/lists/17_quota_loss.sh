#!/bin/bash
# L-4: cumulative forged payout against the quota itself (breach at a full vault, deposits go on / stop)
cd "$(dirname "$0")/.."; export FORCE=1 TMO=300
Q() { local name="$1" invs="$2"; shift 2
  declare -A P=( [NH]=2 [NSet]='{20}' [QMode]='"min"' [FloorAlways]=FALSE [DMode]='"max"' [PayMode]='"min"' [CapG]=TRUE [Breach]=TRUE [DepAfter]=FALSE [Honest]=FALSE )
  for kv in "$@"; do k="${kv%%=*}"; v="${kv#*=}"; P[$k]="$v"; done
  args=(); for k in NH NSet QMode FloorAlways DMode PayMode CapG Breach DepAfter Honest; do args+=("$k = ${P[$k]}"); done
  ./gen7.sh CoreV7Quota "$name" "TypeOK,$invs" "" "${args[@]}"; }
Q Q7o_breach_dep_lossq InvLossQuota DepAfter=TRUE
Q Q7_breach_nodep_lossq InvLossQuota,InvLossBound,InvBootPerCkpt,InvBootOutflowRate DepAfter=FALSE
echo "$(date +%H:%M:%S) NOTE lists/17_quota_loss.sh finished" >> results.log
