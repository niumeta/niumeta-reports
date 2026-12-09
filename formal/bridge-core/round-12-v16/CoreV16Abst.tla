----------------------------- MODULE CoreV16Abst -----------------------------
(***************************************************************************)
(* ROUND 12, appendix C.5 (observation, v15): NiuMeta feature 253          *)
(* ParentHeaderUnknownAbstain in the cold-restart configuration - what it  *)
(* costs block production.  Abstraction of f-253 / the liveness spec V2.33 *)
(* 8 #9; NOT a model of the consensus protocol.                            *)
(* N seats, T of them finalise a block; BYZ Byzantine seats.  After a mass *)
(* cold restart a seat either has the header-time record of the final      *)
(* parent block (has) or not.  One step = one 6 s round, proposer round    *)
(* robin.  A proposal has a header time that is before the parent's (back) *)
(* or not.  A honest proposer WITH the record never proposes back; one     *)
(* WITHOUT it can (its clock may be slow); a Byzantine one as it likes.    *)
(*  F253 = FALSE (old rule): a seat without the record skips the check and *)
(*   signs; a seat with it refuses a back block.                           *)
(*  F253 = TRUE: a seat without the record abstains and does not propose;  *)
(*   it fetches the head header (local witness header store, then guardian *)
(*   HeaderPackageRange): the record arrives FMIN..FMAX rounds later if a  *)
(*   source exists (Src), never otherwise.                                 *)
(* Byzantine seats sign a back block and withhold on a good one (worst for *)
(* both properties).  The run ends with the first finalised block.         *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, TLC
CONSTANTS N, T, BYZ, F253, FMIN, FMAX, Src, RMAX, KLACK
VARIABLES r, has, fl, fin, empties
vars == <<r, has, fl, fin, empties>>
Seats == 0..(N - 1)
Byz == 0..(BYZ - 1)
Hon == Seats \ Byz
Init == /\ r = 0 /\ fin = "none" /\ empties = 0
        /\ has \in {S \in SUBSET Hon : Cardinality(Hon \ S) \in KLACK}
        /\ fl \in [Hon -> (IF F253 /\ Src THEN FMIN..FMAX ELSE {-1})]
Round == /\ fin = "none" /\ r < RMAX
         /\ LET p == r % N
                canProp == p \in Byz \/ p \in has \/ ~F253
            IN \E back \in (IF ~canProp THEN {FALSE} ELSE IF p \in Byz \/ p \notin has THEN BOOLEAN ELSE {FALSE}) :
                 LET yes == IF ~canProp THEN 0
                            ELSE IF back THEN BYZ + (IF F253 THEN 0 ELSE Cardinality(Hon \ has))
                            ELSE Cardinality(has) + (IF F253 THEN 0 ELSE Cardinality(Hon \ has))
                 IN /\ fin' = (IF yes >= T THEN (IF back THEN "back" ELSE "good") ELSE "none")
                    /\ empties' = (IF yes >= T THEN empties ELSE empties + 1)
         /\ r' = r + 1
         \* the fetch (feature 253): a record arrives when its countdown ends
         /\ fl' = [i \in Hon |-> IF i \notin has /\ fl[i] > 0 THEN fl[i] - 1 ELSE fl[i]]
         /\ has' = has \cup {i \in Hon : i \notin has /\ fl[i] \in {0, 1}}
Next == Round
Spec == Init /\ [][Next]_vars
TypeOK == r \in 0..RMAX /\ fin \in {"none", "good", "back"}
\* no block whose header time goes back is finalised
InvNoBackFinal == fin # "back"
\* rounds without a finalised block (abstentions + skipped proposals)
TrackAbst == IF empties > TLCGet(1) THEN TLCSet(1, empties) /\ PrintT(<<"NEWEMPTY", empties>>) ELSE TRUE
=============================================================================
