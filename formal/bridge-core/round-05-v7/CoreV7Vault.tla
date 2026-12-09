------------------------------ MODULE CoreV7Vault -----------------------------
(***************************************************************************)
(* ES-D11-CORE v7 4.3.3 notes 12 - 14, 4.10 (Vault / Intake rows):         *)
(* "a deposit has happened" precondition of enterExit with both clocks     *)
(* started at max(., firstDepositAt); the cold-start ceiling (bootLiftedAt,*)
(* liftBoot, proposeCap); the R(d) ramp base.  Appendix C.3 #19, C.7 #35,  *)
(* P-5 / P-6 item "firstDepositAt".  One step = one day; all clocks are    *)
(* kept as ages (capped), so the model has no horizon.                     *)
(*   la / aa   days since Vault.lastLiveAt / CRV.lastAliveAt               *)
(*   fda       days since Intake.firstDepositAt (-1: no deposit yet)       *)
(*   hota      days since the first hot vault was installed                *)
(*   wp        witnessed-and-matured windows so far (capped at KOPEN)      *)
(* Environment: wprog (a directly witnessed checkpoint matures today, so   *)
(* observe() refreshes lastLiveAt), alive (the alive co-signature lands;   *)
(* ALIVE-2: only while lastLiveAt is younger than 14 d), the shard opens   *)
(* once KOPEN windows have matured (tier Cold), deposits need "open".      *)
(* ExitRule  "v7": firstDepositAt # 0 and both clocks from max(., fd)      *)
(*           "v6": clocks from deployment, no precondition                 *)
(*           "pre": mutant: precondition only (clocks not re-based)        *)
(* CapRule   "v7": proposeCap requires bootLiftedAt # 0 | "v6": no check   *)
(* RampRule  "v7": rampBase = max(hotInstalledAt + 14 d, firstDepositAt)   *)
(*           "v6": hotInstalledAt + 14 d                                   *)
(* RegLie    the (replaceable) registry may answer bridgeFinalAll() = true *)
(*           although not every shard is G2                                *)
(***************************************************************************)
EXTENDS Integers, TLC

CONSTANTS ExitRule, CapRule, RampRule, RegLie, KOPEN, NeverOpen,
          Dims   \* which clocks / actions a run carries (state-space control; each property needs only some of them):
                 \* "live" la, aa advance; "fd" fda advances; "ramp" hota advances; "day" absolute day counter (probes);
                 \* "ceil" liftBoot / proposeCap / bridgeFinalAll actions

VARIABLES la, aa, fda, hota, wp, open, fin, boot, cap, ex, exFd, exDay, day, badLift, badRamp
vars == <<la, aa, fda, hota, wp, open, fin, boot, cap, ex, exFd, exDay, day, badLift, badRamp>>

N_EXIT == 35
ALIVE2 == 14
T_POST == 14
ACAP   == 60
Min(a, b) == IF a < b THEN a ELSE b
Up(a) == Min(a + 1, ACAP)

Init == /\ la = 0 /\ aa = 0 /\ fda = -1 /\ hota = 0 /\ wp = 0 /\ open = FALSE /\ fin = FALSE /\ boot = FALSE /\ cap = 1
        /\ ex = FALSE /\ exFd = -1 /\ exDay = 0 /\ day = 0 /\ badLift = FALSE /\ badRamp = FALSE

\* the two clocks as enterExit reads them
LiveClk == IF ExitRule = "v7" /\ fda >= 0 THEN Min(la, fda) ELSE la
AliveClk == IF ExitRule = "v7" /\ fda >= 0 THEN Min(aa, fda) ELSE aa
CanExit == /\ ~ex /\ LiveClk >= N_EXIT /\ AliveClk >= N_EXIT
           /\ (ExitRule \in {"v7", "pre"} => fda >= 0)
RampDay(h, f) == IF h < T_POST THEN 0
                 ELSE IF RampRule = "v7" THEN (IF f < 0 THEN 0 ELSE Min(h - T_POST, f) + 1)
                 ELSE h - T_POST + 1

Step(wprog0, alive, dep, doExit, lift, prop, finUp) ==
  LET exNow == doExit /\ CanExit
      wprog == wprog0 /\ ~NeverOpen                \* before the shard opens (v6 scenario) no witnessed entry exists
      la1   == IF wprog THEN 0 ELSE la
      aa1   == IF alive /\ la1 <= ALIVE2 THEN 0 ELSE aa
      wp1   == IF wprog THEN Min(wp + 1, KOPEN) ELSE wp
      open1 == open \/ (wprog /\ wp1 >= KOPEN)
      depOK == dep /\ open1 /\ ~ex /\ ~exNow
      fda1  == IF fda >= 0 THEN fda ELSE IF depOK THEN 0 ELSE -1
      fin1  == fin \/ (finUp /\ open1)
      liftOK == lift /\ ~boot /\ ~ex /\ ~exNow /\ (fin1 \/ RegLie)
      boot1 == boot \/ liftOK
      propOK == prop /\ ~ex /\ ~exNow /\ cap < 4 /\ (CapRule = "v6" \/ boot1)
  IN
  /\ la' = (IF "live" \in Dims THEN Up(la1) ELSE 0) /\ aa' = (IF "live" \in Dims THEN Up(aa1) ELSE 0)
  /\ fda' = IF fda1 >= 0 THEN (IF "fd" \in Dims THEN Up(fda1) ELSE 0) ELSE -1
  /\ hota' = (IF "ramp" \in Dims THEN Up(hota) ELSE 0) /\ wp' = wp1 /\ open' = open1 /\ fin' = fin1
  /\ boot' = boot1 /\ cap' = IF propOK THEN cap * 2 ELSE cap
  /\ ex' = (ex \/ exNow)
  /\ exFd' = IF exNow THEN fda ELSE exFd
  /\ exDay' = IF exNow THEN day ELSE exDay
  /\ day' = IF "day" \in Dims THEN Min(day + 1, 99) ELSE 0
  /\ badLift' = (badLift \/ (liftOK /\ ~fin1))
  \* the ramp day index is ahead of "days since the first deposit + 1": the first payout day is not R(1)
  /\ badRamp' = (badRamp \/ (fda1 >= 0 /\ RampDay(hota, fda1) > fda1 + 1))

Next == \/ ex /\ UNCHANGED vars
        \/ ~ex /\ \E wprog, alive, dep \in BOOLEAN :
                  \E doExit \in (IF "live" \in Dims THEN BOOLEAN ELSE {FALSE}) :
                  \E lift, prop, finUp \in (IF "ceil" \in Dims THEN BOOLEAN ELSE {FALSE}) :
                     Step(wprog, alive, dep, doExit, lift, prop, finUp)
Spec == Init /\ [][Next]_vars

TypeOK == la \in 0..ACAP /\ aa \in 0..ACAP /\ fda \in -1..ACAP /\ cap \in {1, 2, 4}
\* C.3 #19: enterExit is unreachable before the first deposit; afterwards 35 days counted from it
InvNoPreOpenExit == ex => (exFd >= N_EXIT)
\* C.7 #35: bootLiftedAt = 0 => tvlCap = TVL_CAP_INITIAL; bootLiftedAt is latched; set only on bridgeFinalAll
InvVaultCeiling  == (~boot => cap = 1) /\ ~badLift
BootLatched      == [][boot => boot']_vars
\* 4.3.3 note 14: the ramp starts at the first deposit at the earliest
InvRampFromDeposit == ~badRamp
\* no "frozen without exit" once a deposit exists: 49 days after the last proven state the exit can be entered
InvExitEnabled   == (fda >= 0 /\ ~ex /\ LiveClk >= N_EXIT + ALIVE2 + 1) => CanExit
\* I-37: no deposit before the shard is open
InvDepositNeedsOpen == fda >= 0 => open
\* probes
ProbeNoExit      == ~ex
ProbeNoExitBefore35 == ex => exDay >= 35
ProbeNoExitBefore49 == ex => exDay >= 49
ProbeNoLift      == ~boot
=============================================================================
