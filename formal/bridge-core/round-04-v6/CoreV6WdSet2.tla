----------------------------- MODULE CoreV6WdSet2 ----------------------------
(***************************************************************************)
(* ES-D11-CORE v6 4.5.3 note 12, appendix C.1 #2 - #4: stop() / resume()   *)
(* of ONE epoch entry with CONCRETE signer bitmaps and signed messages     *)
(* (small N; the real sizes are in CoreV6Wd.tla, which is this model up to *)
(* seat symmetry and without the message layer).                           *)
(* Contract state: stopSet, stopSince, stopUntil, banned (+ seq, a ghost   *)
(* instance counter; with BindWd / BindVoid = "seq" it is a storage field) *)
(* Messages (BLS components are public: anyone may aggregate and submit    *)
(* any subset of the signatures that exist; attacker seats sign anything): *)
(*   stop       [m, issuedAt]              valid for ISSUE_W after issuedAt*)
(*   withdraw   [m, bind]   BindWd   = "since" (v6: (k, stopSince))        *)
(*                                   | "hash" (stopSetHash) | "seq"        *)
(*   void       [m, bind]   BindVoid = "hash" (v6) | "since" | "seq"       *)
(* Every honest message carries a ghost: the stop instance it was signed   *)
(* for.  replay := a withdraw / void is accepted with an honest signature  *)
(* that was signed for another instance.                                   *)
(* Ban = FALSE is the negative control "a withdrawer is not banned".       *)
(* Time: ticks; several transactions may land in one tick (= one block).   *)
(* CoreV6WdSet2 = CoreV6WdSet + the AGE of a void signature (README K-2):  *)
(*   a void signature carries the tick at which it was signed; VoidW =     *)
(*   99: no expiry (v6 text: the resume message has no issuedAt); VoidW =  *)
(*   w: accepted only while now <= signedAt + w (candidate)                *)
(*   staleV := a stop that carries honest signatures is voided, while its  *)
(*   condition holds, with honest void signatures (necessarily signed at   *)
(*   an earlier tick, when the condition was false)                        *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, TLC

CONSTANTS Hon, Adv,        \* honest / attacker seats (model values; seats of one role are symmetric)
          T_STOP, MAJ, TMAX, TTL, ISSUE_W, GRACE, MaxInst, Ban, BindWd, BindVoid,
          CountInv, \* TRUE: keep the two observation counters ninv / nextra (they multiply the state space)
          VoidW,    \* void signatures expire after VoidW ticks (99 = never)
          SignLag   \* TRUE: honest seats sign a withdrawal / void only for a stop created in an EARLIER block
                    \* (they act on confirmed state); FALSE also covers a re-organised block with the same timestamp

Seats  == Hon \cup Adv
Sym    == Permutations(Hon) \cup Permutations(Adv)
VARIABLES now, cond, stopSet, since, until, banned, seq,
          sSig,      \* honest stop signatures: [Hon -> -1 .. TMAX] latest issuedAt (-1 = none usable)
          wSig,      \* honest withdraw signatures {[m, b, i]}
          vSig,      \* honest void signatures {[m, b, i]}
          left,      \* ghost: seats that left by withdrawal in the current instance or earlier in this epoch
          usedW,     \* ghost: withdraw signatures that already took effect once
          replay,    \* ghost: a WITHDRAW signature took effect twice or on an instance it was not signed for
          replayV,   \* ghost: a VOID signature took effect on an instance it was not signed for
          staleV,    \* ghost: see header
          harm, rejoin, ninv, nextra
vars == <<now, cond, stopSet, since, until, banned, seq, sSig, wSig, vSig, left, usedW, replay, replayV, staleV, harm, rejoin, ninv, nextra>>

InEff == until > now
\* garbage collection (sound: stopSet never contains a banned seat, InvBanned): a withdraw signature of a banned
\* seat and a void signature bound to a set that contains a banned seat can never be accepted again
GCw(ws, bn) == {x \in ws : x.m \notin bn}
GCv(vs, bn) == IF BindVoid = "hash" THEN {x \in vs : x.b[1] \cap bn = {}} ELSE vs
BW == IF BindWd = "since" THEN <<since>> ELSE IF BindWd = "seq" THEN <<seq>> ELSE <<stopSet>>
BV == IF BindVoid = "since" THEN <<since>> ELSE IF BindVoid = "seq" THEN <<seq>> ELSE <<stopSet>>
\* honest signatures collected for the CURRENT instance that the present binding still accepts / no longer accepts
LiveW == {x \in wSig : x.i = seq /\ x.b = BW}
LiveV == {x \in vSig : x.i = seq /\ x.b = BV}

Init == /\ now = 0 /\ cond \in BOOLEAN /\ stopSet = {} /\ since = 0 /\ until = 0 /\ banned = {} /\ seq = 0
        /\ sSig = [m \in Hon |-> -1] /\ wSig = {} /\ vSig = {} /\ left = {}
        /\ usedW = {} /\ replay = FALSE /\ replayV = FALSE /\ staleV = FALSE /\ harm = FALSE /\ rejoin = FALSE /\ ninv = 0 /\ nextra = 0

\* state-space reductions of round 4 (README R4-2 (4)): the condition changes only with the tick; a stop signature that
\* has left the issue window is forgotten; honest seats of one class sign together (more signatures only give the
\* submitter more choices: every violation found with seat-by-seat signing is found with class signing)
Tick == /\ now < TMAX /\ now' = now + 1
        /\ cond' \in BOOLEAN
        /\ sSig' = [m \in Hon |-> IF sSig[m] < now + 1 - ISSUE_W THEN -1 ELSE sSig[m]]
        /\ UNCHANGED <<stopSet, since, until, banned, seq, wSig, vSig, left, usedW, replay, replayV, staleV, harm, rejoin, ninv, nextra>>

\* honest seat signs a stop message while its condition holds (never when banned: the node knows the contract)
HSignStop == /\ cond /\ (\E m \in Hon \ banned : sSig[m] # now)
             /\ sSig' = [m \in Hon |-> IF m \notin banned THEN now ELSE sSig[m]]
                /\ UNCHANGED <<now, cond, stopSet, since, until, banned, seq, wSig, vSig, left, usedW, replay, replayV, staleV, harm, rejoin, ninv, nextra>>

\* number of honest signatures for the current instance that a set change invalidates
Inval(ss2, since2, seq2) ==
  LET bw2 == IF BindWd = "since" THEN <<since2>> ELSE IF BindWd = "seq" THEN <<seq2>> ELSE <<ss2>>
      bv2 == IF BindVoid = "since" THEN <<since2>> ELSE IF BindVoid = "seq" THEN <<seq2>> ELSE <<ss2>>
  IN  seq2 = seq /\ ((LiveW # {} /\ bw2 # BW) \/ (LiveV # {} /\ bv2 # BV))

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
         /\ ninv' = IF CountInv /\ ~fresh /\ Inval(ss2, since, seq) THEN ninv + 1 ELSE ninv
         /\ UNCHANGED <<nextra>>
  /\ UNCHANGED <<now, cond, banned, sSig, wSig, vSig, left, usedW, replay, replayV, staleV, harm>>

\* RESUME-4: an honest signer signs the withdrawal of the current stop once its condition is gone
HSignWd == /\ InEff /\ ~cond /\ (SignLag => now > since)
           /\ LET new == {[m |-> m, b |-> BW, i |-> seq] : m \in Hon \cap stopSet} IN
              /\ ~(new \subseteq wSig) /\ wSig' = wSig \cup new
              /\ UNCHANGED <<now, cond, stopSet, since, until, banned, seq, sSig, vSig, left, usedW, replay, replayV, staleV, harm, rejoin, ninv, nextra>>

\* resume(c, i, R), withdraw branch (PARTIAL)
SubmitWd(R) ==
  /\ InEff /\ R # {} /\ R \subseteq stopSet
  /\ \A m \in R \cap Hon : \E x \in wSig : x.m = m /\ x.b = BW
  /\ LET rest  == stopSet \ R
         ends  == Cardinality(rest) < T_STOP
         bn2   == (IF Ban THEN banned \cup R ELSE banned) \cup (IF ends THEN rest ELSE {})
         ss2   == IF ends THEN {} ELSE rest
     IN  /\ stopSet' = ss2
         /\ banned' = bn2
         /\ until' = IF ends THEN (IF now < since + GRACE THEN 0 ELSE now) ELSE until
         /\ left' = left \cup R
         /\ LET rp == \E m \in R \cap Hon : ~(\E x \in wSig \ usedW : x.m = m /\ x.b = BW /\ x.i = seq)
            IN  /\ replay' = (replay \/ rp)
                /\ harm' = (harm \/ (rp /\ cond))          \* an honest signer is removed against its present will
         /\ usedW' = GCw(usedW \cup {x \in wSig : x.m \in R /\ x.b = BW /\ x.i = seq}, bn2)
         /\ wSig' = GCw(wSig, bn2) /\ vSig' = GCv(vSig, bn2)
         /\ ninv' = IF CountInv /\ ~ends /\ R \subseteq Adv /\ Inval(ss2, since, seq) THEN ninv + 1 ELSE ninv
         \* honest batches invalidating each other's collected signatures (binding "hash")
         /\ nextra' = IF CountInv /\ ~ends /\ ~(R \subseteq Adv) /\ Inval(ss2, since, seq) THEN nextra + 1 ELSE nextra
  /\ UNCHANGED <<now, cond, since, seq, sSig, rejoin, replayV, staleV>>

\* RESUME-1: an honest seat outside stopSet signs the same-epoch void once the condition is gone
HSignVoid == /\ InEff /\ ~cond /\ (SignLag => now > since)
             /\ LET new == {[m |-> m, b |-> BV, i |-> seq, at |-> now] : m \in Hon \ stopSet} IN
                /\ ~(new \subseteq vSig) /\ vSig' = vSig \cup new
                /\ UNCHANGED <<now, cond, stopSet, since, until, banned, seq, sSig, wSig, left, usedW, replay, replayV, staleV, harm, rejoin, ninv, nextra>>

\* resume(c, i, R), void branch
SubmitVoid(R) ==
  /\ InEff /\ R \cap stopSet = {} /\ Cardinality(R) > Cardinality(stopSet) /\ Cardinality(R) >= MAJ
  /\ \A m \in R \cap Hon : \E x \in vSig : x.m = m /\ x.b = BV /\ now <= x.at + VoidW
  /\ banned' = banned \cup stopSet /\ stopSet' = {} /\ until' = 0
  /\ wSig' = GCw(wSig, banned \cup stopSet) /\ vSig' = GCv(vSig, banned \cup stopSet) /\ usedW' = GCw(usedW, banned \cup stopSet)
  /\ LET rp == \E m \in R \cap Hon : ~(\E x \in vSig : x.m = m /\ x.b = BV /\ x.i = seq /\ now <= x.at + VoidW)
     IN  /\ replayV' = (replayV \/ rp)
         /\ staleV' = (staleV \/ (cond /\ stopSet \cap Hon # {} /\ R \cap Hon # {}))
         \* harm: a stop that carries honest signatures is voided with stale void signatures while its condition holds
         /\ harm' = (harm \/ (rp /\ cond /\ stopSet \cap Hon # {}))
  /\ UNCHANGED <<now, cond, since, seq, sSig, left, replay, rejoin, ninv, nextra>>

Next == \/ Tick
        \/ HSignStop \/ HSignWd \/ HSignVoid
        \/ \E S \in SUBSET Seats : \E at \in {now - 1, now} : SubmitStop(S, at)
        \/ \E R \in SUBSET Seats : SubmitWd(R) \/ SubmitVoid(R)
Spec == Init /\ [][Next]_vars

TypeOK == stopSet \subseteq Seats /\ banned \subseteq Seats /\ seq \in 0..MaxInst
\* C.1 #3
InvNoReplay == ~replay
\* the same for void signatures (the text claims it for the stopSetHash binding)
InvNoReplayV == ~replayV
\* README K-2: a void signature given when the reason was false is not usable after the reason has come back
InvNoStaleVoid == ~staleV
InvNoHarm   == ~harm
\* C.1 #2: a seat that left by withdrawal is never inside stopSet again in this epoch
InvNoRejoin == ~rejoin /\ (Ban => stopSet \cap left = {})
\* contract sanity
InvBanned   == InEff => stopSet \cap banned = {}
InvQuorum   == InEff => Cardinality(stopSet) >= T_STOP
\* C.1 #4 (observation): invalidations of collected honest signatures by the adversary's joins / partial leaves
TrackInv  == IF ninv > TLCGet(1) THEN TLCSet(1, ninv) /\ PrintT(<<"NEWINVAL", ninv>>) ELSE TRUE
TrackXtra == IF nextra > TLCGet(2) THEN TLCSet(2, nextra) /\ PrintT(<<"NEWSELFINVAL", nextra>>) ELSE TRUE
=============================================================================
