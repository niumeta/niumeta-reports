# common definitions of the round-12 lists (sourced)
cd 〈模型目录〉/v16
M=CoreV16D1Auth; O13=CoreV13D1Auth; O12=CoreV12D1Auth
# VIEW: the round-11 view + the three round-12 variables that guards read (sp, backs, nbk).  Hidden: the 41 ghosts of
# round 11 and rmb, rmT, rmAged, pis (read by nothing but their own updates); a property that reads a hidden ghost gets a
# widened view that puts it back.
VWB='niu, exitv, vetov, act0, be, slot, rslot, wendAt, devT0, repl, mt, advClr, ripe, hT, execDead, resur, hts, hd, rb, cosDl, cosBad, osig, osdl, pcut, kcut, ps, px, pxd, sp, backs, nbk'
VW="VW == <<$VWB>>"
VWG="VWG == <<$VWB, bgap, bgapH, bgapE, hE, pidis, pidA>>"
VWJ="VWJ == <<$VWB, bgap, bgapH, bgapE, hE, pidis, pidA, fbOld>>"
VWF="VWF == <<$VWB, fx>>"
VWR="VWR == <<$VWB, fx, rmb, rmT, rmAged>>"
VWT="VWT == <<$VWB, t0, pis, pidis, pidA>>"
PP='PPiOnTime == (slot.kind = "aged" /\ wit) => now <= slot.ready
PGap48 == bgap <= 48
PGap47 == bgap <= 47
PGap17 == bgap <= 17
PRm1 == rmT >= 0 => now - rmT <= 1
PRm2 == rmT >= 0 => now - rmT <= 2
PRm3 == rmT >= 0 => now - rmT <= 3
PB23 == t0 >= 0 => now <= t0 + 23 + (VK - vleft) * (3 + VLAT)
PB24 == t0 >= 0 => now <= t0 + 24 + (VK - vleft) * (3 + VLAT)
PB25 == t0 >= 0 => now <= t0 + 25
PB26 == t0 >= 0 => now <= t0 + 26
PB38 == t0 >= 0 => now <= t0 + 38
PB44 == t0 >= 0 => now <= t0 + 44
PB43 == t0 >= 0 => now <= t0 + 43
P3B23 == (pis /\ t0 >= 0) => now <= t0 + 23
P3B24 == (pis /\ t0 >= 0) => now <= t0 + 24
PNoPiSmall == ~pis
PNoExecOut == [][~(rslot.kind = "rec" /\ rslot'"'"'.kind = "none" /\ act0'"'"' # act0 /\ act0'"'"'.n = 129 /\ now >= RegOut /\ fh.n < 129 /\ head.n = 129)]_vars'
G4='SunH=14 SunE=14 V10=ALL PiUrg=TRUE'
L4='SunH=14 SunE=14 V10=ALL PiUrg=TRUE D2Cap=TRUE D2NoX=TRUE'
D2T='Role="D2" NVals={24} FN={24} SunH=999 SunE=999 V10=ALLP OthCap=TRUE LagX=2'
D1T='SunH=7 SunE=7 V10=ALLP OthCap=TRUE D2Cap=TRUE LagX=2'
E79='ELEN={7, 9}'; E9='ELEN={9}'
NO_ND2='V14={"fbwait", "rotmono", "tseff"}'; NO_FBW='V14={"nodisp2", "rotmono", "tseff"}'; NO_RM='V14={"nodisp2", "fbwait", "tseff"}'; NO_TE='V14={"nodisp2", "fbwait", "rotmono"}'
NO_D='V13={"fbfinal", "tsmono", "c14", "a51"}'
I3=InvNoFalseDev,InvNoFalseProp,InvNoFalseExec
# X <view name> <run name> <invariants> [K=V ...]   v16 text under the named VIEW;  F <run name> <invariants> [K=V ...]  full graph
X() { local v=$1 n=$2 inv=$3; shift 3; local d; eval "d=\$$v"; MCEXTRA="$d
$PP" CFGEXTRA="VIEW $v${CFGX:+
$CFGX}" TEXT=${TEXT:-1} ./d1x.sh "$n" "$inv" "${PROPS:-}" "$@"; }
F() { local n=$1 inv=$2; shift 2; MCEXTRA="$PP" CFGEXTRA="${CFGX:-}" TEXT=${TEXT:-1} ./d1x.sh "$n" "$inv" "${PROPS:-}" "$@"; }
