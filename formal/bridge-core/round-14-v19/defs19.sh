# common definitions of the round-14 lists (copied from v17/defs17.sh) (sourced)
cd 〈模型目录〉/v19
M=CoreV17D1Auth; O16=CoreV16D1Auth; O13=CoreV13D1Auth; O12=CoreV12D1Auth
# VIEW: the round-12 view + pio (read by Urgent when PIL > 0; constant -1 otherwise).  Hidden: the 45 ghosts of round 12.
VWB='niu, exitv, vetov, act0, be, slot, rslot, wendAt, devT0, repl, mt, advClr, ripe, hT, execDead, resur, hts, hd, rb, cosDl, cosBad, osig, osdl, pcut, kcut, ps, px, pxd, sp, backs, nbk, pio'
VW="VW == <<$VWB>>"
VWG="VWG == <<$VWB, bgap, bgapH, bgapE, hE, pidis, pidA>>"
VWJ="VWJ == <<$VWB, bgap, bgapH, bgapE, hE, pidis, pidA, fbOld>>"
VWF="VWF == <<$VWB, fx>>"
VWR="VWR == <<$VWB, fx, rmb, rmT, rmAged>>"
VWT="VWT == <<$VWB, t0, pis, pidis, pidA>>"
VW0="VW0 == <<$VWB, t0>>"
PP='PPiOnTime == (slot.kind = "aged" /\ wit) => now <= slot.ready
PGap48 == bgap <= 48
PGap49 == bgap <= 49
PGap47 == bgap <= 47
PGap17 == bgap <= 17
PGap19 == bgap <= 19
PB23 == t0 >= 0 => now <= t0 + 23 + (VK - vleft) * (3 + VLAT)
PB24 == t0 >= 0 => now <= t0 + 24 + (VK - vleft) * (3 + VLAT)
PB25 == t0 >= 0 => now <= t0 + 25 + (VK - vleft) * (3 + VLAT)
PB38 == t0 >= 0 => now <= t0 + 38
PB44 == t0 >= 0 => now <= t0 + 44
PB45 == t0 >= 0 => now <= t0 + 45
PB43 == t0 >= 0 => now <= t0 + 43
P3B23 == (pis /\ t0 >= 0) => now <= t0 + 23
P3B24 == (pis /\ t0 >= 0) => now <= t0 + 24
PNoPiSmall == ~pis
PNoAged == ~Aged
PNoExecOut == [][~(rslot.kind = "rec" /\ rslot'"'"'.kind = "none" /\ act0'"'"' # act0 /\ act0'"'"'.n = 129 /\ now >= RegOut /\ fh.n < 129 /\ head.n = 129)]_vars'
G4='SunH=14 SunE=14 V10=ALL'                       # v17 text: the P-i comes from the (d2) obligation (V17 piob)
L4='SunH=14 SunE=14 V10=ALL D2Cap=TRUE D2NoX=TRUE'
PU='PiUrg=TRUE'                                    # the round-12 scenario switch (with TEXT=170 / 16)
D2T='Role="D2" NVals={24} FN={24} SunH=999 SunE=999 V10=ALLP OthCap=TRUE LagX=2'
D1T='SunH=7 SunE=7 V10=ALLP OthCap=TRUE D2Cap=TRUE LagX=2'
E79='ELEN={7, 9}'; E9='ELEN={9}'
NO_ND2='V14={"fbwait", "tseff"}'; NO_FBW='V14={"nodisp2", "tseff"}'; NO_TE='V14={"nodisp2", "fbwait"}'
NO_D='V13={"fbfinal", "tsmono", "c14", "a51"}'
NO_OB='V17={}'
I3=InvNoFalseDev,InvNoFalseProp,InvNoFalseExec
# X <view name> <run name> <invariants> [K=V ...]   v17 text under the named VIEW;  F <run name> <invariants> [K=V ...]  full graph
X() { local v=$1 n=$2 inv=$3; shift 3; local d; eval "d=\$$v"; MCEXTRA="$d
$PP" CFGEXTRA="VIEW $v${CFGX:+
$CFGX}" TEXT=${TEXT:-1} ./d1x19.sh "$n" "$inv" "${PROPS:-}" "$@"; }
F() { local n=$1 inv=$2; shift 2; MCEXTRA="$PP" CFGEXTRA="${CFGX:-}" TEXT=${TEXT:-1} ./d1x19.sh "$n" "$inv" "${PROPS:-}" "$@"; }
# C <new>=<round-12 run> ...   one NOTE line per pair (cmp19.py)
C() { python3 cmp19.py "$@" | while read -r l; do echo "$(date +%H:%M:%S) NOTE cmp $l" >> results.log; done; }
