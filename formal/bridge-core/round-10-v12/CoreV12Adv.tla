------------------------------ MODULE CoreV12Adv ------------------------------
(***************************************************************************)
(* ROUND 10 reviewer switch (C.2 #14): AdvMode "skip": a catch-up call moves both sets to the latest  *)
(* matured entry but shifts at most ADVMAX windows into the rings.         *)
(***************************************************************************)
(* ROUND 9 (C.2 #15; GR 9.4 #10; CORE 4.6 item 13 (b) v8 R7-L3).           *)
(* advanceSets of ONE shard: matured, directly witnessed entries c = 1, 2, *)
(* ... become known in ascending order (several may mature between two     *)
(* calls); a call processes at most ADVMAX of them.                        *)
(*   AdvMode "v8"     ascending, one by one; each entry installs BOTH sets *)
(*                    (baSets from PV-10, grSets from PV-12) and shifts    *)
(*                    its window into the n ring and the recheck ring      *)
(*           "latest" (v7) only the latest matured entry is processed      *)
(*           "split"  the two sets are advanced by separate calls          *)
(***************************************************************************)
EXTENDS Integers, Sequences, FiniteSets
CONSTANTS CMAX, ADVMAX, AdvMode
VARIABLES mat, eSet, gSet, ringE, ringG
vars == <<mat, eSet, gSet, ringE, ringG>>
Init == mat = 0 /\ eSet = 0 /\ gSet = 0 /\ ringE = <<>> /\ ringG = <<>>
Mature == mat < CMAX /\ mat' = mat + 1 /\ UNCHANGED <<eSet, gSet, ringE, ringG>>
RECURSIVE Upto(_, _)
Upto(a, b) == IF a > b THEN <<>> ELSE <<a>> \o Upto(a + 1, b)
Min(a, b) == IF a < b THEN a ELSE b
Advance ==
  \/ /\ AdvMode = "v8" /\ eSet < mat
     /\ LET hi == Min(mat, eSet + ADVMAX)
        IN eSet' = hi /\ gSet' = hi /\ ringE' = ringE \o Upto(eSet + 1, hi) /\ ringG' = ringG \o Upto(gSet + 1, hi)
     /\ UNCHANGED mat
  \/ /\ AdvMode = "latest" /\ eSet < mat
     /\ eSet' = mat /\ gSet' = mat /\ ringE' = Append(ringE, mat) /\ ringG' = Append(ringG, mat) /\ UNCHANGED mat
  \/ /\ AdvMode = "split" /\ eSet < mat
     /\ eSet' = Min(mat, eSet + ADVMAX) /\ ringE' = ringE \o Upto(eSet + 1, Min(mat, eSet + ADVMAX)) /\ UNCHANGED <<mat, gSet, ringG>>
  \/ /\ AdvMode = "split" /\ gSet < mat
     /\ gSet' = Min(mat, gSet + ADVMAX) /\ ringG' = ringG \o Upto(gSet + 1, Min(mat, gSet + ADVMAX)) /\ UNCHANGED <<mat, eSet, ringE>>
AdvSkip == /\ AdvMode = "skip" /\ eSet < mat
           /\ LET hi == Min(mat, eSet + ADVMAX)
              IN eSet' = mat /\ gSet' = mat /\ ringE' = ringE \o Upto(eSet + 1, hi) /\ ringG' = ringG \o Upto(gSet + 1, hi)
           /\ UNCHANGED mat
Next == Mature \/ Advance \/ AdvSkip
Spec == Init /\ [][Next]_vars
TypeOK == mat \in 0..CMAX /\ eSet \in 0..CMAX /\ gSet \in 0..CMAX
\* both sets advance together; the rings hold every processed window exactly once, in order (no window is lost)
InvAdvanceOrder == /\ eSet = gSet
                   /\ ringE = Upto(1, eSet) /\ ringG = Upto(1, gSet)
\* round 10, a per-step form of InvAdvanceOrder (not a transcription of the state invariant): every call moves both
\* sets by the same amount, appends exactly that many windows to both rings and never passes the matured entries
PAdvStep == [][(eSet' # eSet \/ gSet' # gSet) =>
                 (/\ eSet' = gSet' /\ eSet' > eSet /\ eSet' <= mat
                  /\ Len(ringE') - Len(ringE) = eSet' - eSet /\ Len(ringG') - Len(ringG) = gSet' - gSet
                  /\ \A i \in 1..Len(ringE') : ringE'[i] = i /\ ringG'[i] = i)]_vars
=============================================================================
