------------------------------- MODULE CoreV4L -------------------------------
(***************************************************************************)
(* ES-D3 v6 6.3 item 14 (criterion L, gbc_liveness_gate) in isolation.     *)
(* One step = 12 h; W = 14 steps (7 d), C = 7 steps (3.5 d).               *)
(* A captured D1 chooses in every step whether the chain really produces   *)
(* blocks ("active").  What an honest D2 member credits as presence:       *)
(*   Rule = "none"   : no item 14 (v3 / D3 v5): signs whenever a checkpoint*)
(*                     block exists                                        *)
(*   Rule = "header" : item 14 without clause 3 (header times only): an    *)
(*                     active step may back-date blocks over the whole     *)
(*                     window                                              *)
(*   Rule = "anchor" : item 14 with clause 3 (first-seen anchoring): only  *)
(*                     the interior of the segment that ends with a timely *)
(*                     checkpoint block can be back-dated, <= 100 x G =    *)
(*                     16.7 h, i.e. an active step also credits the step   *)
(*                     before it (24 h >= 16.7 h: conservative)            *)
(* Sneak = FALSE removes the back-dating of a segment interior altogether  *)
(* (what D3 v6 note 4 calls "at most one segment").                        *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, TLC

CONSTANTS Rule, Sneak, RealMin

VARIABLES real, run, bad, late
vars == <<real, run, bad, late>>

W == 14
C == 7

Init == real = [i \in 1..W |-> TRUE] /\ run = W /\ bad = FALSE /\ late = FALSE

Step(p) ==
  LET win == [i \in 1..W |-> IF i = 1 THEN p ELSE real[i - 1]]
      realCov == Cardinality({i \in 1..W : win[i]})
      cred(i) == IF Rule = "header" THEN p
                 ELSE win[i] \/ (Sneak /\ i > 1 /\ win[i - 1])
      cover == Cardinality({i \in 1..W : cred(i)})
      pass == p /\ (Rule = "none" \/ cover >= C)
      run1 == IF p THEN (IF run < W THEN run + 1 ELSE W) ELSE 0
  IN  /\ real' = win
      /\ run' = run1
      /\ bad' = (bad \/ (pass /\ realCov < RealMin))
      \* honest-side sanity: C consecutive really present steps always give Pass (bridge resumes <= 3.5 d
      \* after the chain does), and a window with <= W - C absent steps never defers
      /\ late' = (late \/ (Rule # "none" /\ p /\ ~pass /\ (run1 >= C \/ realCov >= C)))

Next == \E p \in BOOLEAN : Step(p)
Spec == Init /\ [][Next]_vars

\* an honest signature implies >= RealMin really active steps among the last 14
InvL    == ~bad
InvResume == ~late
=============================================================================
