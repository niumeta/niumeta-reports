#!/bin/bash
# C.3 #10 (CoreV7Pv), #11 / #12 (CoreV7Ev), #14 (CoreV7Pool), #15 (CoreV7Xs): small dedicated models
cd "$(dirname "$0")/.."; export FORCE=1 TMO=600
E() { # E <name> <invs> Kind Field Accept ExoScope Forced Censor HaltBud UG UE ConflictTtl BuyOld
  ./gen7.sh CoreV7Ev "$1" "TypeOK,$2" "" "Kind = \"$3\"" "Field = \"$4\"" "Accept = \"$5\"" "ExoScope = \"$6\"" "Forced = $7" "Censor = $8" "HaltBud = $9" "UG = ${10}" "UE = ${11}" "ConflictTtl = ${12}" "BuyOld = ${13}"; }
EI=InvExonerate,InvGuardianLocked,InvAdmitInLock,InvEvNotRunOut,InvConflictHorizon
# negative controls
E E7n_exo_c_only InvExonerate honest xb or c TRUE TRUE 0 43 35 TRUE FALSE
E E7n_guardian32 InvGuardianLocked honest c or both TRUE TRUE 0 32 35 TRUE FALSE
E E7n_notforced InvExonerate honest c or both FALSE TRUE 0 43 35 TRUE FALSE
E E7n_and_halt3 InvEvNotRunOut liar c and both TRUE TRUE 3 43 35 TRUE FALSE
E E7n_conflict_nottl InvConflictHorizon liar c or both TRUE FALSE 0 43 35 FALSE TRUE
E E7p_slash ProbeNoSlash liar c or both TRUE TRUE 0 43 35 TRUE FALSE
E E7p_exo ProbeNoExo honest xb or both TRUE TRUE 0 43 35 TRUE FALSE
# v7
for f in c xb; do for hb in 0 3 9; do
  E E7_honest_${f}_halt$hb $EI honest $f or both TRUE TRUE $hb 43 35 TRUE TRUE
done; done
E E7_liar_halt0 $EI liar c or both TRUE TRUE 0 43 35 TRUE TRUE
E E7_liar_halt3 $EI liar c or both TRUE TRUE 3 43 35 TRUE TRUE
E E7_liar_halt9 $EI liar c or both TRUE TRUE 9 43 35 TRUE TRUE
P() { ./gen7.sh CoreV7Pool "$1" "TypeOK,InvPoolNoEvict,TrackAge" "" "GRACE = $2" "Forced = $3" "FreshMode = \"$4\"" "ATTF = $5"; }
P P7n_consume 14 TRUE consume 1
P P7n_consume6 14 TRUE consume 6
P P7n_grace1_noforce 1 FALSE enqueue 1
P P7n_grace14_noforce 14 FALSE enqueue 1
P P7n_grace6 6 TRUE enqueue 1
P P7_v7 14 TRUE enqueue 1
P P7_grace7 7 TRUE enqueue 1
X() { ./gen7.sh CoreV7Xs "$1" "$2" "" "Couple = \"$3\"" "IntoClosed = $4" "Xfer = $5" "StallFrom = 2" "DMAX = 12"; }
X X7n_global InvXsCouple global FALSE TRUE
X X7n_intoclosed InvNoIntoClosed direct TRUE TRUE
X X7_direct InvXsCouple,InvNoIntoClosed direct FALSE TRUE
X X7_direct_noxfer InvXsCouple,InvNoIntoClosed,ObsSNotStalled direct FALSE FALSE
X X7o_direct_xfer_stall ObsSNotStalled direct FALSE TRUE
PV='{"pv0", "pv1", "pv2", "pv3", "sealed_out_cum", "pv4", "pv5", "pv6", "pv7", "pv8", "pv9", "pv10", "nF_flags_formed", "pv11", "latches", "tail_root", "close_bits", "extra"}'
RE='{"pv1", "pv2", "pv3", "sealed_out_cum", "pv4", "pv5", "pv6", "pv7", "pv8", "pv9", "pv10", "nF_flags_formed", "pv11", "latches"}'
SG='{"pv0", "pv1", "pv2", "pv3", "sealed_out_cum", "pv4", "pv5", "pv6", "pv7", "pv8", "pv9", "pv10", "nF_flags_formed", "pv11", "latches"}'
RR='{"tail_root", "close_bits"}'
./gen7.sh CoreV7Pv V7n_totals_only InvPvBound "" "Fields = $PV" 'Signed = {"pv3"}' "ReadEnable = $RE" "ReadRestrict = $RR"
REX='{"pv1", "pv2", "pv3", "sealed_out_cum", "pv4", "pv5", "pv6", "pv7", "pv8", "pv9", "pv10", "nF_flags_formed", "pv11", "latches", "extra"}'
SG6='{"pv0", "pv1", "pv2", "pv3", "pv4", "pv5", "pv6", "pv7", "pv8", "pv9", "pv10", "pv11"}'
./gen7.sh CoreV7Pv V7n_read_nonpv InvPvBound "" "Fields = $PV" "Signed = $SG" "ReadEnable = $REX" "ReadRestrict = $RR"
./gen7.sh CoreV7Pv V7n_v6pv_newfields InvPvBound "" "Fields = $PV" "Signed = $SG6" "ReadEnable = $RE" "ReadRestrict = $RR"
./gen7.sh CoreV7Pv V7_pv InvPvBound,InvReadInPv "" "Fields = $PV" "Signed = $SG" "ReadEnable = $RE" "ReadRestrict = $RR"
echo "$(date +%H:%M:%S) NOTE lists/08_c3.sh finished" >> results.log
