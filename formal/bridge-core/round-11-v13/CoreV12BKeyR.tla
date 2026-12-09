----------------------------- MODULE CoreV12BKeyR -----------------------------
(***************************************************************************)
(* ROUND 10 (C.1 #6; ES-D11-CORE v12 note 27 v12, I-15 / I-16 / I-79,      *)
(* D2-15, 4.6.3 v12; joint review v11 R11-H1 / R11-M4).  New small model   *)
(* ("B model" of the I-15 / I-16 line: who can sign for a CRV chain).      *)
(* ONE shard, the D1 chain of an in-window small epoch (n = N, action      *)
(* threshold TACT); one step = one day.  Two clocks: Ethereum time `now`   *)
(* (the contract's clock) and NiuMeta header time H(t) = t + DELTA (the    *)
(* clock of snapshots and of unbonding); DELTA = header time ahead of the  *)
(* Ethereum clock (worst direction for I-79).                              *)
(* NiuMeta: a boundary every EPOCH days; roster of the new small epoch =   *)
(* the seats that are selected (NoSelect: a seat whose exit request is on  *)
(* chain is not selected; otherwise every seat).  CRV: the honest epoch    *)
(* rotates act[0] to the new record TP days after the boundary (final      *)
(* proof) - until the registry stops giving proofs (day `cut`; in the      *)
(* R11-H1 sequence the captured D2 withholds the checkpoint co-signature,  *)
(* in R11-M4 a registry defect).  After that act[0] is frozen.             *)
(* Unbonding (D2-15): a seat's key can be bought once H(t) >= start + UE,  *)
(* start = the later of its exit request and its last selection into a     *)
(* small roster (StartMode "late", the text) or just the exit request      *)
(* ("req", mutation).  L0': the adversary buys ANY such key.               *)
(* Contract: approve of act[0] is accepted while the window is open and    *)
(* now - act[0].snapshot <= ASM (ApxOn, (A') of note 27) or <= MAXAGE.     *)
(* Adversary = the captured D2 (its approve is free) + bought D1 keys:     *)
(* with TACT bought keys of act[0]'s roster it approves a hot vault of its *)
(* own; nobody can veto (single shard); TLOCK days later it is installed.  *)
(* Pure = TRUE: the chain rotates by pure signature (a 129 epoch / a D2    *)
(* chain; then ASM is not used): bought keys could rotate (I-16).          *)
(* HonSwap (R11-M4 measurement, no adversary): the honest small epoch      *)
(* signs approve for a hot swap on some day; lastLiveAt is stale from the  *)
(* cut; the weekly alive quorum is formed while the stall is <= ALIVE2 and *)
(* act[0] is <= MAXAGE old, lastAliveAt is refreshed every day of a signed *)
(* week; enterExit needs both clocks >= EXITD and no pending hot vault.    *)
(* exitAtExec: at executeHot the exit could be entered at once.            *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, TLC
CONSTANTS Seats, TACT, UE, DELTA, ASM, MAXAGE, TLOCK, EPOCH, TP, CUTS, XD, TMAX, StartMode, NoSelect, ApxOn, AdvOn, Pure,
          HonSwap, EXITD, ALIVE2, LiMode
VARIABLES now, cut, s0, e0, ros, hros, he, xr, li, sold, pend, hotAdv, rotAdv, liveAt, aliveAt, wk, hsw, hexec, exitAtExec, ageSig
vars == <<now, cut, s0, e0, ros, hros, he, xr, li, sold, pend, hotAdv, rotAdv, liveAt, aliveAt, wk, hsw, hexec, exitAtExec, ageSig>>
H(t) == t + DELTA
Max(a, b) == IF a > b THEN a ELSE b
Start(i) == IF xr[i] < 0 THEN -1 ELSE IF StartMode = "late" THEN Max(xr[i], li[i]) ELSE xr[i]
Unbonded(i, t) == Start(i) >= 0 /\ H(t) >= Start(i) + UE
Age(t) == t - s0                        \* the contract's age of act[0] (Ethereum clock minus the snapshot header time)
CanApprove(t) == Age(t) <= (IF ApxOn /\ ~Pure THEN ASM ELSE MAXAGE)
CanRotate(t)  == Age(t) <= MAXAGE
Init == /\ now = 0 /\ cut = FALSE /\ s0 = H(0) /\ e0 = 0 /\ ros = Seats /\ hros = Seats /\ he = 0
        /\ xr = [i \in Seats |-> -1] /\ li = [i \in Seats |-> H(0)] /\ sold = {} /\ pend = -1 /\ hotAdv = FALSE /\ rotAdv = FALSE
        /\ liveAt = 0 /\ aliveAt = 0 /\ wk \in 0..6 /\ hsw = -1 /\ hexec = FALSE /\ exitAtExec = FALSE /\ ageSig = -1
\* a seat files its exit request (only on the days XD, to keep the state space small; XD brackets every boundary)
ExitReq == /\ now \in XD
           /\ \E i \in Seats : xr[i] < 0 /\ xr' = [xr EXCEPT ![i] = H(now)]
           /\ UNCHANGED <<now, cut, s0, e0, ros, hros, he, li, sold, pend, hotAdv, rotAdv, liveAt, aliveAt, wk, hsw, hexec, exitAtExec, ageSig>>
Buy == /\ AdvOn /\ \E i \in Seats \ sold : Unbonded(i, now) /\ sold' = sold \cup {i}
       /\ UNCHANGED <<now, cut, s0, e0, ros, hros, he, xr, li, pend, hotAdv, rotAdv, liveAt, aliveAt, wk, hsw, hexec, exitAtExec, ageSig>>
AdvApprove == /\ AdvOn /\ pend = -1 /\ Cardinality(sold \cap ros) >= TACT /\ CanApprove(now)
              /\ pend' = now + TLOCK
              /\ UNCHANGED <<now, cut, s0, e0, ros, hros, he, xr, li, sold, hotAdv, rotAdv, liveAt, aliveAt, wk, hsw, hexec, exitAtExec, ageSig>>
AdvRotate == /\ AdvOn /\ Pure /\ ~rotAdv /\ Cardinality(sold \cap ros) >= TACT /\ CanRotate(now)
             /\ rotAdv' = TRUE
             /\ UNCHANGED <<now, cut, s0, e0, ros, hros, he, xr, li, sold, pend, hotAdv, liveAt, aliveAt, wk, hsw, hexec, exitAtExec, ageSig>>
ExecAdv == /\ pend >= 0 /\ now >= pend /\ ~hotAdv /\ hotAdv' = TRUE
           /\ UNCHANGED <<now, cut, s0, e0, ros, hros, he, xr, li, sold, pend, rotAdv, liveAt, aliveAt, wk, hsw, hexec, exitAtExec, ageSig>>
\* R11-M4: the honest small epoch signs the approve of a hot swap (proposeHot the same day)
HonApprove == /\ HonSwap /\ cut /\ hsw = -1 /\ CanApprove(now)
              /\ hsw' = now + TLOCK /\ ageSig' = Age(now)
              /\ UNCHANGED <<now, cut, s0, e0, ros, hros, he, xr, li, sold, pend, hotAdv, rotAdv, liveAt, aliveAt, wk, hexec, exitAtExec>>
HonExec == /\ hsw >= 0 /\ now >= hsw /\ ~hexec /\ hexec' = TRUE
           /\ exitAtExec' = (now - liveAt >= EXITD /\ now - aliveAt >= EXITD)
           /\ UNCHANGED <<now, cut, s0, e0, ros, hros, he, xr, li, sold, pend, hotAdv, rotAdv, liveAt, aliveAt, wk, hsw, ageSig>>
Urgent == (pend >= 0 /\ now >= pend /\ ~hotAdv) \/ (hsw >= 0 /\ now >= hsw /\ ~hexec)
Tick == /\ now < TMAX /\ ~Urgent
        /\ \E cz \in (IF now + 1 \in CUTS THEN BOOLEAN ELSE {FALSE}) :
           LET t  == now + 1
               bd == t % EPOCH = 0
               c2 == cut \/ cz
               sel == {i \in Seats : ~(NoSelect /\ xr[i] >= 0)}
               nr == IF bd THEN sel ELSE hros                \* roster of the newest committed record
               ne == IF bd THEN t ELSE he
               rot == ~c2 /\ ~Pure /\ t = ne + TP /\ ne > e0   \* honest rotation with the final proof
               rotp == ~c2 /\ Pure /\ bd                      \* pure-signature rotation at the boundary
               stale == t - liveAt
               q  == t % 7 = wk /\ stale <= ALIVE2 /\ (t - s0 <= MAXAGE)
           IN /\ now' = t /\ cut' = c2 /\ hros' = nr /\ he' = ne
              /\ li' = [i \in Seats |-> IF bd /\ i \in sel /\ LiMode = "last" THEN H(t) ELSE li[i]]
              /\ s0' = (IF rot \/ rotp THEN H(ne) ELSE s0) /\ e0' = (IF rot \/ rotp THEN ne ELSE e0)
              /\ ros' = (IF rot \/ rotp THEN nr ELSE ros)
              /\ liveAt' = (IF c2 THEN liveAt ELSE t)
              \* weekly quorum on weekday wk; lastAliveAt refreshed on each of the 7 days of a signed week
              /\ aliveAt' = (IF q THEN t + 6 ELSE aliveAt)
        /\ UNCHANGED <<xr, sold, pend, hotAdv, rotAdv, wk, hsw, hexec, exitAtExec, ageSig>>
Next == Tick \/ ExitReq \/ Buy \/ AdvApprove \/ AdvRotate \/ ExecAdv \/ HonApprove \/ HonExec
Spec == Init /\ [][Next]_vars
TypeOK == pend >= -1 /\ sold \subseteq Seats
\* I-15: the installed hot vault was never approved by bought keys
InvI15 == ~hotAdv /\ pend = -1
\* I-16: bought keys never rotate the chain
InvI16 == ~rotAdv
\* I-79: whenever the contract would accept an authorisation-class signature of act[0], no roster member is out of its
\* unbonding period
InvI79 == (CanApprove(now) \/ (Pure /\ CanRotate(now))) => \A i \in ros : ~Unbonded(i, now)
\* R11-M4 measurement: signing age (age of act[0] when approve / proposeHot is signed) vs "exit can be entered at executeHot"
TrackExitAfterSwap ==
  /\ (IF hexec /\ exitAtExec /\ 100 - ageSig > TLCGet(1) THEN TLCSet(1, 100 - ageSig) /\ PrintT(<<"NEWEXITAGEINV", 100 - ageSig>>) ELSE TRUE)
  /\ (IF hexec /\ ~exitAtExec /\ ageSig > TLCGet(2) THEN TLCSet(2, ageSig) /\ PrintT(<<"NEWNOEXITAGE", ageSig>>) ELSE TRUE)
  /\ (IF hexec /\ exitAtExec /\ ageSig > TLCGet(3) THEN TLCSet(3, ageSig) /\ PrintT(<<"NEWEXITAGEMAX", ageSig>>) ELSE TRUE)
ProbeNoExitAtExec == ~(hexec /\ exitAtExec)
\* ---- second-person review (round 11) ----
InvSoldOut == (CanApprove(now) \/ (Pure /\ CanRotate(now))) => sold \cap ros = {}
InvStartLate == \A i \in Seats : Unbonded(i, now) => (xr[i] >= 0 /\ H(now) >= xr[i] + UE /\ H(now) >= li[i] + UE)
ProbeExitAlways   == hexec => exitAtExec
=============================================================================
