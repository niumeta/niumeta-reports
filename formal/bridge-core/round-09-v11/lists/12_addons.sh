#!/bin/bash
# W108r add-ons.  (1) the text that has to be frozen (non-strict header time, "<"), NON-isolated (D2 window closed, P-iii
# may step in), with the full limit: lists/07 D11_2b_ns_lt_cancel_live stopped at 900 s with 2.9 M states left.
# (2) observation on the v11 graduation cross-check: one installed entry with a forged graduation bit fixes gradHSeen.
cd "$(dirname "$0")/.."
C="SunH=14 SunE=14 TMAX=84 Cap129=TRUE"
TMO=1800 ./d1y.sh D11_2c_ns_lt_cancel_live TypeOK,InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,InvNoResurrect,TrackDev "" $C FN={129} V10=ALLP V11=ALL TS=\"nonstrict\" CMP=\"lt\" DEVB=29
MCEXTRA="PPoison == ~(grad /\\ ghs # -1 /\\ ghs # gradAt /\\ tier < 2)" TMO=420 ./gr11.sh Gr11o_ghs_poison PPoison "" CrossMode=\"v11\" ForgePV=TRUE
echo "$(date +%H:%M:%S) NOTE lists/12_addons.sh finished" >> results.log
