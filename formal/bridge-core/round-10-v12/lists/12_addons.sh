#!/bin/bash
# add-ons (observations of this round)
cd "$(dirname "$0")/.."; export TMO=900
# a pending P-ii still executes after the deviating party has rotated BACK to a committed record by pure signature
# (D2 chain; epochs with snapshot >= 28 are honest)
PX='PNoExecCommitted == [][~(slot.kind = "dev" /\ slot'"'"'.kind = "none" /\ act0.f = 0 /\ act0'"'"' # act0)]_vars'
D2C='Role="D2" NVals={24} FN={24} SunH=999 SunE=999 V10=ALLP SmallCap=TRUE'
MCEXTRA="$PX" TEXT=1 ./d1z.sh D12o_3a_d2_exec_after_return TypeOK PNoExecCommitted $D2C CapTo=28 TMAX=70 DEVB=29
C="SunH=14 SunE=14 TMAX=70 Cap129=TRUE"
MCEXTRA="$PX" TEXT=1 ./d1z.sh D12o_3b_d1_exec_after_return TypeOK PNoExecCommitted $C 'FN={129}' V10=ALLP D2Closed=FALSE CapTo=28 DEVB=29
# C.1 #10 (a) pair: the round-9 result of D11_1_pgen_isolated (29 183 526) was produced by the module BEFORE its xblk
# correction (runs/D11_1_pgen_isolated/CoreV11D1Auth.tla differs from the final module); the final round-9 module again:
TMO=1800 ./rg12.sh D11_1_pgen_isolated D12v_1_pgen_isolated CoreV11D1Auth CoreV11D1Auth
# lists/03: two replays failed to parse (MCADD repeated PEp1 / PEp2, which the replayed MC module already defines)
M=CoreV12D1Auth; O=CoreV11D1Auth
./rg12.sh D11o_2b_ep_ns_lt_p2 D12n_2_ep_ns_lt_tight $M $O V12=ALL INV=TypeOK,PEp1
MCADD='PNpdX == npd <= TP + 1' ./rg12.sh D11o_2b_ep_ns_lt_p2 D12o_2_npd_ns_lt $M $O V12=ALL INV=TypeOK,PNpdX
# R11-L8 exactly: without the authGen conjunct a FORGED small act[0] is "held" (the run of lists/04 stops at the first
# "held and dead" state, which already occurs with committed records only)
L8="SunH=14 SunE=14 TMAX=84 Cap129=TRUE FN={10} V10=ALL"
MCEXTRA='PHeldCommitted == PiiiHeld => act0.f = 0' TEXT=1 ./d1z.sh D12n_4b_noauth_forged_held TypeOK,PHeldCommitted "" $L8 'Mode={"d2_final", "h12_noauth"}'
MCEXTRA='PHeldCommitted == PiiiHeld => act0.f = 0' TEXT=1 ./d1z.sh D12_4b_forged_never_held TypeOK,PHeldCommitted "" $L8
# lists/06: D12_8_pii_then_piii carried InvBrakeGapBounded without PiUrg (nobody has to propose the P-i there) and stopped at
# it; the merged configuration again with the properties of the appendix that do not need PiUrg, and once with PiUrg and
# the candidate NoDispPi for the gap
P8="SunH=14 SunE=14 TMAX=77 Cap129=TRUE V10=ALLP DEVB=29"
TMO=1800 TEXT=1 ./d1z.sh D12_8b_pii_then_piii TypeOK,InvDeadClearSafe,InvNoResurrect,InvNoAdvClear,InvDevReach,InvNoFalseDev,InvHeldWitness12,InvRecoverReachHeld12,TrackDev "" $P8 'FN={10, 129}'
TMO=1800 TEXT=1 ./d1z.sh D12c_8_pii_then_piii_gap TypeOK,InvBrakeGapBounded,InvDevReach,InvHeldWitness12,TrackBrakeGap "" $P8 'FN={10, 129}' PiUrg=TRUE NoDispPi=TRUE
# the no-age negative at a second horizon (the gap grows with the horizon)
TEXT=1 ./d1z.sh D12o_4a_noage_gap_t120 TypeOK,TrackBrakeGap "" SunH=14 SunE=14 TMAX=120 V10=ALL PiUrg=TRUE 'Mode={"d2_final", "h12_noage"}'
# C.1 #6: at the boundary cases lists/09 stops at InvI79 (reached first); I-15 itself (the hot vault is installed):
XDs='XD={13, 14, 15, 20, 21, 22}'; CUTs='CUTS={16, 17, 18, 23}'
TMO=900 ./bk12.sh B12x_ue53_d2_n7_i15 TypeOK,InvI15 "" "$XDs" "$CUTs" UE=53 DELTA=2
TMO=900 ./bk12.sh B12x_ue52_d1_n7_i15 TypeOK,InvI15 "" "$XDs" "$CUTs" UE=52 DELTA=1
TMO=900 ./bk12.sh B12x_ue51_d0_n7_i15 TypeOK,InvI15 "" "$XDs" "$CUTs" UE=51 DELTA=0
