#!/bin/bash
# re-issue of lists/06_boot.sh (stopped by PID): CoreV7Quota rescaled to 1 M USDC units, smaller n sets
# C.7 #32 #33 #34 #40 #44 (CoreV7Quota), #35 and C.3 #19 (CoreV7Vault), #42 #43 #45 (CoreV7Cold)
cd "$(dirname "$0")/.."; export FORCE=1 TMO=600
Q() { # Q <name> <invs> [Key=Value ...]
  local name="$1" invs="$2"; shift 2
  declare -A P=( [NH]=3 [NSet]='{4, 20, 232}' [QMode]='"min"' [FloorAlways]=FALSE [DMode]='"max"' [PayMode]='"min"' [CapG]=TRUE [Breach]=FALSE [DepAfter]=FALSE [Honest]=TRUE )
  for kv in "$@"; do k="${kv%%=*}"; v="${kv#*=}"; case "$k" in QMode|DMode|PayMode) v="\"$v\"";; esac; P[$k]="$v"; done
  args=(); for k in NH NSet QMode FloorAlways DMode PayMode CapG Breach DepAfter Honest; do args+=("$k = ${P[$k]}"); done
  ./gen7.sh CoreV7Quota "$name" "TypeOK,$invs" "" "${args[@]}"; }
QALL=InvBootDepositCap,InvBootOutflowRate,InvBootPerCkpt,InvDrainCapacity,InvNHatSmoothing
# negative controls
Q Q7n_ncur InvBootDepositCap QMode=cur
Q Q7n_nmax InvNHatSmoothing QMode=max
Q Q7n_flooralways InvNHatSmoothing FloorAlways=TRUE
Q Q7n_flooralways_dep InvBootDepositCap FloorAlways=TRUE
Q Q7n_dq InvDrainCapacity DMode=q
Q Q7n_paymax InvBootOutflowRate PayMode=max
Q Q7n_nog InvBootPerCkpt CapG=FALSE Breach=TRUE 'NSet={20}' Honest=FALSE
# v7
Q Q7_base $QALL
Q Q7_nh7 $QALL NH=7 'NSet={9, 100}' Honest=FALSE
Q Q7_n4 $QALL 'NSet={4, 9, 20, 47}' NH=2
Q Q7_breach $QALL,InvLossBound Breach=TRUE 'NSet={20}' Honest=FALSE
Q Q7_breach_dep $QALL Breach=TRUE DepAfter=TRUE 'NSet={20}' Honest=FALSE
Q Q7o_breach_dep_loss InvLossBound Breach=TRUE DepAfter=TRUE 'NSet={20}' Honest=FALSE
Q Q7p_breach_loss ProbeNoLoss Breach=TRUE 'NSet={20}' Honest=FALSE
V() { # V <name> <invs> <props> ExitRule CapRule RampRule RegLie [NeverOpen]
  ./gen7.sh CoreV7Vault "$1" "TypeOK,$2" "$3" "ExitRule = \"$4\"" "CapRule = \"$5\"" "RampRule = \"$6\"" "RegLie = $7" "KOPEN = 3" "NeverOpen = ${8:-FALSE}"; }
VALL=InvNoPreOpenExit,InvVaultCeiling,InvRampFromDeposit,InvExitEnabled,InvDepositNeedsOpen
V U7n_v6exit InvNoPreOpenExit "" v6 v7 v7 FALSE
V U7n_v6exit_neveropen_35 ProbeNoExitBefore35 "" v6 v7 v7 FALSE TRUE
V U7n_v6exit_neveropen_49 ProbeNoExitBefore49 "" v6 v7 v7 FALSE TRUE
V U7n_preonly InvNoPreOpenExit "" pre v7 v7 FALSE
V U7n_v6cap InvVaultCeiling "" v7 v6 v7 FALSE
V U7n_v6ramp InvRampFromDeposit "" v7 v7 v6 FALSE
V U7o_reglie InvVaultCeiling "" v7 v7 v7 TRUE
V U7p_exit ProbeNoExit "" v7 v7 v7 FALSE
V U7p_lift ProbeNoLift "" v7 v7 v7 FALSE
V U7_base $VALL BootLatched v7 v7 v7 FALSE
V U7_neveropen $VALL,ProbeNoExit BootLatched v7 v7 v7 FALSE TRUE
CINV=InvColdLiveness,InvColdSafety,InvThirty,InvFoundationNeutral,InvFlags
./gen7.sh CoreV7Cold C7n_draft InvColdLiveness "" "NMIN = 4" "NMAX = 40" 'TMode = "draft"'
./gen7.sh CoreV7Cold C7n_draft_thirty InvThirty "" "NMIN = 20" "NMAX = 20" 'TMode = "draft"'
./gen7.sh CoreV7Cold C7n_half InvColdSafety "" "NMIN = 4" "NMAX = 40" 'TMode = "half"'
./gen7.sh CoreV7Cold C7n_fsign InvFoundationNeutral "" "NMIN = 4" "NMAX = 40" 'TMode = "fsign"'
./gen7.sh CoreV7Cold C7_star $CINV "" "NMIN = 4" "NMAX = 40" 'TMode = "star"'
./gen7.sh CoreV7Cold C7_star97 $CINV "" "NMIN = 41" "NMAX = 97" 'TMode = "star"'
echo "$(date +%H:%M:%S) NOTE lists/06b_boot.sh finished" >> results.log
