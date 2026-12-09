#!/bin/bash
# C.1 #6: D2-15 v14 B model.  Module CoreV16BKey (mkbk16.py from CoreV13BKey).
#  (0) regression: one shard, neutral round-12 constants = CoreV13BKey;
#  (1) two shards, the text ("first"): positives over the clock parameters of both shards; negative "direct";
#  (2) outage eviction (c'); (3) H_last update with a withdrawn exit (f')(i); (4) stickiness (f')(ii);
#  (5) D2-5 v14: stops of act[0]'s epoch while members who completed unbonding are not counted for the void.
cd 〈模型目录〉/v16; export TMO=1500
I=TypeOK,InvI15,InvI79,InvPendingNotSelected,TrackMargin; IP=TypeOK,InvI15,InvI16,InvI79,TrackMargin
# ---- (0)
./bk16.sh B16r_text_d0 $I ""
./bk16.sh B16r_gen_bg35 $IP "" Pure=TRUE
./bk16.sh B16r_and_d2 TypeOK,InvI79 "" DELTA=2
./bk16.sh B16r_text_d1_drift1 $I "" DELTA=1 DRIFT=1
python3 cmp16.py B16r_text_d0=B13_text_d0 B16r_gen_bg35=B13_gen_bg35 B16r_and_d2=B13n_and_d2 B16r_text_d1_drift1=B13_text_d1_drift1 > cmp_bkey.out 2>&1
echo "$(date +%H:%M:%S) NOTE regression CoreV16BKey: $(tail -1 cmp_bkey.out) (cmp_bkey.out)" >> results.log
# ---- (1) two shards.  S: record lead DELTA, block rate BRATE.  P: lead DELTAP (+ DRIFTP at evaluation), block rate BRATEP
T2='MultiMode="first"'
./bk16.sh B16_2s_d0 $I "" "$T2"
./bk16.sh B16_2s_dp1 $I "" "$T2" DELTAP=1
./bk16.sh B16_2s_dp1_ds1 $I "" "$T2" DELTAP=1 DELTA=1
./bk16.sh B16_2s_ds1 $I "" "$T2" DELTA=1
./bk16.sh B16_2s_dp0_drift1 $I "" "$T2" DRIFTP=1
./bk16.sh B16_2s_drift2_blocks_hold $I "" "$T2" DRIFTP=2
./bk16.sh B16_2s_fastP $I "" "$T2" BRATEP=11
./bk16.sh B16_2s_fastP_slowS $I "" "$T2" BRATEP=11 BRATE=9
./bk16.sh B16_2s_fastP_dp1 $I "" "$T2" BRATEP=11 DELTAP=1
./bk16.sh B16_2s_gen $IP "" "$T2" Pure=TRUE
./bk16.sh B16_2s_gen_dp1_fastS $IP "" "$T2" Pure=TRUE DELTAP=1 BRATE=11
./bk16.sh B16_2s_gen_drift2 $IP "" "$T2" Pure=TRUE DRIFTP=2
# out of the premise (both clocks of P bad; lead of P = 2 d): must fail, as in one shard
./bk16.sh B16n_2s_dp2 TypeOK,InvI79 "" "$T2" DELTAP=2
./bk16.sh B16n_2s_fastP_drift2 TypeOK,InvI79 "" "$T2" BRATEP=11 DRIFTP=2
# negative: the one-shard formula across the two chains (height of P minus height of S at H_last)
TD='MultiMode="direct"'
./bk16.sh B16n_2s_direct_ahead_drift2 TypeOK,InvI79 "" "$TD" HOFF=5000 DRIFTP=2
./bk16.sh B16n_2s_direct_ahead_drift2_i15 TypeOK,InvI15 "" "$TD" HOFF=5000 DRIFTP=2
./bk16.sh B16o_2s_direct_ahead TypeOK,InvI79,InvI15,TrackMargin "" "$TD" HOFF=5000
./bk16.sh B16p_2s_direct_behind TypeOK,ProbeNoRelease "" "$TD" HOFF=-5000
./bk16.sh B16p_2s_first_release TypeOK,ProbeNoRelease "" "$T2"
./bk16.sh B16n_2s_gen_direct_ahead_drift2 TypeOK,InvI79 "" "$TD" Pure=TRUE HOFF=5000 DRIFTP=2
# ---- (2) outage eviction
./bk16.sh B16_evict_bound $I,InvEvictBound "" 'EVD={13, 14, 15}'
./bk16.sh B16_evict_bound_2s $I,InvEvictBound "" 'EVD={13, 14, 15}' "$T2" DELTAP=1
./bk16.sh B16_evict_bound_gen $IP,InvEvictBound "" 'EVD={13, 14, 15}' Pure=TRUE
./bk16.sh B16n_evict_free TypeOK,InvI79 "" 'EVD={13, 14, 15}' 'EvMode="free"'
./bk16.sh B16n_evict_free_i15 TypeOK,InvI15 "" 'EVD={13, 14, 15}' 'EvMode="free"'
./bk16.sh B16n_evict_free_gen TypeOK,InvI79 "" 'EVD={13, 14, 15}' 'EvMode="free"' Pure=TRUE
# ---- (3) withdrawn exit: H_last follows the later rosters
./bk16.sh B16_cancel $I "" 'CX={16, 17}'
./bk16.sh B16_cancel_gen $IP "" 'CX={16, 17}' Pure=TRUE
./bk16.sh B16n_cancel_first TypeOK,InvI79 "" 'CX={16, 17}' 'LiMode="first"'
./bk16.sh B16n_cancel_first_gen TypeOK,InvI79 "" 'CX={16, 17}' 'LiMode="first"' Pure=TRUE
# ---- (4) stickiness of the in-window small epoch: window ends before day 8 (epoch 7 small, later epochs 129)
./bk16.sh B16_sticky $I,InvI16 "" WEND=8
./bk16.sh B16_sticky_2s $I,InvI16 "" WEND=8 "$T2" DELTAP=1
./bk16.sh B16n_nosticky TypeOK,InvI79 "" WEND=8 Sticky=FALSE
./bk16.sh B16n_nosticky_i15 TypeOK,InvI15 "" WEND=8 Sticky=FALSE
./bk16.sh B16_sticky_wend15 $I,InvI16 "" WEND=15
./bk16.sh B16n_nosticky_wend15 TypeOK,InvI79 "" WEND=15 Sticky=FALSE
# ---- (5) D2-5 v14: void reachability when unbonded seats are not counted.  n = 7: T_act 5, T_stop 3, T_void 4; the
# adversary holds 3 keys of the roster from the start (CAPN): every one of the 4 others is needed for the void
S7='Seats={s1, s2, s3, s4, s5, s6, s7}'; D7='D1S={s1, s2, s3, s4, s5, s6, s7}'; BR='BrakeOn=TRUE TACT=5 TSTOP=3 TVOID=4 CAPN=3'
./bk16.sh B16n_void_gen_nonlatest TypeOK,InvVoidReach "" "$S7" "$D7" $BR Pure=TRUE STOPMAX=30
./bk16.sh B16o_void_gen_nonlatest_track TypeOK,InvI16,InvI79,TrackVoid "" "$S7" "$D7" $BR Pure=TRUE STOPMAX=30
./bk16.sh B16o_void_gen_latest_track TypeOK,InvI16,InvI79,TrackVoid "" "$S7" "$D7" $BR Pure=TRUE STOPMAX=51
./bk16.sh B16o_void_small_latest_track TypeOK,InvI15,InvI79,TrackVoid "" "$S7" "$D7" $BR STOPMAX=51
./bk16.sh B16n_void_small_latest TypeOK,InvVoidReach "" "$S7" "$D7" $BR STOPMAX=51
# the node rule of D2-5 v14 (unbonded seats still sign the void) and nobody sells: reachable throughout
MCX='NoSale == sold = {}' CFGEXTRA2='CONSTRAINT NoSale' ./bk16.sh B16_void_gen_latest_oblige TypeOK,InvVoidReach,TrackVoid "" "$S7" "$D7" $BR Pure=TRUE STOPMAX=51 Oblige=TRUE AdvOn=TRUE
./bk16.sh B16o_void_gen_latest_oblige_sold_track TypeOK,TrackVoid "" "$S7" "$D7" $BR Pure=TRUE STOPMAX=51 Oblige=TRUE
# alternative lengths (what D2-5 v14 names and does not take): general >= 37 (+ lead), small >= 58 (+ lead)
./bk16.sh B16o_void_gen_nonlatest_bg38 TypeOK,InvVoidReach,TrackVoid "" "$S7" "$D7" $BR Pure=TRUE STOPMAX=30 BG=38
./bk16.sh B16o_void_gen_latest_bg59 TypeOK,InvVoidReach,TrackVoid "" "$S7" "$D7" $BR Pure=TRUE STOPMAX=51 BG=59
./bk16.sh B16o_void_small_latest_bb59 TypeOK,InvVoidReach,TrackVoid "" "$S7" "$D7" $BR STOPMAX=51 BB=59
