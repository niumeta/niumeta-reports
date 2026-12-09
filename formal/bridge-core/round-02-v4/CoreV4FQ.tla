------------------------------- MODULE CoreV4FQ -------------------------------
(***************************************************************************)
(* ES-D11-CORE v4 4.9 note 3 / D3 v6 2.3: "an honest chain always keeps up *)
(* with the ForceQueue" (enqueue cap x consumption floor).                 *)
(* One tick = 6 s.  Ethereum: one block every 2 ticks, at most PerBlock    *)
(* entries per block (FQ_MAX_PER_BLOCK = 8), all taken by the spammer.     *)
(* NiuMeta: a block may be produced at any tick; with gap g ticks since    *)
(* the previous block it must consume                                      *)
(*     k = min(visible backlog, CapBase * max(1, g), CapMax)               *)
(* (FQ_CAP_BASE = 16, FQ_CAP_MAX = 4096).  The honest chain produces a     *)
(* block at least every GMax ticks (GMax = 100: the 600 s gap G of item    *)
(* 14; 256: the 1536 s at which CapMax is reached).  Entries are visible   *)
(* at once (a visibility lag only shifts the whole schedule).              *)
(* Outage = TRUE: one gap of up to OutTicks ticks is allowed (to measure   *)
(* the drain afterwards).                                                  *)
(***************************************************************************)
EXTENDS Integers, TLC

CONSTANTS PerBlock, CapBase, CapMax, GMax, Outage, OutTicks, BMax

VARIABLES b, g, eth, used, afterBlk, maxB
vars == <<b, g, eth, used, afterBlk, maxB>>

Min(x, y) == IF x < y THEN x ELSE y
Max(x, y) == IF x > y THEN x ELSE y

Init == b = 0 /\ g = 0 /\ eth = 0 /\ used = FALSE /\ afterBlk = TRUE /\ maxB = 0

\* one tick: Ethereum block every second tick; then NiuMeta produces a block or not
Tick(blk) ==
  LET b1 == IF eth = 1 THEN b + PerBlock ELSE b
      g1 == g + 1
      k  == Min(b1, Min(CapBase * Max(1, g1), CapMax))
      b2 == IF blk THEN b1 - k ELSE b1
  IN  /\ b1 <= BMax
      /\ (~blk => (g1 < GMax \/ (Outage /\ ~used /\ g1 < OutTicks)))
      /\ b' = b2 /\ g' = IF blk THEN 0 ELSE g1
      /\ eth' = 1 - eth
      /\ used' = (used \/ (g1 >= GMax /\ ~blk) \/ (blk /\ g1 > GMax))
      /\ afterBlk' = blk
      /\ maxB' = Max(maxB, b2)

Next == \E blk \in BOOLEAN : Tick(blk)
Spec == Init /\ [][Next]_vars

\* without an outage: every NiuMeta block empties the visible queue
InvEmpty == (afterBlk /\ ~used) => b = 0
\* the backlog never exceeds what arrives during one maximal gap
InvBound == ~used => b <= (GMax \div 2 + 1) * PerBlock
\* after an outage the backlog only shrinks at every further block (drain >= CapBase - PerBlock / 2 per tick)
ASSUME TLCSet(1, 0)
TrackB == IF b > TLCGet(1) THEN TLCSet(1, b) /\ PrintT(<<"NEWB", b>>) ELSE TRUE
=============================================================================
