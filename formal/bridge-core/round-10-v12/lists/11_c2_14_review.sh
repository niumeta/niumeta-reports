#!/bin/bash
# C.2 #14: second-person review of the round-9 small models - neutral switch = round-9 state count, the round-9 negative
# controls again, one NEW reviewer mutation per module, non-transcribed forms of three near-transcription invariants.
cd "$(dirname "$0")/.."; export TMO=600
X() { o=$1; n=$2; m=$3; om=$4; shift 4; ./rg12.sh $o $n $m $om "$@"; }
# ---- CoreV12Dual (ConfLazy)
for r in U11_dual_off U11_dual_off_goff U11_dual_advE U11_dual_advG U11_dual_advE_latched U11_dual_advG_latched; do X $r U12v${r#U11} CoreV12Dual CoreV11Dual ConfLazy=FALSE; done
for r in U11n_single_advE U11n_flags_advG U11n_repin_Eonly_frozen U11n_single_custody U11n_single_advE_latched U11n_conf_no_ttl; do X $r U12vn${r#U11n} CoreV12Dual CoreV11Dual ConfLazy=FALSE; done
X U11_dual_advE U12n_conflazy_advE CoreV12Dual CoreV11Dual ConfLazy=TRUE INV=TypeOK,InvForgedNeedsGAbsent
X U11_dual_advE U12_conflazy_advE_postlatch CoreV12Dual CoreV11Dual ConfLazy=TRUE INV=TypeOK,InvDualGateLatched,InvSetCustodyG,InvPreLatchAbsentNoBlock
X U11_dual_advG U12_conflazy_advG CoreV12Dual CoreV11Dual ConfLazy=TRUE INV=TypeOK,InvDualGate,InvDualGateLatched,InvSetCustodyG
# ---- CoreV12Adv (skip; per-step form)
X AD11_order AD12_order CoreV12Adv CoreV11Adv
CFGEXTRA='PROPERTY PAdvStep' X AD11_order AD12_order_step CoreV12Adv CoreV11Adv
X AD11n_latest AD12n_latest CoreV12Adv CoreV11Adv
X AD11n_split AD12n_split CoreV12Adv CoreV11Adv
X AD11_order AD12n_skip CoreV12Adv CoreV11Adv 'AdvMode="skip"'
CFGEXTRA='PROPERTY PAdvStep' X AD11_order AD12n_skip_step CoreV12Adv CoreV11Adv 'AdvMode="skip"' INV=TypeOK
CFGEXTRA='PROPERTY PAdvStep' X AD11n_latest AD12n_latest_step CoreV12Adv CoreV11Adv INV=TypeOK
# ---- CoreV12GrSet (stale; InvSnapCells; InvNoBlankMember)
X GS11_draw_base GS12_draw_base CoreV12GrSet CoreV11GrSet INV=TypeOK,InvIndexAppendOnly,InvDrawFrozen,InvSnapCells,InvNoBlankMember
X GS11_draw_g3 GS12_draw_g3 CoreV12GrSet CoreV11GrSet INV=TypeOK,InvIndexAppendOnly,InvDrawFrozen,InvSnapCells,InvNoBlankMember
X GS11n_live GS12n_live CoreV12GrSet CoreV11GrSet
X GS11n_reuse GS12n_reuse CoreV12GrSet CoreV11GrSet
X GS11n_reuse GS12n_reuse_snapcells CoreV12GrSet CoreV11GrSet INV=TypeOK,InvSnapCells
X GS11_draw_base GS12n_stale CoreV12GrSet CoreV11GrSet 'DrawMode="stale"' INV=TypeOK,InvNoBlankMember
X GS11_draw_base GS12o_stale_frozen CoreV12GrSet CoreV11GrSet 'DrawMode="stale"' INV=TypeOK,InvIndexAppendOnly,InvDrawFrozen
# ---- CoreV12GrBond (UnbClock; tightness of 43 d)
export TMO=900
X GB11_unbond43 GB12_unbond43 CoreV12GrBond CoreV11GrBond 'UnbClock="both"'
X GB11_unbond43_nofreeze GB12_unbond43_nofreeze CoreV12GrBond CoreV11GrBond 'UnbClock="both"'
X GB11_exonerate GB12_exonerate CoreV12GrBond CoreV11GrBond 'UnbClock="both"'
X GB11n_unbond35_nofreeze GB12n_unbond35_nofreeze CoreV12GrBond CoreV11GrBond 'UnbClock="both"'
X GB11n_sig_no_ttl GB12n_sig_no_ttl CoreV12GrBond CoreV11GrBond 'UnbClock="both"'
X GB11n_slash_first GB12n_slash_first CoreV12GrBond CoreV11GrBond 'UnbClock="both"'
X GB11_unbond43_nofreeze GB12n_timeonly_nofreeze CoreV12GrBond CoreV11GrBond 'UnbClock="time"'
X GB11_unbond43 GB12o_timeonly_freeze CoreV12GrBond CoreV11GrBond 'UnbClock="time"'
X GB11_unbond43_nofreeze GB12o_unbond42_nofreeze CoreV12GrBond CoreV11GrBond 'UnbClock="both"' UNB=42
X GB11_unbond43_nofreeze GB12n_unbond41_nofreeze CoreV12GrBond CoreV11GrBond 'UnbClock="both"' UNB=41
# ---- CoreV12Quota (SumMode; independent per-step form of the quota conjunct of InvCapBound)
QS='TSumQ == (IF act[1] /\ ~ex[1] /\ tier[1] <= 2 THEN Q(MinOf(nR[1])) ELSE 0) + (IF act[2] /\ ~ex[2] /\ tier[2] <= 2 THEN Q(MinOf(nR[2])) ELSE 0)
PBalCeil == ~lifted => bal <= CEIL0
PDepStep == [][\A s \in S : (c'"'"'[s] > c[s] /\ tier[s] < 3) => bal'"'"' <= TSumQ]_vars'
X Q11c_two_exit Q12v_two_exit CoreV12Quota CoreV11Quota 'SumMode="text"'
MCADD="$QS" CFGEXTRA='PROPERTY PDepStep' X Q11c_two_exit Q12_two_exit_step CoreV12Quota CoreV11Quota 'SumMode="text"' INV=TypeOK,PBalCeil
X Q11c_two_exit Q12n_sum_exited CoreV12Quota CoreV11Quota 'SumMode="exited"' INV=TypeOK,InvCapBound
MCADD="$QS" CFGEXTRA='PROPERTY PDepStep' X Q11c_two_exit Q12n_sum_exited_step CoreV12Quota CoreV11Quota 'SumMode="exited"' INV=TypeOK
X Q11c_two_money Q12v_two_money CoreV12Quota CoreV11Quota 'SumMode="text"'
# ---- CoreV12Latch ghosts (ConfMin)
L1='ExpelOn=FALSE RepinMay=FALSE AB=99'
X L11_latch_base L12n_conf_one CoreV12Latch CoreV11Latch $L1 'ConfMin="one"' INV=TypeOK,InvConflictStopNeedsQuorum
X L11_latch_base L12o_conf_one_lever CoreV12Latch CoreV11Latch $L1 'ConfMin="one"' INV=TypeOK,InvNoNewLeverG
X L11_latch_advE L12o_conf_one_forgedstops CoreV12Latch CoreV11Latch $L1 'ConfMin="one"' INV=TypeOK,InvForgedStops
