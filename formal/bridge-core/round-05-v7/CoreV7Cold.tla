------------------------------ MODULE CoreV7Cold ------------------------------
(***************************************************************************)
(* ES-D11-CORE v7 4.6.1 / 4.6.6 sections 3 - 4: threshold T*(n) in the     *)
(* cold-start range, deterministic counting.  Appendix C.7 #42 #43 #45.    *)
(* Every (n, a, o, nF) with NMIN <= n <= NMAX is an initial state: a       *)
(* adversary seats, o honest seats offline, nF seats flagged as foundation *)
(* stewards (the flag is a disclosure field only).  For n <= 97 the text   *)
(* has T*(n) = T_BFT(n) = n - floor((n - 1) / 3) (checked exactly for 4 .. *)
(* 512 by ba_stats7.py); this module is used for n <= 40.                  *)
(* TMode "star" (v7) | "draft" (max(ceil(2n/3) + 1, T_BFT)) | "half"       *)
(*   (floor(n / 2)) | "fsign" (mutant: the threshold drops by one when     *)
(*   F_CAN_SIGN is set)                                                    *)
(***************************************************************************)
EXTENDS Integers, TLC
CONSTANTS NMIN, NMAX, TMode
VARIABLES n, a, o, nF
vars == <<n, a, o, nF>>
Max(x, y) == IF x > y THEN x ELSE y
TStar(m) == m - ((m - 1) \div 3)
Draft(m) == Max(((2 * m + 2) \div 3) + 1, TStar(m))
T(m, f) == IF TMode = "star" THEN TStar(m) ELSE IF TMode = "draft" THEN Draft(m) ELSE IF TMode = "half" THEN m \div 2
           ELSE (IF f >= TStar(m) THEN TStar(m) - 1 ELSE TStar(m))
Init == /\ n \in NMIN..NMAX /\ a \in 0..n /\ o \in 0..(n - a) /\ nF \in 0..n
Next == UNCHANGED vars
Spec == Init /\ [][Next]_vars
Thr == T(n, nF)
\* C.7 #42: adversary + offline <= n - T*(n)  =>  the honest online seats alone reach the threshold in use
InvColdLiveness == (a + o <= n - TStar(n)) => (n - a - o >= Thr)
\* C.7 #43: adversary < T*(n) => it cannot reach the threshold in use; two witnesses always share a seat
InvColdSafety   == ((a < TStar(n)) => (a < Thr)) /\ 2 * Thr - n >= 1
\* 30 % adversaries (rounded down) can neither forge nor block alone
InvThirty       == (10 * a <= 3 * n) => (a < Thr /\ a <= n - Thr)
\* C.7 #45: the threshold does not depend on the steward flag; the three disclosure bits are consistent
InvFoundationNeutral == Thr = T(n, 0)
InvFlags        == ~(nF >= Thr /\ n - nF >= Thr)          \* F_CAN_SIGN and EXT_CAN_SIGN are never both set
=============================================================================
