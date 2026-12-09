---------------------------- MODULE CoreV17Cursor ----------------------------
(***************************************************************************)
(* ROUND 13, added by the main session (ES-D3 v17 24): WHEN does the       *)
(* import cursor eth_import_cursor_v1 (ES-D11-CORE v17 10.4 (3)(c)) move?  *)
(* An Ethereum import has three legs: two FFG finality ZK proofs, the      *)
(* light client of the guardian bridge committee, and maturity (600        *)
(* blocks).  Abstraction: an import record r = (N_imp, real) is first      *)
(* ACCEPTED IN A BLOCK (the FFG proofs are verified there) and takes       *)
(* effect when the two other legs are there (Complete).                    *)
(*  CurMode "block": the cursor is set to N_imp at the in-block acceptance *)
(*  CurMode "all3" : the cursor is set to N_imp only when the import has   *)
(*                   passed ALL THREE legs (at Complete; N_imp is compared *)
(*                   with the cursor at that moment)                       *)
(* Real finalised Ethereum height: ethN = 0 .. NMAX.  FFGBroken: both      *)
(* proof systems accept a forged statement at the same time - the          *)
(* adversary gets one record with a fabricated N_imp = FAKE accepted in a  *)
(* block.  The honest guardian light client attests only real finalised    *)
(* states (GLCCap: it is captured as well - outside the premise).          *)
(* Mode "nocheck": in "all3" the comparison with the cursor is made only   *)
(* at the in-block acceptance, not again when the cursor is set.           *)
(* Mode "inorder": records take effect in the order of their acceptance.   *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, TLC
CONSTANTS NMAX, FAKE, MAT, ND, FFGBroken, GLCCap, CurMode, Mode
VARIABLES ethN, cur, pend, seq, ndone, nfake, lastEff, badOrder, fakeDone, afterFake, dropped
vars == <<ethN, cur, pend, seq, ndone, nfake, lastEff, badOrder, fakeDone, afterFake, dropped>>
M(x) == x \in Mode
Init == ethN = 0 /\ cur = 0 /\ pend = {} /\ seq = 0 /\ ndone = 0 /\ nfake = 0 /\ lastEff = 0 /\ badOrder = FALSE
        /\ fakeDone = FALSE /\ afterFake = FALSE /\ dropped = 0
EthTick == ethN < NMAX /\ ethN' = ethN + 1 /\ UNCHANGED <<cur, pend, seq, ndone, nfake, lastEff, badOrder, fakeDone, afterFake, dropped>>
\* an honest import of a real deposit / coverage fact / ForceQueue entry, based on a real finalised state n <= ethN
SubmitReal == /\ ndone + Cardinality({r \in pend : r.real}) < ND
              /\ \E n \in 0..ethN :
                   /\ n >= cur
                   /\ pend' = pend \cup {[n |-> n, real |-> TRUE, s |-> seq]} /\ seq' = seq + 1
                   /\ cur' = (IF CurMode = "block" THEN n ELSE cur)
              /\ UNCHANGED <<ethN, ndone, nfake, lastEff, badOrder, fakeDone, afterFake, dropped>>
\* both FFG proofs forged: a record with a fabricated height is accepted in a block
SubmitFake == /\ FFGBroken /\ nfake < 1 /\ FAKE >= cur
              /\ pend' = pend \cup {[n |-> FAKE, real |-> FALSE, s |-> seq]} /\ seq' = seq + 1 /\ nfake' = 1
              /\ cur' = (IF CurMode = "block" THEN FAKE ELSE cur)
              /\ UNCHANGED <<ethN, ndone, lastEff, badOrder, fakeDone, afterFake, dropped>>
Glc(r) == GLCCap \/ (r.real /\ r.n <= ethN)
Mat(r) == r.real => ethN >= r.n + MAT
First(r) == \A q \in pend : q.s >= r.s
Complete == \E r \in pend :
              /\ Glc(r) /\ Mat(r) /\ (M("inorder") => First(r))
              /\ (CurMode = "block" \/ M("nocheck") \/ r.n >= cur)
              /\ pend' = pend \ {r}
              /\ cur' = (IF CurMode = "all3" THEN r.n ELSE cur)
              /\ ndone' = (IF r.real THEN ndone + 1 ELSE ndone)
              /\ fakeDone' = (fakeDone \/ ~r.real)
              /\ afterFake' = (afterFake \/ (r.real /\ nfake = 1))
              /\ badOrder' = (badOrder \/ r.n < lastEff) /\ lastEff' = r.n
              /\ UNCHANGED <<ethN, seq, nfake, dropped>>
\* "all3": a record that is older than the cursor when its legs are complete is void (it can be submitted again)
Drop == \E r \in pend : /\ CurMode = "all3" /\ ~M("nocheck") /\ r.n < cur
                        /\ pend' = pend \ {r} /\ dropped' = (IF dropped < 2 THEN dropped + 1 ELSE dropped)
                        /\ UNCHANGED <<ethN, cur, seq, ndone, nfake, lastEff, badOrder, fakeDone, afterFake>>
Next == EthTick \/ SubmitReal \/ SubmitFake \/ Complete \/ Drop
Spec == Init /\ [][Next]_vars
TypeOK == ethN \in 0..NMAX /\ ndone \in 0..ND
\* liveness as an invariant: an honest import based on the newest finalised state is acceptable (cursor not ahead of it)
InvCursorReachable == cur <= ethN
\* safety of both variants: a fabricated import never takes effect (premise: honest guardian light client)
InvNoFakeEffect == ~fakeDone
\* the purpose of the cursor: imports take effect on a non-decreasing sequence of basis heights
InvEffMono == ~badOrder
\* the cursor itself never goes back
CurMono == [][cur' >= cur]_vars
\* probes (violated = reachable)
ProbeNoImportAfterFake == ~afterFake
ProbeNotAllDone == ndone < ND
=============================================================================
