---------------------------- MODULE CoreV18CursorK ---------------------------
(***************************************************************************)
(* ROUND 13, takeover V248.  CoreV18Cursor + DEDUP KEYS (ES-D3 v18 19 #54, *)
(* 24 #3a "the forged import carries the key of a real record").           *)
(* Every real Ethereum fact has a key j in 1..ND (deposit number,          *)
(* (reg, s, seq), forced-request number); doneKeys = keys consumed.  The   *)
(* forged record carries key FKEY (0: a key of its own).                   *)
(*  default      : the key is consumed only when the record TAKES EFFECT;  *)
(*                 several in-transit records may carry the same key; a    *)
(*                 usable record whose key is already consumed is ignored  *)
(*                 (it still moves the cursor - D3 v18 19 #55 as proposed) *)
(*  Mode "key_accept": the key is occupied at the in-block acceptance - a  *)
(*                 record whose key is carried by an in-transit record (or *)
(*                 is consumed) is refused.                                *)
(* ndone = Cardinality(doneKeys).                                          *)
(***************************************************************************)
(***************************************************************************)
(* ROUND 13, takeover V248 (2026-12-05).  CoreV17Cursor (V149) extended to *)
(* the wording of ES-D11-CORE v18 10.4 (3)(c) and appendix C.2 #3a:        *)
(*  - a record is ACCEPTED IN A BLOCK (FFG leg), becomes USABLE when the   *)
(*    other two legs are there (action Ready: guardian witness + maturity; *)
(*    the moment is chosen freely once both hold, so that the order of     *)
(*    usability may be inverted w.r.t. the order of the basis heights),    *)
(*    and takes effect / is voided at that point (Complete / Drop).        *)
(*  - SW: Ethereum height of the executeHot that replaced the predecessor  *)
(*    registry.  A record with basis n < SW was proved against a state in  *)
(*    which the PREDECESSOR is currentReg.  staleEff: such a record took   *)
(*    effect after a record with basis >= SW had taken effect              *)
(*    (InvNoStaleRegFact of appendix C.2 #3a).                             *)
(*  - newAfter: a real record SUBMITTED after the forged one took effect   *)
(*    (sharper than afterFake of CoreV17Cursor, which is also set by       *)
(*    records that were in transit when the forged one was accepted).      *)
(*  - liveness as a temporal property: FairSpec (weak fairness of the      *)
(*    honest pipeline: EthTick, SubmitReal, Ready, Complete, Drop; the     *)
(*    forged submission is NOT fair) and PImportLive == <>(ndone = ND).    *)
(*    Mode "room": a real import is based on a height n <= NMAX - MAT (its *)
(*    maturity lies inside the horizon; without it the bounded horizon     *)
(*    alone would violate the property).                                   *)
(*  CurMode "block": cursor := N_imp at the in-block acceptance (v17 text) *)
(*  CurMode "all3" : cursor := N_imp only when the record becomes usable;  *)
(*                   N_imp >= cursor is checked at acceptance AND again at *)
(*                   that moment; a record below the cursor is void (v18)  *)
(*  Mode "nocheck": "all3" without the re-check at usability               *)
(*  Mode "inorder": records take effect in the order of their acceptance   *)
(*  Mode "sorted" : v18 (iii) - among the records usable at the same time  *)
(*                  the one with the smallest N_imp is processed first     *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, TLC
CONSTANTS NMAX, FAKE, MAT, ND, FFGBroken, GLCCap, CurMode, Mode, SW, FKEY
VARIABLES ethN, cur, pend, seq, doneKeys, nfake, lastEff, badOrder, fakeDone, newAfter, dropped, staleEff
vars == <<ethN, cur, pend, seq, doneKeys, nfake, lastEff, badOrder, fakeDone, newAfter, dropped, staleEff>>
M(x) == x \in Mode
ndone == Cardinality(doneKeys)
Init == ethN = 0 /\ cur = 0 /\ pend = {} /\ seq = 0 /\ doneKeys = {} /\ nfake = 0 /\ lastEff = 0 /\ badOrder = FALSE
        /\ fakeDone = FALSE /\ newAfter = FALSE /\ dropped = 0 /\ staleEff = FALSE
EthTick == ethN < NMAX /\ ethN' = ethN + 1 /\ UNCHANGED <<cur, pend, seq, doneKeys, nfake, lastEff, badOrder, fakeDone, newAfter, dropped, staleEff>>
\* an honest import of a real deposit / coverage fact / ForceQueue entry, based on a real finalised state n <= ethN
SubmitReal == \E j \in 1..ND :
              /\ j \notin doneKeys /\ ~\E r \in pend : r.real /\ r.key = j
              /\ (M("key_accept") => ~\E r \in pend : r.key = j)
              /\ \E n \in 0..ethN :
                   /\ n >= cur /\ (M("room") => n <= NMAX - MAT)
                   /\ pend' = pend \cup {[n |-> n, real |-> TRUE, s |-> seq, af |-> (nfake = 1), rdy |-> FALSE, key |-> j]} /\ seq' = seq + 1
                   /\ cur' = (IF CurMode = "block" THEN n ELSE cur)
              /\ UNCHANGED <<ethN, doneKeys, nfake, lastEff, badOrder, fakeDone, newAfter, dropped, staleEff>>
\* both FFG proofs forged: a record with a fabricated height is accepted in a block
SubmitFake == /\ FFGBroken /\ nfake < 1 /\ FAKE >= cur
              /\ (M("key_accept") => (FKEY \notin doneKeys /\ ~\E r \in pend : r.key = FKEY))
              /\ pend' = pend \cup {[n |-> FAKE, real |-> FALSE, s |-> seq, af |-> FALSE, rdy |-> FALSE, key |-> FKEY]} /\ seq' = seq + 1 /\ nfake' = 1
              /\ cur' = (IF CurMode = "block" THEN FAKE ELSE cur)
              /\ UNCHANGED <<ethN, doneKeys, lastEff, badOrder, fakeDone, newAfter, dropped, staleEff>>
Glc(r) == GLCCap \/ (r.real /\ r.n <= ethN)
Mat(r) == r.real => ethN >= r.n + MAT
\* the record satisfies eth_fact_usable (guardian witness reached + matured): from now on it is "usable"
Ready == \E r \in pend : /\ ~r.rdy /\ Glc(r) /\ Mat(r)
                         /\ pend' = (pend \ {r}) \cup {[r EXCEPT !.rdy = TRUE]}
                         /\ UNCHANGED <<ethN, cur, seq, doneKeys, nfake, lastEff, badOrder, fakeDone, newAfter, dropped, staleEff>>
Usable == {r \in pend : r.rdy}
First(r) == \A q \in pend : q.s >= r.s
Least(r) == \A q \in Usable : q.n >= r.n
Complete == \E r \in Usable :
              /\ (M("inorder") => First(r)) /\ (M("sorted") => Least(r))
              /\ (CurMode = "block" \/ M("nocheck") \/ r.n >= cur)
              /\ pend' = pend \ {r}
              /\ cur' = (IF CurMode = "all3" THEN r.n ELSE cur)
              /\ doneKeys' = (IF r.real THEN doneKeys \cup {r.key} ELSE doneKeys)
              /\ fakeDone' = (fakeDone \/ ~r.real)
              /\ newAfter' = (newAfter \/ (r.real /\ r.af))
              /\ badOrder' = (badOrder \/ r.n < lastEff) /\ lastEff' = r.n
              /\ staleEff' = (staleEff \/ (r.real /\ r.n < SW /\ lastEff >= SW))
              /\ UNCHANGED <<ethN, seq, nfake, dropped>>
\* "all3": a record that is older than the cursor when it becomes usable is void (its Ethereum fact can be imported again)
Drop == \E r \in Usable : /\ CurMode = "all3" /\ ~M("nocheck") /\ r.n < cur /\ (M("sorted") => Least(r))
                          /\ pend' = pend \ {r} /\ dropped' = (IF dropped < 2 THEN dropped + 1 ELSE dropped)
                          /\ UNCHANGED <<ethN, cur, seq, doneKeys, nfake, lastEff, badOrder, fakeDone, newAfter, staleEff>>
Next == EthTick \/ SubmitReal \/ SubmitFake \/ Ready \/ Complete \/ Drop
Spec == Init /\ [][Next]_vars
FairSpec == Spec /\ WF_vars(EthTick) /\ WF_vars(SubmitReal) /\ WF_vars(Ready) /\ WF_vars(Complete) /\ WF_vars(Drop)
TypeOK == ethN \in 0..NMAX /\ doneKeys \subseteq 1..ND
\* an honest import based on the newest finalised state is acceptable (cursor not ahead of it)
InvCursorReachable == cur <= ethN
\* a fabricated import never takes effect (premise: honest guardian light client)
InvNoFakeEffect == ~fakeDone
\* imports take effect on a non-decreasing sequence of basis heights
InvEffMono == ~badOrder
\* no fact proved against a pre-swap state (predecessor = currentReg) takes effect once a post-swap import has taken effect
InvNoStaleRegFact == ~staleEff
CurMono == [][cur' >= cur]_vars
\* liveness (FairSpec): every real import eventually takes effect - forged record or not
PImportLive == <>(ndone = ND)
\* probes (violated = reachable)
ProbeNoNewAfterFake == ~newAfter
ProbeNotAllDone == ndone < ND
ProbeNoDrop == dropped = 0
=============================================================================
