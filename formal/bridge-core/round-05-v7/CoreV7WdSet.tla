----------------------------- MODULE CoreV7WdSet -----------------------------
(***************************************************************************)
(* ES-D11-CORE v7 4.5.3 (resume(c, i, W, V); notes 12 / 14), appendix C.1  *)
(* #1 #2 #4 and C.2 #7: stop() / resume() of ONE epoch entry with CONCRETE *)
(* signer bitmaps and signed messages (small N).  Successor of             *)
(* ../v6/CoreV6WdSet2.tla; with the v6 switches it is that module.         *)
(* v7 rules:                                                               *)
(*   stop      [m, issuedAt]                    valid ISSUE_W after issuedAt*)
(*   withdraw  [m, bind, issuedAt_w]  bind = (k, stopSeq)  window WdW      *)
(*   void      [m, bind, issuedAt_v]  bind = (k, stopSeq)  window VoidW    *)
(*   resume(c, i, W, V): either branch or BOTH in one call: the withdrawal *)
(*   is executed first, the void conditions are evaluated on what is left; *)
(*   a withdrawal that ends the stop skips the void branch.                *)
(* Switches (negative controls = the v6 text):                             *)
(*   BindWd / BindVoid  "seq" (v7) | "since" ((k, stopSince)) | "hash"     *)
(*   VoidW   void window in ticks (99 = no issuedAt: v6)                   *)
(*   WdW     withdraw window in ticks (99 = no issuedAt: v6, R6-M4(a))     *)
(*   Atomic  TRUE: resume with both branches exists; honest signers INSIDE *)
(*           stopSet sign the void together with their withdrawal (RESUME-4*)
(*           v7), FALSE: v6 (two calls; only seats outside stopSet sign)   *)
(*   CondHold      the reason, once false, stays false >= CondHold ticks   *)
(*   VoidAtStart   TRUE: honest seats sign a void only at the tick the     *)
(*           reason turned false (probe for C.1 #2; NOT a rule of the text)*)
(* Veto cell (C.2 #7) = the same object with MaxInst = 1 (a cell is used   *)
(* once), TTL = ISSUE_W = 99 (no expiry, the veto message has no issuedAt) *)
(* and binding "since" ((h, c, k, cell.since)).                            *)
(* Ghosts: every honest withdraw / void signature carries the instance it  *)
(* was signed for (i) and its signing tick (at).                           *)
(*   replay / replayV  accepted with an honest signature not signed for    *)
(*                     this instance (or, withdraw, used twice)            *)
(*   staleV   a stop that carries honest signatures is voided with honest  *)
(*            void signatures while its reason holds                       *)
(*   staleW   an honest signer is removed by its withdrawal signature      *)
(*            while the reason holds                                       *)
(*   hoard    a withdrawal signature takes effect later than ISSUE_W after *)
(*            it was signed (R6-M4(a))                                     *)
(*   ninv     set changes that invalidate collected honest signatures of   *)
(*            the current instance (C.1 #4)                                *)
(* Time: ticks; several transactions may land in one tick (= one block).   *)
(* State-space reductions as in round 4 (README R4-2 (4)): seats are model *)
(* values, symmetric per role; the reason changes only with the tick;      *)
(* honest seats of one class sign together; signatures that can never be   *)
(* accepted again are collected (banned withdrawer; expired window).       *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, TLC

CONSTANTS Hon, Adv, T_STOP, MAJ, TMAX, TTL, ISSUE_W, GRACE, MaxInst, Ban, BindWd, BindVoid,
          CountInv, VoidW, WdW, SignLag, Atomic, CondHold, VoidAtStart

Seats  == Hon \cup Adv
Sym    == Permutations(Hon) \cup Permutations(Adv)
VARIABLES now, cond, cf, stopSet, since, until, banned, seq, sSig, wSig, vSig, left, usedW,
          replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv
vars == <<now, cond, cf, stopSet, since, until, banned, seq, sSig, wSig, vSig, left, usedW,
          replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv>>

Min(a, b) == IF a < b THEN a ELSE b
InEff == until > now
BWof(ss) == IF BindWd = "since" THEN <<since>> ELSE IF BindWd = "seq" THEN <<seq>> ELSE <<ss>>
BVof(ss) == IF BindVoid = "since" THEN <<since>> ELSE IF BindVoid = "seq" THEN <<seq>> ELSE <<ss>>
BW == BWof(stopSet)
BV == BVof(stopSet)
WFresh(x, t) == t <= x.at + WdW
VFresh(x, t) == t <= x.at + VoidW
\* garbage collection (sound: stopSet never contains a banned seat, InvBanned; an expired signature is never accepted)
GCw(ws, bn) == {x \in ws : x.m \notin bn}
GCv(vs, bn) == IF BindVoid = "hash" THEN {x \in vs : x.b[1] \cap bn = {}} ELSE vs
\* honest signatures collected for the CURRENT instance that the present binding still accepts
LiveW == {x \in wSig : x.i = seq /\ x.b = BW /\ WFresh(x, now)}
LiveV == {x \in vSig : x.i = seq /\ x.b = BV /\ VFresh(x, now)}

Init == /\ now = 0 /\ cond \in BOOLEAN /\ cf = 0 /\ stopSet = {} /\ since = 0 /\ until = 0 /\ banned = {} /\ seq = 0
        /\ sSig = [m \in Hon |-> -1] /\ wSig = {} /\ vSig = {} /\ left = {} /\ usedW = {}
        /\ replay = FALSE /\ replayV = FALSE /\ staleV = FALSE /\ staleW = FALSE /\ hoard = FALSE /\ harm = FALSE
        /\ rejoin = FALSE /\ ninv = 0

Tick == /\ now < TMAX /\ now' = now + 1
        /\ cond' \in (IF ~cond /\ cf + 1 < CondHold THEN {FALSE} ELSE BOOLEAN)
        /\ cf' = IF cond' \/ cond THEN 0 ELSE Min(cf + 1, CondHold)
        /\ sSig' = [m \in Hon |-> IF sSig[m] < now + 1 - ISSUE_W THEN -1 ELSE sSig[m]]
        /\ wSig' = {x \in wSig : WdW >= 99 \/ WFresh(x, now + 1)}
        /\ vSig' = {x \in vSig : VoidW >= 99 \/ VFresh(x, now + 1)}
        /\ UNCHANGED <<stopSet, since, until, banned, seq, left, usedW, replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv>>

\* honest seat signs a stop message while its reason holds (never when banned: the node knows the contract)
HSignStop == /\ cond /\ (\E m \in Hon \ banned : sSig[m] # now)
             /\ sSig' = [m \in Hon |-> IF m \notin banned THEN now ELSE sSig[m]]
             /\ UNCHANGED <<now, cond, cf, stopSet, since, until, banned, seq, wSig, vSig, left, usedW, replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv>>

\* does a change of the signer set (same instance) invalidate collected honest signatures?
Inval(ss2) == (LiveW # {} /\ BWof(ss2) # BW) \/ (LiveV # {} /\ BVof(ss2) # BV)

\* stop(c, j, issuedAt, S): anyone submits; S = attacker seats (sign at will) + honest seats with a signature for issuedAt
SubmitStop(S, at) ==
  /\ Cardinality(S) >= T_STOP /\ S \cap banned = {}
  /\ at >= now - ISSUE_W /\ at <= now /\ at >= 0
  /\ \A m \in S \cap Hon : sSig[m] = at
  /\ (~InEff => seq < MaxInst)
  /\ LET fresh == ~InEff
         ss2   == IF fresh THEN S ELSE stopSet \cup S
         u2    == IF fresh THEN at + TTL ELSE (IF at + TTL > until THEN at + TTL ELSE until)
     IN  /\ u2 > now
         /\ (fresh \/ ss2 # stopSet \/ u2 # until)           \* no-op calls are not steps
         /\ stopSet' = ss2 /\ until' = u2
         /\ since' = IF fresh THEN now ELSE since
         /\ seq' = IF fresh THEN seq + 1 ELSE seq
         /\ rejoin' = (rejoin \/ (S \cap left # {}))
         /\ ninv' = IF CountInv /\ ~fresh /\ Inval(ss2) THEN Min(ninv + 1, 9) ELSE ninv
  /\ UNCHANGED <<now, cond, cf, banned, sSig, wSig, vSig, left, usedW, replay, replayV, staleV, staleW, hoard, harm>>

\* RESUME-4: an honest signer signs the withdrawal of the current stop once its reason is gone
HSignWd == /\ InEff /\ ~cond /\ (SignLag => now > since)
           /\ LET new == {[m |-> m, b |-> BW, i |-> seq, at |-> now] : m \in Hon \cap stopSet} IN
              /\ ~(new \subseteq wSig) /\ wSig' = wSig \cup new
           /\ UNCHANGED <<now, cond, cf, stopSet, since, until, banned, seq, sSig, vSig, left, usedW, replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv>>

\* RESUME-1: an honest seat signs the same-epoch void once the reason is gone; v7 (Atomic): the seats inside stopSet
\* sign it too (together with their withdrawal; it only counts once they have left)
HSignVoid == /\ InEff /\ ~cond /\ (SignLag => now > since) /\ (VoidAtStart => cf = 0)
             /\ LET new == {[m |-> m, b |-> BV, i |-> seq, at |-> now] : m \in (IF Atomic THEN Hon ELSE Hon \ stopSet)} IN
                /\ ~(new \subseteq vSig) /\ vSig' = vSig \cup new
             /\ UNCHANGED <<now, cond, cf, stopSet, since, until, banned, seq, sSig, wSig, left, usedW, replay, replayV, staleV, staleW, hoard, harm, rejoin, ninv>>

\* ---- resume: the two branches as state transformers ----
WdOK(R) == /\ R # {} /\ R \subseteq stopSet
           /\ \A m \in R \cap Hon : \E x \in wSig : x.m = m /\ x.b = BW /\ WFresh(x, now)
WdEff(R) ==
  LET rest == stopSet \ R
      ends == Cardinality(rest) < T_STOP
      bn2  == (IF Ban THEN banned \cup R ELSE banned) \cup (IF ends THEN rest ELSE {})
  IN  [ss |-> IF ends THEN {} ELSE rest, bn |-> bn2, ends |-> ends,
       un |-> IF ends THEN (IF now < since + GRACE THEN 0 ELSE now) ELSE until,
       rp |-> \E m \in R \cap Hon : ~(\E x \in wSig \ usedW : x.m = m /\ x.b = BW /\ x.i = seq /\ WFresh(x, now)),
       hd |-> \E m \in R \cap Hon : ~(\E x \in wSig : x.m = m /\ x.b = BW /\ WFresh(x, now) /\ now <= x.at + ISSUE_W),
       uw |-> usedW \cup {x \in wSig : x.m \in R /\ x.b = BW /\ x.i = seq}]
\* void conditions on a signer set ss (the current one, or what a withdrawal of the same call left)
VoidOK(R, ss) == /\ R \cap ss = {} /\ Cardinality(R) > Cardinality(ss) /\ Cardinality(R) >= MAJ
                 /\ \A m \in R \cap Hon : \E x \in vSig : x.m = m /\ x.b = BVof(ss) /\ VFresh(x, now)
VoidRp(R, ss) == \E m \in R \cap Hon : ~(\E x \in vSig : x.m = m /\ x.b = BVof(ss) /\ x.i = seq /\ VFresh(x, now))

\* resume(c, i, W, -)
SubmitWd(R) ==
  /\ InEff /\ WdOK(R)
  /\ LET e == WdEff(R) IN
     /\ stopSet' = e.ss /\ banned' = e.bn /\ until' = e.un /\ left' = left \cup R
     /\ replay' = (replay \/ e.rp) /\ harm' = (harm \/ (e.rp /\ cond))
     /\ staleW' = (staleW \/ (cond /\ R \cap Hon # {})) /\ hoard' = (hoard \/ e.hd)
     /\ usedW' = GCw(e.uw, e.bn) /\ wSig' = GCw(wSig, e.bn) /\ vSig' = GCv(vSig, e.bn)
     /\ ninv' = IF CountInv /\ ~e.ends /\ Inval(e.ss) THEN Min(ninv + 1, 9) ELSE ninv
  /\ UNCHANGED <<now, cond, cf, since, seq, sSig, rejoin, replayV, staleV>>

\* resume(c, i, -, V)
SubmitVoid(R) ==
  /\ InEff /\ VoidOK(R, stopSet)
  /\ banned' = banned \cup stopSet /\ stopSet' = {} /\ until' = 0
  /\ wSig' = GCw(wSig, banned \cup stopSet) /\ vSig' = GCv(vSig, banned \cup stopSet) /\ usedW' = GCw(usedW, banned \cup stopSet)
  /\ LET rp == VoidRp(R, stopSet) IN
     /\ replayV' = (replayV \/ rp)
     /\ staleV' = (staleV \/ (cond /\ stopSet \cap Hon # {} /\ R \cap Hon # {}))
     /\ harm' = (harm \/ (rp /\ cond /\ stopSet \cap Hon # {}))
  /\ UNCHANGED <<now, cond, cf, since, seq, sSig, left, replay, staleW, hoard, rejoin, ninv>>

\* resume(c, i, W, V): withdrawal first, then the void on what is left (v7, K-1); a withdrawal that ends the stop
\* skips the void branch (= SubmitWd)
SubmitBoth(Rw, Rv) ==
  /\ Atomic /\ InEff /\ WdOK(Rw)
  /\ LET e == WdEff(Rw) IN
     /\ ~e.ends /\ VoidOK(Rv, e.ss)
     /\ LET bn3 == e.bn \cup e.ss
            rp  == VoidRp(Rv, e.ss)
        IN  /\ banned' = bn3 /\ stopSet' = {} /\ until' = 0 /\ left' = left \cup Rw
            /\ replay' = (replay \/ e.rp) /\ replayV' = (replayV \/ rp)
            /\ staleW' = (staleW \/ (cond /\ Rw \cap Hon # {})) /\ hoard' = (hoard \/ e.hd)
            /\ staleV' = (staleV \/ (cond /\ stopSet \cap Hon # {} /\ Rv \cap Hon # {}))
            /\ harm' = (harm \/ (e.rp /\ cond) \/ (rp /\ cond /\ stopSet \cap Hon # {}))
            /\ usedW' = GCw(e.uw, bn3) /\ wSig' = GCw(wSig, bn3) /\ vSig' = GCv(vSig, bn3)
  /\ UNCHANGED <<now, cond, cf, since, seq, sSig, rejoin, ninv>>

Next == \/ Tick
        \/ HSignStop \/ HSignWd \/ HSignVoid
        \/ \E S \in SUBSET Seats : \E at \in (now - Min(ISSUE_W, now))..now : SubmitStop(S, at)
        \/ \E R \in SUBSET Seats : SubmitWd(R) \/ SubmitVoid(R)
        \/ (Atomic /\ InEff /\ \E Rw \in (SUBSET stopSet) \ {{}} : \E Rv \in SUBSET (Seats \ (stopSet \ Rw)) : SubmitBoth(Rw, Rv))
Spec == Init /\ [][Next]_vars

TypeOK == stopSet \subseteq Seats /\ banned \subseteq Seats /\ seq \in 0..MaxInst /\ ninv \in 0..9
\* C.1 #1
InvNoReplay    == ~replay
InvNoReplayV   == ~replayV
InvNoStaleVoid == ~staleV
InvNoHarm      == ~harm
InvNoRejoin    == ~rejoin /\ (Ban => stopSet \cap left = {})
\* R6-M4(a): a withdrawal signature is not usable later than STOP_ISSUE_WINDOW after it was signed
InvNoHoard     == ~hoard
\* observation (expected to fail whenever WdW >= 1): an honest signer is not removed while the reason holds
InvNoStaleWd   == ~staleW
\* C.1 #4: joins / partial leaves never invalidate a collected signature of the current instance
InvNoInval     == ninv = 0
\* contract sanity
InvBanned   == InEff => stopSet \cap banned = {}
InvQuorum   == InEff => Cardinality(stopSet) >= T_STOP
TrackInv  == IF ninv > TLCGet(1) THEN TLCSet(1, ninv) /\ PrintT(<<"NEWINVAL", ninv>>) ELSE TRUE
=============================================================================
