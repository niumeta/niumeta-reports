#!/bin/bash
# C.2 #11 (beacon zero-weight reader, successor value), #12 (graduation cross-check by height), #13 (latch: expulsion),
# #16 (round-9 C.2 #12 / #13 / #15 / #16 again under the round-10 modules).  420 s each unless stated.
cd "$(dirname "$0")/.."; export TMO=420
# ---------------- regression (C.1 #10 (a)): neutral constants = round-9 modules
./rg12.sh Pn11r_pin_base Pn12r_pin_base CoreV12Pin CoreV11Pin 'CensM={}' CENSW=0 'ReaderMode="v29"' TrackW=FALSE
./rg12.sh L11r_latch_base L12r_latch_base CoreV12Latch CoreV11Latch ExpelOn=FALSE RepinMay=FALSE AB=99 'ConfMin="thr"'
./rg12.sh Gr11r_base Gr12r_base CoreV12Grad CoreV11Grad 'IiiMode="window"' 'WgConv="last"' EarlyOn=FALSE WgLow=FALSE
for r in U11r_dual_off U11r_dual_advE U11r_dual_advG; do ./rg12.sh $r U12r${r#U11r} CoreV11Dual CoreV11Dual; done
# ---------------- #11 beacon pin (4 members, threshold 3; DUE 1, SHELVE 7)
PN='CENSW=1 TrackW=TRUE'; N0='CensM={} CENSW=0 TrackW=FALSE'
PZ() { n=$1; o=$2; shift 2; ./rg12.sh $o $n CoreV12Pin CoreV11Pin "$@"; }
PZ Pn12n_reader_v29_censored Pn11_pin_base 'CensM={3}' $PN 'ReaderMode="v29"' INV=TypeOK,InvZeroWeightCensored
PZ Pn12_reader_v210_censored Pn11_pin_base 'CensM={3}' $PN 'ReaderMode="v210"' INV=TypeOK,InvZeroWeightCensored,InvRerollUnknownAtShelve,InvShelveBounded,InvPinnedUnique,InvWithholdNoSlash,InvWithholdComplete
PZ Pn12_reader_v210_censored_both Pn11_pin_base 'CensM={3, 4}' $PN 'ReaderMode="v210"' INV=TypeOK,InvZeroWeightCensored,InvRerollUnknownAtShelve
PZ Pn12_reader_v210_censored_lost Pn11_pin_lost 'CensM={4}' $PN 'ReaderMode="v210"' INV=TypeOK,InvZeroWeightCensored,InvRerollUnknownAtShelve
PZ Pn12o_reader_v210_censored_2w Pn11_pin_base 'CensM={3}' CENSW=2 TrackW=TRUE 'ReaderMode="v210"' INV=TypeOK,InvZeroWeightCensored
for r in Pn11_pin_base Pn11_pin_lost Pn11_pin_fin_early Pn11_pin_fin_just_after Pn11_R10L2_dealt_not_final Pn11_succ_fails_carry Pn11_deal_starts_at_abandon; do
  PZ Pn12${r#Pn11} $r 'CensM={}' CENSW=0 TrackW=TRUE 'ReaderMode="v210"'; done
PZ Pn12_advmaj_successor Pn11_advmaj_successor 'CensM={}' CENSW=0 TrackW=TRUE 'ReaderMode="v210"'
PZ Pn12o_advmaj_successor_pick Pn11_advmaj_successor 'CensM={}' CENSW=0 TrackW=TRUE 'ReaderMode="v210"' INV=TypeOK,ProbeNoSuccPick
PZ Pn12o_baseline_no_pick Pn11_pin_base 'CensM={}' CENSW=0 TrackW=TRUE 'ReaderMode="v210"' INV=TypeOK,ProbeNoSuccPick
for r in Pn11n_v28_R10L2 Pn11n_v29carry Pn11n_v27_no_shelve Pn11n_succ_final Pn11n_slash; do PZ Pn12n${r#Pn11n} $r $N0 'ReaderMode="v210"'; done
# ---------------- #13 latch: expulsion (F0 4, LN 8, RUN 2; 9 adversary identities reach T(13) = 9)
LZ() { n=$1; o=$2; shift 2; ./rg12.sh $o $n CoreV12Latch CoreV11Latch 'ConfMin="thr"' "$@"; }
LZ L12n_noexpel_restop L11_R10M5a_quorum ExpelOn=FALSE RepinMay=TRUE AB=99 TMAX=14 INV=TypeOK,InvConflictStopOnce
LZ L12_expel_once_ab9 L11_R10M5a_quorum ExpelOn=TRUE RepinMay=TRUE AB=9 TMAX=22 INV=TypeOK,InvConflictStopOnce,InvExpelBudget,InvConflictStopNeedsQuorum,InvNoNewLeverG,ProbeNoSecondStop
LZ L12_expel_once_ab18 L11_R10M5a_quorum ExpelOn=TRUE RepinMay=TRUE AB=18 TMAX=22 INV=TypeOK,InvConflictStopOnce,InvExpelBudget,InvConflictStopNeedsQuorum,InvNoNewLeverG
LZ L12o_expel_second_stop_fresh L11_R10M5a_quorum ExpelOn=TRUE RepinMay=TRUE AB=18 TMAX=22 INV=TypeOK,ProbeNoSecondStop
LZ L12x_prelatch_conflict_stop L11x_R10M5a_prelatch_conflict_stop ExpelOn=TRUE RepinMay=TRUE AB=9
for r in L11_latch_base L11_latch_shrink L11_latch_advE L11_latch_advE_shrink L11_latch_run3 L11_24_fill_slow; do LZ L12${r#L11} $r ExpelOn=TRUE RepinMay=TRUE AB=3; done
for r in L11n_floor_postlatch L11n_warn_forged L11n_v9_from_genesis L11n_size_only L11x_R10M5b_postlatch_small_block; do LZ L12${r#L11} $r ExpelOn=TRUE RepinMay=TRUE AB=3; done
# ---------------- #12 graduation cross-check by height (G 4, 4 of 3, backstop 9)
H12='IiiMode="height" WgConv="last" EarlyOn=FALSE WgLow=FALSE'
GZ() { n=$1; o=$2; shift 2; ./rg12.sh $o $n CoreV12Grad CoreV11Grad "$@"; }
VEC=TypeOK,InvNoStuck,InvGradCross12,InvFlipNotBlockedByLaterBad,InvGradNeedsRun,InvDepositPostGrad
GZ Gr12n_vec_prev_window Gr11_cross_segment_s 'IiiMode="window"' 'WgConv="prev"' EarlyOn=FALSE WgLow=FALSE INV=TypeOK,InvNoStuck
GZ Gr12n_vec_prev_height Gr11_cross_segment_s 'IiiMode="height"' 'WgConv="prev"' EarlyOn=FALSE WgLow=FALSE INV=TypeOK,InvNoStuck
GZ Gr12n_vec_early_window Gr11_cross_segment_s 'IiiMode="window"' 'WgConv="last"' EarlyOn=TRUE WgLow=FALSE INV=TypeOK,InvNoStuck
export TMO=900
GZ Gr12_vec_last_height Gr11_cross_segment_s $H12 INV=$VEC
GZ Gr12_vec_early_height Gr11_cross_segment_s 'IiiMode="height"' 'WgConv="last"' EarlyOn=TRUE WgLow=FALSE INV=$VEC
GZ Gr12p_grad_early Gr11p_grad 'IiiMode="height"' 'WgConv="last"' EarlyOn=TRUE WgLow=FALSE
GZ Gr12_cross_segment_s Gr11_cross_segment_s $H12
GZ Gr12c_forged_t6 Gr11c_forged_t6 $H12
GZ Gr12cn_no3_seg_t6 Gr11cn_no3_seg_t6 $H12
GZ Gr12cn_noseen_seg_t6 Gr11cn_noseen_seg_t6 $H12
GZ Gr12n_v10_forged_seg Gr11n_v10_forged_seg $H12
GZ Gr12n_v9cross_laterbad Gr11n_v9cross_laterbad $H12
GZ Gr12c_newshard_t12 Gr11c_newshard_t12 $H12
GZ Gr12c_base_t12 Gr11c_base_t12 $H12
export TMO=1800
GZ Gr12b_newshard Gr11b_newshard $H12
# #15 (ES-D4 hand-over, candidates only): W_g lower bound; gradHSeen poisoning as before
export TMO=600
GZ Gr12o_forged_cleanG_allbad_wglow Gr11o_forged_cleanG_allbad_s 'IiiMode="height"' 'WgConv="last"' EarlyOn=FALSE WgLow=TRUE
GZ Gr12o_ghs_poison Gr11o_ghs_poison $H12
GZ Gr12c_forged_t6_wglow Gr11c_forged_t6 'IiiMode="height"' 'WgConv="last"' EarlyOn=FALSE WgLow=TRUE
# ---------------- #16: quota / dual / d212 again (modules without a v12 switch are the round-9 files)
for r in Q11c_two_money Q11c_two_exit Q11c_two_reglie Q11c_two_forgepv Q11c_two_backstop Q11b_two_tiers Q11_single Q11_single_reglie Q11_single_forgepv Q11n_lift_nocount Q11n_g2_self Q11n_elig_always Q11n_tight_nof Q11o_no_pershard; do
  ./rg12.sh $r Q12${r#Q11} CoreV11Quota CoreV11Quota; done
for r in U11_dual_off U11_dual_advE U11_dual_advG U11n_single_custody U11n_conf_no_ttl U11n_flags_advG; do ./rg12.sh $r U12${r#U11} CoreV11Dual CoreV11Dual; done
