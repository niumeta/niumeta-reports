----------------------------- MODULE CoreV13BKey -----------------------------
(***************************************************************************)
(* ROUND 11 (appendix C.1 #5; ES-D11-CORE v13 D2-15 v13, I-79 v13, 4.6.3   *)
(* v13, pending item M variant A).  CoreV12BKey rewritten for the v13      *)
(* binding rule ("B model": who can sign for a CRV chain).                 *)
(* ONE shard, one D1 chain; one step = one day.  Clocks: Ethereum time     *)
(* `now` (the contract's clock) and NiuMeta header time.  Header time at   *)
(* the moments that are RECORDED (boundary blocks, exit requests) is       *)
(* t + DELTA; when the binding test is evaluated later it is t + DELTA +   *)
(* DRIFT (the lead has grown by DRIFT since): DELTA makes the contract see *)
(* act[0] younger than it is, DRIFT lets the header-time branch of the     *)
(* binding run out early.  DELTA + DRIFT <= delta_max of I-79 v13.         *)
(* Block count: BRATE tenths of a nominal day of blocks per real day (10 = *)
(* nominal 14 400 blocks / d, 11 = 10 % faster).                           *)
(* NiuMeta: a boundary every EPOCH days; roster = the selectable seats of  *)
(* D1S (not EBMR-removed; NoSelect: no pending exit).  Pure = FALSE: an    *)
(* in-window small epoch (binding BB = CRV_BIND_BOOT, approve accepted up  *)
(* to ASM with ApxOn, rotation needs the registry proof and stops at the   *)
(* cut).  Pure = TRUE: a chain that rotates by pure signature (129 epoch;  *)
(* binding BG = CRV_BIND_GEN; approve / rotate accepted up to MAXAGE).     *)
(* D2-15 v13: a seat x leaves (registration cancelled, stake returned, its *)
(* keys can be bought - L0') only if ALL hold:                             *)
(*  (i)   exit request on chain for U14 days;                              *)
(*  (ii)  CRV binding: never in a D1 roster, or - counted from the         *)
(*        boundary block of its LAST D1 roster - block count >= N_bind AND *)
(*        header time >= B_bind  (BindMode "and"; "time" / "blocks" = one  *)
(*        branch only, mutations);                                         *)
(*  (iii) witness clause (4.6.3): ever in a balance witness set => WU days *)
(*        from the exit request (member of sets until then).               *)
(* StartMode "lastd1" (text) | "req" (binding counted from the exit        *)
(*  request only: mutation).                                               *)
(* KeyMode "id" (text: by identity) | "key" (mutation: by the registered   *)
(*  key - a seat that changed its key after its last roster has no binding *)
(*  on the new key, while the OLD key still signs for act[0]).             *)
(* EbmrMode "bound" (text: EBMR removal from Working is not an unbonding)  *)
(*  | "free" (mutation: a removed seat is released without the binding).   *)
(* WMode "max" (variant A: all lower bounds, i.e. the largest) | "d1only"  *)
(*  (a seat never in a D1 roster leaves after U14 whatever its witness     *)
(*  history) | "min" (the smaller of (ii) / (iii) suffices).               *)
(* Adversary (L0'): buys ANY released key; with TACT bought keys of        *)
(* act[0]'s roster it approves a hot vault of its own (the captured D2     *)
(* co-signs), TLOCK days later it is installed; Pure: it rotates the chain.*)
(* Witness evidence: a member's last signature is punishable for EVH days  *)
(* after its exit request (BA_EV_HORIZON); InvWitEv: it is still bound.    *)
(* HonSwap: the R11-M4 measurement of round 10, unchanged.                 *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, TLC
CONSTANTS Seats, D1S, WS, TACT, BB, BG, U14, WU, EVH, DELTA, DRIFT, BRATE, ASM, MAXAGE, TLOCK, EPOCH, TP, CUTS, XD, RK, ED, TMAX,
          StartMode, BindMode, KeyMode, EbmrMode, WMode, NoSelect, ApxOn, AdvOn, Pure, HonSwap, EXITD, ALIVE2, WKS
VARIABLES now, cut, s0, e0, ros, hros, he, xr, li, rk, ev, sold, pend, hotAdv, rotAdv, liveAt, aliveAt, wk, hsw, hexec, exitAtExec, ageSig
vars == <<now, cut, s0, e0, ros, hros, he, xr, li, rk, ev, sold, pend, hotAdv, rotAdv, liveAt, aliveAt, wk, hsw, hexec, exitAtExec, ageSig>>
H(t)  == t + DELTA                      \* header time written into records at real day t
HQ(t) == t + DELTA + DRIFT              \* header time when a binding test is evaluated at real day t
BIND  == IF Pure THEN BG ELSE BB
\* (ii) the CRV binding; li[i] = real day of the boundary block of the last D1 roster with seat i (-1: never)
TimeOK(i, t) == HQ(t) - H(li[i]) >= BIND
BlkOK(i, t)  == BRATE * (t - li[i]) >= 10 * BIND
CrvOK(i, t) ==
  IF StartMode = "req" THEN HQ(t) - H(xr[i]) >= BIND
  ELSE \/ li[i] < 0
       \/ (KeyMode = "key" /\ rk[i] > li[i])                      \* mutation: the registered key was never in a D1 roster
       \/ (EbmrMode = "free" /\ ev[i])                            \* mutation: EBMR removal releases
       \/ CASE BindMode = "and"    -> TimeOK(i, t) /\ BlkOK(i, t)
            [] BindMode = "time"   -> TimeOK(i, t)
            [] BindMode = "blocks" -> BlkOK(i, t)
\* (iii) the witness clause
WitOK(i, t) == i \notin WS \/ HQ(t) - H(xr[i]) >= WU
Released(i, t) ==
  /\ xr[i] >= 0 /\ HQ(t) - H(xr[i]) >= U14
  /\ CASE WMode = "max"    -> CrvOK(i, t) /\ WitOK(i, t)
       [] WMode = "d1only" -> CrvOK(i, t) /\ (li[i] < 0 \/ WitOK(i, t))
       [] WMode = "min"    -> IF i \in WS /\ li[i] >= 0 THEN CrvOK(i, t) \/ WitOK(i, t) ELSE CrvOK(i, t) /\ WitOK(i, t)
Age(t) == t - s0                        \* the contract's age of act[0] (Ethereum clock minus the snapshot header time)
CanApprove(t) == Age(t) <= (IF ApxOn /\ ~Pure THEN ASM ELSE MAXAGE)
CanRotate(t)  == Age(t) <= MAXAGE
Init == /\ now = 0 /\ cut = FALSE /\ s0 = H(0) /\ e0 = 0 /\ ros = D1S /\ hros = D1S /\ he = 0
        /\ xr = [i \in Seats |-> -1] /\ li = [i \in Seats |-> IF i \in D1S THEN 0 ELSE -1] /\ rk = [i \in Seats |-> -1]
        /\ ev = [i \in Seats |-> FALSE] /\ sold = {} /\ pend = -1 /\ hotAdv = FALSE /\ rotAdv = FALSE
        /\ liveAt = 0 /\ aliveAt = 0 /\ wk \in WKS /\ hsw = -1 /\ hexec = FALSE /\ exitAtExec = FALSE /\ ageSig = -1
\* a seat files its exit request (only on the days XD, to keep the state space small; XD brackets every boundary)
ExitReq == /\ now \in XD
           /\ \E i \in Seats : xr[i] < 0 /\ xr' = [xr EXCEPT ![i] = now]
           /\ UNCHANGED <<now, cut, s0, e0, ros, hros, he, li, rk, ev, sold, pend, hotAdv, rotAdv, liveAt, aliveAt, wk, hsw, hexec, exitAtExec, ageSig>>
\* a seat registers a new key (days RK); the old key stays in the rosters already committed
Rekey == /\ now \in RK
         /\ \E i \in D1S : rk[i] < 0 /\ rk' = [rk EXCEPT ![i] = now]
         /\ UNCHANGED <<now, cut, s0, e0, ros, hros, he, xr, li, ev, sold, pend, hotAdv, rotAdv, liveAt, aliveAt, wk, hsw, hexec, exitAtExec, ageSig>>
\* EBMR liveness replacement: the seat is taken out of Working (days ED) without an exit request
Ebmr == /\ now \in ED
        /\ \E i \in D1S : ~ev[i] /\ ev' = [ev EXCEPT ![i] = TRUE]
        /\ UNCHANGED <<now, cut, s0, e0, ros, hros, he, xr, li, rk, sold, pend, hotAdv, rotAdv, liveAt, aliveAt, wk, hsw, hexec, exitAtExec, ageSig>>
Buy == /\ AdvOn /\ \E i \in Seats \ sold : Released(i, now) /\ sold' = sold \cup {i}
       /\ UNCHANGED <<now, cut, s0, e0, ros, hros, he, xr, li, rk, ev, pend, hotAdv, rotAdv, liveAt, aliveAt, wk, hsw, hexec, exitAtExec, ageSig>>
AdvApprove == /\ AdvOn /\ pend = -1 /\ Cardinality(sold \cap ros) >= TACT /\ CanApprove(now)
              /\ pend' = now + TLOCK
              /\ UNCHANGED <<now, cut, s0, e0, ros, hros, he, xr, li, rk, ev, sold, hotAdv, rotAdv, liveAt, aliveAt, wk, hsw, hexec, exitAtExec, ageSig>>
AdvRotate == /\ AdvOn /\ Pure /\ ~rotAdv /\ Cardinality(sold \cap ros) >= TACT /\ CanRotate(now)
             /\ rotAdv' = TRUE
             /\ UNCHANGED <<now, cut, s0, e0, ros, hros, he, xr, li, rk, ev, sold, pend, hotAdv, liveAt, aliveAt, wk, hsw, hexec, exitAtExec, ageSig>>
ExecAdv == /\ pend >= 0 /\ now >= pend /\ ~hotAdv /\ hotAdv' = TRUE
           /\ UNCHANGED <<now, cut, s0, e0, ros, hros, he, xr, li, rk, ev, sold, pend, rotAdv, liveAt, aliveAt, wk, hsw, hexec, exitAtExec, ageSig>>
\* R11-M4: the honest small epoch signs the approve of a hot swap (proposeHot the same day)
HonApprove == /\ HonSwap /\ cut /\ hsw = -1 /\ CanApprove(now)
              /\ hsw' = now + TLOCK /\ ageSig' = Age(now)
              /\ UNCHANGED <<now, cut, s0, e0, ros, hros, he, xr, li, rk, ev, sold, pend, hotAdv, rotAdv, liveAt, aliveAt, wk, hexec, exitAtExec>>
HonExec == /\ hsw >= 0 /\ now >= hsw /\ ~hexec /\ hexec' = TRUE
           /\ exitAtExec' = (now - liveAt >= EXITD /\ now - aliveAt >= EXITD)
           /\ UNCHANGED <<now, cut, s0, e0, ros, hros, he, xr, li, rk, ev, sold, pend, hotAdv, rotAdv, liveAt, aliveAt, wk, hsw, ageSig>>
Urgent == (pend >= 0 /\ now >= pend /\ ~hotAdv) \/ (hsw >= 0 /\ now >= hsw /\ ~hexec)
Tick == /\ now < TMAX /\ ~Urgent
        /\ \E cz \in (IF now + 1 \in CUTS THEN BOOLEAN ELSE {FALSE}) :
           LET t  == now + 1
               bd == t % EPOCH = 0
               c2 == cut \/ cz
               sel == {i \in D1S : ~(NoSelect /\ xr[i] >= 0) /\ ~ev[i]}
               nr == IF bd THEN sel ELSE hros                \* roster of the newest committed record
               ne == IF bd THEN t ELSE he
               rot == ~c2 /\ ~Pure /\ t = ne + TP /\ ne > e0   \* honest rotation with the final proof
               rotp == ~c2 /\ Pure /\ bd                      \* pure-signature rotation at the boundary
               stale == t - liveAt
               q  == t % 7 = wk /\ stale <= ALIVE2 /\ (t - s0 <= MAXAGE)
           IN /\ now' = t /\ cut' = c2 /\ hros' = nr /\ he' = ne
              /\ li' = [i \in Seats |-> IF bd /\ i \in sel THEN t ELSE li[i]]
              /\ s0' = (IF rot \/ rotp THEN H(ne) ELSE s0) /\ e0' = (IF rot \/ rotp THEN ne ELSE e0)
              /\ ros' = (IF rot \/ rotp THEN nr ELSE ros)
              /\ liveAt' = (IF c2 THEN liveAt ELSE t)
              /\ aliveAt' = (IF q THEN t + 6 ELSE aliveAt)
        /\ UNCHANGED <<xr, rk, ev, sold, pend, hotAdv, rotAdv, wk, hsw, hexec, exitAtExec, ageSig>>
Next == Tick \/ ExitReq \/ Rekey \/ Ebmr \/ Buy \/ AdvApprove \/ AdvRotate \/ ExecAdv \/ HonApprove \/ HonExec
Spec == Init /\ [][Next]_vars
TypeOK == pend >= -1 /\ sold \subseteq Seats
\* I-15: the installed hot vault was never approved by bought keys
InvI15 == ~hotAdv /\ pend = -1
\* I-16: bought keys never rotate the chain
InvI16 == ~rotAdv
\* I-79 v13: whenever the contract would accept an authorisation-class signature of act[0], no roster member has left
InvI79 == (CanApprove(now) \/ (Pure /\ CanRotate(now))) => \A i \in ros : ~Released(i, now)
\* 4.6.3 (I-39): while evidence against a witness member is still admissible, the member is bound
InvWitEv == \A i \in WS : (xr[i] >= 0 /\ HQ(now) - H(xr[i]) <= EVH) => ~Released(i, now)
\* D2-15 v13 (c): a seat with a pending exit is never in the roster of a NEW record (only with NoSelect)
InvPendingNotSelected == \A i \in hros : (xr[i] >= 0 /\ he > xr[i]) => ~NoSelect
\* probes (expected violated = reachable): some key is released at all; a released key belongs to act[0]'s roster
ProbeNoRelease == \A i \in Seats : ~Released(i, now)
TrackExitAfterSwap ==
  /\ (IF hexec /\ exitAtExec /\ 100 - ageSig > TLCGet(1) THEN TLCSet(1, 100 - ageSig) /\ PrintT(<<"NEWEXITAGEINV", 100 - ageSig>>) ELSE TRUE)
  /\ (IF hexec /\ ~exitAtExec /\ ageSig > TLCGet(2) THEN TLCSet(2, ageSig) /\ PrintT(<<"NEWNOEXITAGE", ageSig>>) ELSE TRUE)
  /\ (IF hexec /\ exitAtExec /\ ageSig > TLCGet(3) THEN TLCSet(3, ageSig) /\ PrintT(<<"NEWEXITAGEMAX", ageSig>>) ELSE TRUE)
ProbeNoExitAtExec == ~(hexec /\ exitAtExec)
ProbeExitAlways   == hexec => exitAtExec
\* smallest contract age of act[0] at which a roster member's key is released while approve / rotate is still accepted
\* (measurement; 100 - age so that the register keeps the minimum)
TrackMargin == IF (\E i \in ros : Released(i, now)) /\ 100 - Age(now) > TLCGet(4)
               THEN TLCSet(4, 100 - Age(now)) /\ PrintT(<<"NEWRELAGEINV", 100 - Age(now)>>) ELSE TRUE
=============================================================================
