------------------------------ MODULE CoreV12GrBond ------------------------------
(***************************************************************************)
(* ROUND 10 reviewer switch (C.2 #14): UnbClock "time": the unbonding period is counted in header time   *)
(* only (not "blocks AND header time").  "both": CoreV11GrBond.            *)
(***************************************************************************)
(* ROUND 9 (C.2 #15; GR 9.4 #5 / #6; CORE 4.6.7.3 / 4.6.7.7, I-59,         *)
(* exception 83 / 85): ONE guardian m with a recheck key, day steps, the   *)
(* REAL constants.  Two clocks: now (Ethereum / wall day) and the NiuMeta  *)
(* chain (ht = header day of the last block, bh = number of produced       *)
(* days); the chain may halt (Tick without a block).                       *)
(*   m is drawn into the recheck set derived at a block (origin = header   *)
(*   day oT, block count oB) as long as it has not asked to leave          *)
(*   (Draining members are not drawn);  a directed re-pin installs a set   *)
(*   with origin tau* = the proposal block (it executes >= 21 d later; the *)
(*   validity is counted from tau*: same arithmetic, see Sign).           *)
(*   ONE tracked signature of m: accepted on Ethereum on day sa with       *)
(*   sa <= origin + TTLD (BA_SET_TTL 30 d; SigTTL = FALSE: no such check); *)
(*   its entry matures TP days later.                                      *)
(*   evidence EV-G against it: accepted in a block while header time -     *)
(*   origin <= EVH (33 d) OR block count - origin count <= EVH; acceptance *)
(*   freezes the stake (Freeze); the respond window is RESP (8 d, header   *)
(*   time); a honest m files its exoneration on the day of acceptance into *)
(*   the forced queue; block end order ExOrder "first" (due forced         *)
(*   exonerations are consumed before pending slashes execute) |           *)
(*   "slashFirst" (mutation).                                              *)
(*   unbond: UNB days of header time AND UNB days of blocks after the      *)
(*   later of the exit request and the last entry into a recheck set.      *)
(***************************************************************************)
EXTENDS Integers
CONSTANTS TTLD, EVH, RESP, UNB, TP, TMAX, OMAX, XMAX, HaltMay, MaxHalt, HonM, ExOrder, SigTTL, Freeze, UnbClock
VARIABLES now, ht, bh, halt, oT, oB, xT, xB, sa, sO, sOB, ev, exo, slashed, unlocked, frozen,
          matBad, evLate, tailBad, honSlash
vars == <<now, ht, bh, halt, oT, oB, xT, xB, sa, sO, sOB, ev, exo, slashed, unlocked, frozen,
          matBad, evLate, tailBad, honSlash>>
Init == /\ now = 0 /\ ht = 0 /\ bh = 0 /\ halt = 0 /\ oT = -1 /\ oB = -1 /\ xT = -1 /\ xB = -1
        /\ sa = -1 /\ sO = -1 /\ sOB = -1 /\ ev = -1 /\ exo = "none" /\ slashed = FALSE /\ unlocked = FALSE /\ frozen = FALSE
        /\ matBad = FALSE /\ evLate = FALSE /\ tailBad = FALSE /\ honSlash = FALSE
Max(a, b) == IF a > b THEN a ELSE b
\* m enters the recheck set derived at the current block (not after its exit request; not once unlocked = deregistered)
Enter == /\ xT = -1 /\ ~unlocked /\ sa = -1 /\ ht = now /\ ht <= OMAX /\ oT # ht
         /\ oT' = ht /\ oB' = bh
         /\ UNCHANGED <<now, ht, bh, halt, xT, xB, sa, sO, sOB, ev, exo, slashed, unlocked, frozen, matBad, evLate, tailBad, honSlash>>
ExitReq == /\ xT = -1 /\ ht = now /\ ht <= XMAX /\ xT' = ht /\ xB' = bh
           /\ UNCHANGED <<now, ht, bh, halt, oT, oB, sa, sO, sOB, ev, exo, slashed, unlocked, frozen, matBad, evLate, tailBad, honSlash>>
\* the tracked signature, by the set m entered last (origin oT).  A set installed by a directed re-pin has the same
\* arithmetic: its validity counts from tau* = the block that derived it, whenever the pin executes (4.6 item 13 (b))
Sign == /\ sa = -1 /\ oT # -1 /\ (SigTTL => now <= oT + TTLD)
        /\ sa' = now /\ sO' = oT /\ sOB' = oB
        /\ UNCHANGED <<now, ht, bh, halt, oT, oB, xT, xB, ev, exo, slashed, unlocked, frozen, matBad, evLate, tailBad, honSlash>>
\* evidence accepted in the current block
Evidence == /\ sa # -1 /\ ev = -1 /\ ht = now /\ now >= sa /\ (ht - sO <= EVH \/ bh - sOB <= EVH)
            /\ ev' = ht /\ frozen' = (Freeze /\ ~unlocked)
            /\ evLate' = (evLate \/ unlocked)
            /\ exo' = (IF HonM THEN "queued" ELSE exo)
            /\ UNCHANGED <<now, ht, bh, halt, oT, oB, xT, xB, sa, sO, sOB, slashed, unlocked, matBad, tailBad, honSlash>>
Tick(prod) ==
  LET n2  == now + 1
      h2  == IF prod THEN n2 ELSE ht
      b2  == IF prod THEN bh + 1 ELSE bh
      due == prod /\ ev # -1 /\ ~slashed /\ h2 >= ev + RESP
      exF == prod /\ exo = "queued" /\ ExOrder = "first"            \* forced exoneration consumed first in this block
      sl  == due /\ ~(exF \/ exo = "done")
      exo2 == IF prod /\ exo = "queued" THEN "done" ELSE exo
      base == Max(xT, oT)
      baseB == Max(xB, oB)
      unl == prod /\ xT # -1 /\ ~frozen /\ h2 - base >= UNB /\ (UnbClock = "time" \/ b2 - baseB >= UNB)
  IN /\ now' = n2 /\ ht' = h2 /\ bh' = b2 /\ halt' = (IF prod THEN halt ELSE halt + 1)
     /\ exo' = exo2 /\ slashed' = (slashed \/ sl)
     /\ honSlash' = (honSlash \/ (sl /\ HonM))
     /\ unlocked' = (unlocked \/ unl)
     \* the stake is gone when the entry the signature matured (sa + TP), or before the respond window of accepted evidence ends
     /\ matBad' = (matBad \/ (sa # -1 /\ n2 = sa + TP /\ (unlocked \/ unl)))
     /\ tailBad' = (tailBad \/ (ev # -1 /\ ~slashed /\ exo2 # "done" /\ h2 <= ev + RESP /\ (unlocked \/ unl)))
     /\ UNCHANGED <<oT, oB, xT, xB, sa, sO, sOB, ev, frozen, evLate>>
Next == \/ /\ now < TMAX /\ \E prod \in (IF HaltMay /\ halt < MaxHalt THEN BOOLEAN ELSE {TRUE}) : Tick(prod)
        \/ Enter \/ ExitReq \/ Sign \/ Evidence
Spec == Init /\ [][Next]_vars
TypeOK == now \in 0..TMAX /\ ht \in 0..TMAX /\ bh \in 0..TMAX
\* I-59 / GR 9.4 #5: the stake is still locked when the accepted signature matures its entry, when evidence against it is
\* accepted, and until the respond window of that evidence has ended
InvUnbondG == ~matBad /\ ~evLate /\ ~tailBad
\* GR 9.4 #6 / exception 83 order: a honest signer is never slashed, whatever the chain does around the end of the window
InvExonerateG == ~honSlash
ProbeNoEvidence == ev = -1
ProbeNoUnlock == ~unlocked
ProbeNoSlash == ~slashed
=============================================================================
