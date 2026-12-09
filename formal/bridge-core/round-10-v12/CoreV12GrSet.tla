------------------------------ MODULE CoreV12GrSet ------------------------------
(***************************************************************************)
(* ROUND 10 reviewer switch (C.2 #14): DrawMode "stale": eligibility as of the snapshot (a cell blanked  *)
(* after the snapshot is still drawn).                                     *)
(***************************************************************************)
(* ROUND 9 (C.2 #15; GR 9.4 #9; CORE 4.6.7.2 / I-56): the recheck index of *)
(* ONE shard and the per-window draw.  One step = one window.              *)
(*   index: cells 1..len, append only; a cell is "ok" or "empty" (exit =   *)
(*     blank, never moved, never reused); regW[i] = window of entry,       *)
(*     blankW[i] = window of blanking (0 = not blanked).                   *)
(*   snapshot: slen[r] = len at the end of window r.                       *)
(*   draw for window r + 1 (at the end of window r): L = slen[r - AGE]     *)
(*     (GR_KEY_MIN_AGE; 0 before), eligible = cells <= L that are "ok"     *)
(*     now; at most SETMAX: all of them; otherwise positions p_j =         *)
(*     seed_j mod L for j < J, in that order, eligible and not yet taken,  *)
(*     until SETMAX.  The seed is any function (it is fixed by the beacon; *)
(*     the model checks every seed).                                       *)
(* Per window anybody registers up to REGMAX new cells and blanks any of   *)
(* his cells (the model lets ANY cell be blanked: superset).               *)
(* Mutations: DrawMode "live" (L = current length), IndexMode "reuse" (a   *)
(* blanked cell number is given to the next registrant).                   *)
(***************************************************************************)
EXTENDS Integers, Sequences, FiniteSets
CONSTANTS CAP, RMAX, AGE, SETMAX, J, REGMAX, BMAX, G0, DrawMode, IndexMode
VARIABLES r, len, regW, blankW, slen, mem, lateIn, lostBase, moved
vars == <<r, len, regW, blankW, slen, mem, lateIn, lostBase, moved>>
Cells == 1..CAP
Init == /\ r = 0 /\ len = G0 /\ regW = [i \in Cells |-> 0] /\ blankW = [i \in Cells |-> 0]
        /\ slen = <<>> /\ mem = {} /\ lateIn = FALSE /\ lostBase = FALSE /\ moved = FALSE
RECURSIVE Pick(_, _, _, _)
\* first SETMAX distinct eligible positions of the draw sequence p (from index j on), acc = taken so far
Pick(p, j, el, acc) == IF j > Len(p) \/ Cardinality(acc) >= SETMAX THEN acc
                       ELSE Pick(p, j + 1, el, IF p[j] \in el THEN acc \cup {p[j]} ELSE acc)
Sel(L, seed, el) == IF Cardinality(el) <= SETMAX THEN el
                    ELSE Pick([j \in 1..J |-> ((seed[j] - 1) % L) + 1], 1, el, {})
Step(nreg, blanks, seed) ==
  LET t     == r + 1
      \* registrations of this window: fresh cell numbers, or (mutation) reused blanked numbers first
      freeR == IF IndexMode = "reuse" THEN {i \in 1..len : blankW[i] # 0} ELSE {}
      reuse == IF nreg > 0 /\ freeR # {} THEN {CHOOSE i \in freeR : \A k \in freeR : i <= k} ELSE {}
      fresh == IF reuse # {} THEN nreg - 1 ELSE nreg
      len2  == len + fresh
      regW2 == [i \in Cells |-> IF i \in reuse \/ (i > len /\ i <= len2) THEN t ELSE regW[i]]
      bl1   == [i \in Cells |-> IF i \in reuse THEN 0 ELSE blankW[i]]
      bl2   == [i \in Cells |-> IF i \in blanks /\ i <= len2 /\ bl1[i] = 0 THEN t ELSE bl1[i]]
      sl2   == Append(slen, len2)
      snapW == t - AGE
      L     == IF DrawMode = "live" THEN len2 ELSE IF snapW < 1 THEN G0 ELSE sl2[snapW]
      okNow == {i \in 1..L : IF DrawMode = "stale" THEN (bl2[i] = 0 \/ bl2[i] > snapW) ELSE bl2[i] = 0}
      \* what was eligible at the snapshot itself (nothing after it applied)
      okSnap == {i \in 1..L : regW2[i] <= (IF snapW < 0 THEN 0 ELSE snapW) /\ (bl2[i] = 0 \/ bl2[i] > snapW)}
      act   == Sel(L, seed, okNow)
      base  == Sel(L, seed, okSnap)
  IN /\ len2 <= CAP
     /\ r' = t /\ len' = len2 /\ regW' = regW2 /\ blankW' = bl2 /\ slen' = sl2 /\ mem' = act
     \* a member that entered the index after the snapshot
     /\ lateIn' = (lateIn \/ \E i \in act : regW2[i] > (IF snapW < 0 THEN 0 ELSE snapW))
     \* a member of the snapshot-time selection that is still eligible was pushed out
     /\ lostBase' = (lostBase \/ \E i \in base : i \in okNow /\ i \notin act)
     /\ moved' = (moved \/ \E i \in 1..len : regW2[i] # regW[i] \/ (blankW[i] # 0 /\ bl2[i] = 0))
Next == r < RMAX /\ \E nreg \in 0..REGMAX, blanks \in {b \in SUBSET Cells : Cardinality(b) <= BMAX}, seed \in [1..J -> Cells] : Step(nreg, blanks, seed)
Spec == Init /\ [][Next]_vars
TypeOK == r \in 0..RMAX /\ len \in 0..CAP /\ Cardinality(mem) <= SETMAX
\* GR 9.4 #9
InvIndexAppendOnly == ~moved
InvDrawFrozen == ~lateIn /\ ~lostBase
ProbeNoDraw == Cardinality(mem) < SETMAX
\* round 10: no blanked (exited / Draining) cell is a member of the drawn set
InvNoBlankMember == \A i \in mem : blankW[i] = 0
\* round 10, a form of "append only, never reused" that does not use the ghost: every cell counted in a past length
\* snapshot was registered no later than that snapshot
InvSnapCells == \A q \in 1..Len(slen) : \A i \in 1..slen[q] : regW[i] <= q
=============================================================================
