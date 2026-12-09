------------------------------ MODULE CoreV9Dual ------------------------------
(***************************************************************************)
(* ROUND 7.  ES-D11-CORE v9 4.6.7 / I-52, appendix C.2 #13 (part): the     *)
(* two-layer witness gate of ONE shard, one step = one balance window.     *)
(* Each window has one checkpoint entry; a layer (E = expert witness, G =  *)
(* guardian recheck) can sign a digest of it: "t" (the committed state) or *)
(* "f" (a forged one).  A honest layer signs "t" while its installed set   *)
(* is inside its validity (TTL windows); the layer AdvLayer is captured to *)
(* its threshold: it signs any subset of {t, f}, or nothing.  AdvLayer =    *)
(* "off": nobody is captured, but before the re-pin a layer may be offline. *)
(*   GateMode "v9"     consumed (matured) <=> ONE digest signed by both    *)
(*            "single" negative control: the E signature alone             *)
(*            "flags"  negative control: two per-entry flags witE / witG   *)
(*                     that are not bound to the same digest               *)
(* Both set chains advance in the same call as a matured entry.  After a   *)
(* stall the directed re-pin (D1 /\ D2, abstract; from RP windows of stall *)
(* on) installs RepinMode "both" sets (v9) or "Eonly" (negative control).  *)
(***************************************************************************)
EXTENDS Integers
CONSTANTS TTL, RP, TMAX, AdvLayer, GateMode, RepinMode
VARIABLES w, eSet, gSet, consumed, forged, stall, repinned, since
vars == <<w, eSet, gSet, consumed, forged, stall, repinned, since>>
Init == w = 0 /\ eSet = 0 /\ gSet = 0 /\ consumed = 0 /\ forged = FALSE /\ stall = 0 /\ repinned = FALSE /\ since = 0
Subs == {{}, {"t"}, {"f"}, {"t", "f"}}
Step(sE, sG, pick, rp) ==
  LET t   == w + 1
      eOK == t - eSet <= TTL
      gOK == t - gSet <= TTL
      sigE == IF ~eOK THEN {} ELSE IF AdvLayer = "E" THEN sE ELSE IF AdvLayer = "off" /\ ~repinned /\ sE = {} THEN {} ELSE {"t"}
      sigG == IF ~gOK THEN {} ELSE IF AdvLayer = "G" THEN sG ELSE IF AdvLayer = "off" /\ ~repinned /\ sG = {} THEN {} ELSE {"t"}
      can  == IF GateMode = "v9" THEN sigE \cap sigG
              ELSE IF GateMode = "single" THEN sigE
              ELSE (IF sigE # {} /\ sigG # {} THEN sigE \cup sigG ELSE {})
      mat  == can # {}
      dig  == IF pick \in can THEN pick ELSE CHOOSE d \in can : TRUE
      doRp == rp /\ ~mat /\ stall + 1 >= RP
  IN /\ w' = t
     /\ consumed' = (IF mat THEN consumed + 1 ELSE consumed)
     /\ forged' = (forged \/ (mat /\ dig = "f"))
     /\ stall' = (IF mat THEN 0 ELSE stall + 1)
     /\ eSet' = (IF mat \/ doRp THEN t ELSE eSet)
     /\ gSet' = (IF mat \/ (doRp /\ RepinMode = "both") THEN t ELSE gSet)
     /\ repinned' = (repinned \/ doRp)
     /\ since' = (IF doRp THEN 0 ELSE IF repinned /\ ~mat THEN since + 1 ELSE IF mat THEN 0 ELSE since)
Next == w < TMAX /\ \E sE \in Subs, sG \in Subs, pick \in {"t", "f"}, rp \in BOOLEAN : Step(sE, sG, pick, rp)
Spec == Init /\ [][Next]_vars
TypeOK == w \in 0..TMAX
\* I-52: with at most one layer captured no forged digest is ever consumed
InvDualGate == ~forged
\* the two set chains are installed together: the same validity
InvSetTtlPair == eSet = gSet
\* nobody captured (layers were offline): after a re-pin the next window matures (no "frozen with one layer restored")
InvNoFrozenDual == (AdvLayer = "off" /\ repinned) => since <= 1
\* liveness side of the conjunction (EXPECTED to fail with a captured layer: one layer alone can withhold = stall)
ProbeNoStall == stall <= TTL
=============================================================================
