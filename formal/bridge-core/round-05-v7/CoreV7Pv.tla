------------------------------- MODULE CoreV7Pv -------------------------------
(***************************************************************************)
(* ES-D11-CORE v7 4.6.1 (list PV-0 .. PV-11, "every field read by a        *)
(* contract path is inside PV"), 4.6 item 10 (a), R6-L3.  Appendix C.3 #10 *)
(* InvPvBound.  One pending checkpoint entry whose public values the       *)
(* adversary may have forged (both proof systems broken): Forged = the set *)
(* of fields that differ from the true chain.  Honest witnesses (RBA-4)    *)
(* recompute every field covered by the signed pv_digest (Signed) and sign *)
(* only if none of them is forged; the adversary holds fewer than T* keys, *)
(* so the entry is consumed only if the honest members sign.               *)
(*   ReadEnable    fields read by a path that makes a funds action TRUE    *)
(*   ReadRestrict  fields read only as an additional "and" (queue-tail     *)
(*                 window root, close bits of the pending queue): exempt   *)
(***************************************************************************)
EXTENDS Integers, FiniteSets, TLC
CONSTANTS Fields, Signed, ReadEnable, ReadRestrict
VARIABLES forged, consumed
vars == <<forged, consumed>>
Init == forged \in SUBSET Fields /\ consumed = FALSE
Witness == ~consumed /\ forged \cap Signed = {} /\ consumed' = TRUE /\ UNCHANGED forged
Next == Witness \/ UNCHANGED vars
Spec == Init /\ [][Next]_vars
\* a consumed entry never has an enabling read of a value the witnesses did not sign as true
InvPvBound == consumed => (forged \cap ReadEnable = {})
\* static form of the gate: every enabling read is inside the signed preimage
InvReadInPv == ReadEnable \subseteq Signed
=============================================================================
