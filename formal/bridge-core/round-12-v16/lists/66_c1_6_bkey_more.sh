#!/bin/bash
# C.1 #6, addendum.  (1) "direct" with P BEHIND in height (the .cfg of list 65 could not carry a negative literal: the run
# B16p_2s_direct_behind ended in a parse error): the constant is replaced by an MC definition.  (2) general branch: with the
# one-shard formula across shards the block branch is vacuous and the 9-day margin (35 d against 26 d) is all that is left.
cd 〈模型目录〉/v16; export TMO=900
TD='MultiMode="direct"'
MCX='HN == 0 - 5000' CFGEXTRA2='CONSTANT HOFF <- HN' ./bk16.sh B16p_2s_direct_behind TypeOK,ProbeNoRelease "" "$TD" HOFF=SKIP
./bk16.sh B16n_2s_gen_direct_ahead_drift9 TypeOK,InvI79 "" "$TD" Pure=TRUE HOFF=5000 DRIFTP=9
./bk16.sh B16o_2s_gen_first_drift9 TypeOK,InvI79,InvI16,TrackMargin "" 'MultiMode="first"' Pure=TRUE DRIFTP=9
# (3) D2-5 v14 measurement redone with n = 5 (the n = 7 runs of list 65 crawl: SYMMETRY over 7 seats = 5 040 permutations per
# state; stopped by PID / put on .skip).  T_act 4, T_stop 2, T_void 3; the adversary holds 2 keys from the start (CAPN): each
# of the 3 others is needed for the void.
BR='BrakeOn=TRUE TACT=4 TSTOP=2 TVOID=3 CAPN=2'
./bk16.sh B16n_void5_gen_nonlatest TypeOK,InvVoidReach "" $BR Pure=TRUE STOPMAX=30
./bk16.sh B16o_void5_gen_nonlatest_track TypeOK,InvI16,InvI79,TrackVoid "" $BR Pure=TRUE STOPMAX=30
./bk16.sh B16o_void5_gen_latest_track TypeOK,InvI16,InvI79,TrackVoid "" $BR Pure=TRUE STOPMAX=51
./bk16.sh B16o_void5_small_latest_track TypeOK,InvI15,InvI79,TrackVoid "" $BR STOPMAX=51
./bk16.sh B16n_void5_small_latest TypeOK,InvVoidReach "" $BR STOPMAX=51
# the node rule of D2-5 v14 (unbonded seats still sign the void) and nobody sells: reachable throughout
MCX='NoSale == sold = {}' CFGEXTRA2='CONSTRAINT NoSale' ./bk16.sh B16_void5_gen_latest_oblige TypeOK,InvVoidReach,TrackVoid "" $BR Pure=TRUE STOPMAX=51 Oblige=TRUE
./bk16.sh B16o_void5_gen_latest_oblige_sold_track TypeOK,TrackVoid "" $BR Pure=TRUE STOPMAX=51 Oblige=TRUE
# alternative lengths (named in D2-5 v14, not taken): general >= 37 (+ lead), small / latest general >= 58 (+ lead)
./bk16.sh B16o_void5_gen_nonlatest_bg38 TypeOK,InvVoidReach,TrackVoid "" $BR Pure=TRUE STOPMAX=30 BG=38
./bk16.sh B16o_void5_gen_latest_bg59 TypeOK,InvVoidReach,TrackVoid "" $BR Pure=TRUE STOPMAX=51 BG=59
./bk16.sh B16o_void5_small_latest_bb59 TypeOK,InvVoidReach,TrackVoid "" $BR STOPMAX=51 BB=59
./bk16.sh B16n_void5_gen_nonlatest_bg37 TypeOK,InvVoidReach "" $BR Pure=TRUE STOPMAX=30 BG=37
./bk16.sh B16n_void5_small_latest_bb58 TypeOK,InvVoidReach "" $BR STOPMAX=51 BB=58
# regression again on the regenerated module (only the brake-part definitions changed)
./bk16.sh B16r2_text_d0 TypeOK,InvI15,InvI79,InvPendingNotSelected,TrackMargin ""
./bk16.sh B16r2_gen_bg35 TypeOK,InvI15,InvI16,InvI79,TrackMargin "" Pure=TRUE
python3 cmp16.py B16r2_text_d0=B13_text_d0 B16r2_gen_bg35=B13_gen_bg35 > cmp_bkey2.out 2>&1
echo "$(date +%H:%M:%S) NOTE regression CoreV16BKey (regenerated): $(tail -1 cmp_bkey2.out) (cmp_bkey2.out)" >> results.log
