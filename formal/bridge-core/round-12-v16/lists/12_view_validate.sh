#!/bin/bash
# VIEW validation of round 12 (same triple as R11-4.0a).  V1: small scale, exact - full state graph and VIEW run dumped, the
# projections on the VIEW variables compared (vw16.py); configurations that exercise the round-12 rules (tseff, rotmono v16,
# nodisp2, fbwait, outage and return of the registry).  V2 / V3 are in the lists of the items (a full-graph run of the same
# configuration next to the VIEW run; negative controls under the VIEW).
. 〈模型目录〉/v16/defs16.sh; export TMO=600
V1() { local v=$1 n=$2 shown=$3; shift 3; local d; eval "d=\$$v"
  MCEXTRA="$d
$PP" TEXT=1 ./d1x.sh ${n}_count "" "" "$@"
  c=$(grep -oE '[0-9]+ distinct states found' runs/${n}_count/tlc.log | tail -1 | grep -oE '^[0-9]+'); [ -n "$c" ] && [ "$c" -lt 450000 ] || { echo "$(date +%H:%M:%S) NOTE $n: full graph has ${c:-?} states, no dump comparison" >> results.log; return; }
  MCEXTRA="$d
$PP" EXTRA="-dump dot,actionlabels g.dot" TEXT=1 ./d1x.sh ${n}_full "" "" "$@"
  MCEXTRA="$d
$PP" CFGEXTRA="VIEW $v" EXTRA="-dump dot,actionlabels g.dot" TEXT=1 ./d1x.sh ${n}_view "" "" "$@"
  echo "$(date +%H:%M:%S) NOTE vw16.py ${n}_full ${n}_view $shown: $(python3 vw16.py ${n}_full ${n}_view $shown)" >> results.log
  rm -f runs/${n}_full/g.dot runs/${n}_view/g.dot; }
V1 VW  V16_v1a "" $D2T TsBack=1 "$E9" TMAX=24
V1 VWR V16_v1b fx,rmb,rmT,rmAged $D2T TsBack=1 "$E9" TMAX=22 Coop=TRUE
V1 VWR V16_v1c fx,rmb,rmT,rmAged $D2T TsBack=1 "$E9" TMAX=30 Coop=TRUE RegOut=10 RegBack=16 NBK=1
V1 VWF V16_v1d fx $D1T TsBack=1 "$E9" TMAX=22
V1 VWJ V16_v1e bgap,bgapH,bgapE,hE,pidis,pidA,fbOld $G4 "$E79" TMAX=40
V1 VWJ V16_v1f bgap,bgapH,bgapE,hE,pidis,pidA,fbOld $L4 "$E79" TMAX=44 'HeldSig="adv"'
V1 VWT V16_v1g t0,pis,pidis,pidA $G4 T0Stay=TRUE TMAX=50
V1 VWR V16_v1h fx,rmb,rmT,rmAged $D2T TsBack=0 "$E9" TMAX=22 Coop=TRUE 'Mode={"d2_final", "rm_strict"}'
