---------------------------- MODULE CoreV10Stale ----------------------------
(***************************************************************************)
(* ROUND 8 (C.1 B #19; I-66; CORE v10 4.6 items 19 / 20 = D4-24 / D4-25).  *)
(* Scheme C: the hot vault stops paying.  Day steps, one shard.            *)
(*  leaf   : one matured withdrawal leaf, expires on day EXP (hot-vault    *)
(*           count), not yet paid / voided.                                *)
(*  hot    : "ok" (pays or voids the leaf: a healthy hot vault voids an    *)
(*           expired leaf VoidLag days after its expiry) | "dead" (from    *)
(*           the day the adversary / a fault chooses: never pays, never    *)
(*           voids)                                                        *)
(*  reportStaleLeaf (anybody; honest reporters at once): leaf matured /\   *)
(*           now >= EXP + GRACE /\ unpaid  => stale; clearStaleLeaf once   *)
(*           the leaf is paid or voided.                                   *)
(*  exit read  xr : latestMatured().t; advances every day unless stale     *)
(*  internal   im : acceptance / maturity / advanceSets / crvHead; D4-25:  *)
(*           advances although stale.  FreezeMode "exit" (v10) | "all"     *)
(*           (negative control: the stale freeze also stops the internal   *)
(*           maturity).  The witness sets live SETTTL days after the last  *)
(*           internal advance; crvHead is fresh iff im advanced within     *)
(*           MAXAGE days; governance recovery (G-REC, abstract) needs a    *)
(*           fresh CRV proof: it is possible on a day iff crvFresh.        *)
(*  exit   : possible once now - xr >= EXITD (35).                         *)
(***************************************************************************)
EXTENDS Integers
CONSTANTS EXP, GRACE, EXITD, SETTTL, MAXAGE, VoidLag, TMAX, FreezeMode, DeadMay
VARIABLES now, hot, leaf, stale, xr, im, deadAt, exitOK, falseStale, setDead, recNo
vars == <<now, hot, leaf, stale, xr, im, deadAt, exitOK, falseStale, setDead, recNo>>
Init == now = 0 /\ hot = "ok" /\ leaf = "open" /\ stale = FALSE /\ xr = 0 /\ im = 0 /\ deadAt = -1 /\ exitOK = FALSE
        /\ falseStale = FALSE /\ setDead = FALSE /\ recNo = FALSE
Tick == /\ now < TMAX
        /\ \E die \in (IF DeadMay /\ hot = "ok" THEN BOOLEAN ELSE {FALSE}) :
           LET t    == now + 1
               h2   == IF die THEN "dead" ELSE hot
               \* a healthy hot vault voids the expired leaf VoidLag days after the expiry
               lf2  == IF leaf = "open" /\ h2 = "ok" /\ t >= EXP + VoidLag THEN "void" ELSE leaf
               \* honest reporter: report as soon as the contract accepts it; clear as soon as the leaf is settled
               st2  == IF lf2 # "open" THEN FALSE ELSE stale \/ t >= EXP + GRACE
               xr2  == IF st2 THEN xr ELSE t
               im2  == IF st2 /\ FreezeMode = "all" THEN im ELSE t
           IN /\ now' = t /\ hot' = h2 /\ leaf' = lf2 /\ stale' = st2 /\ xr' = xr2 /\ im' = im2
              /\ deadAt' = (IF die THEN t ELSE deadAt)
              /\ exitOK' = (t - xr2 >= EXITD)
              /\ falseStale' = (falseStale \/ (st2 /\ h2 = "ok"))
              /\ setDead' = (setDead \/ t - im2 > SETTTL)
              /\ recNo' = (recNo \/ (st2 /\ t - im2 > MAXAGE))
Spec == Init /\ [][Tick]_vars
TypeOK == hot \in {"ok", "dead"} /\ leaf \in {"open", "void"}
\* I-66: the hot vault is dead and the leaf is open => exit is reachable no later than (leaf expiry + GRACE) + EXITD
InvStaleExitReach == (hot = "dead" /\ leaf = "open" /\ now >= EXP + GRACE + EXITD) => exitOK
\* D4-25: while the exit read is frozen the sets stay installed and the CRV proofs stay fresh (G-REC possible)
InvNoMutualWait == ~setDead /\ ~recNo
\* a healthy hot vault that voids within the grace never triggers the freeze
InvVoidNoFalseStale == ~falseStale
\* the freeze alone never loses anything: leaf stays open (frozen, not lost) and exit is not reached while hot is ok
InvNoExitWhileOK == (hot = "ok" /\ VoidLag <= GRACE) => ~exitOK
=============================================================================
