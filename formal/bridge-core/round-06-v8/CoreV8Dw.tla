------------------------------- MODULE CoreV8Dw ------------------------------
(***************************************************************************)
(* ES-D11-CORE v8 4.6 items 8 / 15, PV-3, H-4 (review v7 R7-M3), appendix  *)
(* C.2 #28: one value D_w for the three cold-start payout caps.            *)
(* One step = one window.  L3 seals this window's withdrawal leaves up to  *)
(* I = 2 * D_w with D_w = max(Q(n-hat), C) / 10 read at the window start   *)
(* (committed n-hat, previous checkpoint), single leaf <= S_w = D_w / 5    *)
(* (units: D in 5ths so that S is an integer).  The entry matures ONE      *)
(* window later (T_PEND); in between a new set may be installed (n-hat     *)
(* falls) and payouts may lower C (falling edge when C > Q).               *)
(*   Mode "v7": (g) compares the sealed amount with 2 * D(tm) computed by  *)
(*              the registry AT MATURITY; the hot vault caps a single      *)
(*              payment by S at PAYMENT time                               *)
(*        "v8": (g) compares with 2 * (cap_d_cum delta) = the D_w L3 wrote *)
(*              into PV-3; the hot vault reads cap_s_batch of the leaf     *)
(* No forgery here: every violation is an HONEST entry that never matures  *)
(* (capExceeded) or an honest leaf that cannot be paid.                    *)
(***************************************************************************)
EXTENDS Integers
CONSTANTS NSet, Mode, CMAX
VARIABLES nhat, C, pend, cl, capEx, stuck, casc
vars == <<nhat, C, pend, cl, capEx, stuck, casc>>
Max(a, b) == IF a > b THEN a ELSE b
Min(a, b) == IF a < b THEN a ELSE b
\* Q in units of 1 M: 50 * min(n, 232) / 232, floor 10;  D = max(Q, C) / 10 kept as a rational * 10 (i.e. D10 = max(Q, C))
Q(n) == Max(10, (50 * Min(n, 232)) \div 232)
D10(n, c) == Max(Q(n), c)                 \* = 10 * D
NOP == [amt |-> 0, d10 |-> 0, leaf |-> 0]
Init == nhat \in NSet /\ C = 0 /\ pend = NOP /\ cl = NOP /\ capEx = FALSE /\ stuck = FALSE /\ casc = 0
Step(nn, dep, full, pay) ==
  LET dw10  == D10(nhat, C)                               \* L3, window start
      \* ---- maturity of the entry sealed in the previous window ----
      dreg10 == IF Mode = "v7" THEN D10(nhat, C) ELSE pend.d10
      gOK   == 10 * pend.amt <= 2 * dreg10                \* amt <= 2 D
      mat   == pend.amt > 0 /\ gOK
      cl1   == IF mat THEN pend ELSE cl
      \* ---- payout of the claimable batch (hot vault: single-leaf cap) ----
      s50   == IF Mode = "v7" THEN D10(nhat, C) ELSE cl1.d10    \* = 50 * S
      lOK   == 50 * cl1.leaf <= s50
      p     == IF pay /\ cl1.amt > 0 /\ lOK THEN Min(cl1.amt, C) ELSE 0
      C1    == C - p
      cl2   == IF p > 0 THEN NOP ELSE cl1
      \* ---- L3 seals this window's requests: full = 2 D_w (rounded down), one leaf of the maximum size S_w ----
      amt   == IF full THEN Min((2 * dw10) \div 10, C1) ELSE 0
      leaf  == IF full THEN Min(dw10 \div 50, amt) ELSE 0
      \* ---- deposit up to the quota, new set ----
      C2    == IF dep /\ nhat >= 10 /\ C1 < Q(nhat) THEN Min(Q(nhat), CMAX) ELSE C1
  IN /\ nhat' = nn /\ C' = C2
     /\ pend' = IF amt > 0 THEN [amt |-> amt, d10 |-> dw10, leaf |-> leaf] ELSE NOP
     /\ cl' = cl2
     /\ capEx' = (capEx \/ (pend.amt > 0 /\ ~gOK))
     /\ casc' = IF pend.amt > 0 /\ ~gOK THEN Min(casc + 1, 3) ELSE casc
     /\ stuck' = (stuck \/ (cl1.amt > 0 /\ ~lOK))
Next == \E nn \in NSet : \E dep, full, pay \in BOOLEAN : Step(nn, dep, full, pay)
Spec == Init /\ [][Next]_vars
TypeOK == C \in 0..CMAX /\ nhat \in NSet
\* an honest, fully sealed window never trips capExceeded (n-hat one lower; falling edge of C > Q)
InvNoCapExceeded == ~capEx
\* an honest leaf that L3 admitted is payable by the hot vault
InvLeafPayable   == ~stuck
\* observation: how many honest entries in a row are lost (cascade)
InvNoCascade2    == casc < 2
=============================================================================
