#!/bin/bash
# VIEW reduction, validation V1 continued (exact comparison at small scale with a P-ii that EXECUTES inside the horizon:
# time lock and expiry scaled down to 5 days so that the full graph stays small).
# VIEW reduction for C.1 #1 (b) (to turn the bounded runs of TLA-10 into exhaustive ones).  VW = every variable except the
# ghosts that are read by nothing but their own updates / other hidden ghosts (mechanical check: R11-2 (11)).  TLC then
# identifies states that differ only in those ghosts.  Validation before any use:
#  V1  small scale, exact: the full state graph and the VIEW run are dumped; the projections of the two state sets are equal;
#  V2  a configuration that TLA-10 exhausted (D12_1b_e79_mono_t63, 41 308 352 states): same verdict, same NEWDEV;
#  V3  negative controls are still found under the VIEW.
cd 〈模型目录〉/v13; export TMO=1500
VW='VW == <<niu, exitv, vetov, act0, be, slot, rslot, wendAt, devT0, repl, mt, advClr, ripe, hT, execDead, resur, hts, hd, rb, cosDl, cosBad, osig, osdl, pcut, kcut, ps, px, pxd>>
TrackDevV == IF devT0 >= 0 /\ now - devT0 > TLCGet(6) THEN TLCSet(6, now - devT0) /\ PrintT(<<"NEWDEV", now - devT0>>) ELSE TRUE
PEp2 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 1) => (slot.kind = "dev" \/ DevAny)
PEp1 == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP) => (slot.kind = "dev" \/ DevAny)
PEpL == (devT0 >= 0 /\ act0.f = 1 /\ now >= devT0 + TP + 1 + LagX) => (slot.kind = "dev" \/ DevAny)
Mono == w'"'"' >= w'
C="SunH=14 SunE=14 Cap129=TRUE"; FN1='FN={129}'; ISO="D2Closed=FALSE"
IV=InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,InvNoResurrect,PEp2,TrackDevV
# ---- V1 (a dump is made only when the full graph has fewer than 400 000 states)
V1() { n=$1; shift
  MCEXTRA="$VW" TEXT=1 ./d1w.sh ${n}_count $IV "" "$@"
  c=$(grep -oE '[0-9]+ distinct states found' runs/${n}_count/tlc.log | tail -1 | grep -oE '^[0-9]+'); [ -n "$c" ] && [ "$c" -lt 400000 ] || { echo "$(date +%H:%M:%S) NOTE $n: full graph has ${c:-?} states, no dump comparison" >> results.log; return; }
  MCEXTRA="$VW" EXTRA="-dump dot,actionlabels g.dot" TEXT=1 ./d1w.sh ${n}_full $IV "" "$@"
  MCEXTRA="$VW" CFGEXTRA='VIEW VW' EXTRA="-dump dot,actionlabels g.dot" TEXT=1 ./d1w.sh ${n}_view $IV "" "$@"
  echo "$(date +%H:%M:%S) NOTE vw.py ${n}_full ${n}_view: $(python3 vw.py ${n}_full ${n}_view)" >> results.log
  rm -f runs/${n}_full/g.dot runs/${n}_view/g.dot; }
V1 V13_v1f $C "$FN1" V10=ALLP $ISO 'ELEN={7}' DEVB=99 TMAX=27 TLOCK=5 PEXP=5
V1 V13_v1g $C "$FN1" V10=ALLP 'ELEN={7}' DEVB=99 TMAX=25 TLOCK=5 PEXP=5 TP=1
# header time chosen by the block producers (LagX = 3): V13_v1e of list 11 used PEp2 (the bound without LagX), stopped at that
# expected violation and compared two partial graphs - not a validation datum; again with PEpL
IV=InvDevReach,InvNoFalseDev,InvNoAdvClear,InvDeadClearSafe,PEpL,TrackDevV
V1 V13_v1h $C "$FN1" V10=ALLP $ISO 'ELEN={9}' DEVB=32 TMAX=30 LagX=3
V1 V13_v1i $C "$FN1" V10=ALLP $ISO 'ELEN={9}' DEVB=32 TMAX=27 LagX=3
