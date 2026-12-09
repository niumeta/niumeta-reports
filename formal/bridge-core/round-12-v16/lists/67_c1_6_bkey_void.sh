#!/bin/bash
# C.1 #6 (5) once more, cut down (the n = 5 runs of list 15b with four cut days, six exit days and horizon 100 need > 3e7
# states each): one cut day, exit requests on three days, horizon 72 (a stop of an epoch older than 58 d does not exist).
cd 〈模型目录〉/v16; export TMO=900 NOSKIP=1   # (the names put on .skip for list 15b are run here)
BR='BrakeOn=TRUE TACT=4 TSTOP=2 TVOID=3 CAPN=2 TMAX=72'; CU='CUTS={16}'; XD='XD={15, 20, 21}'
./bk16.sh B16o_void5_gen_nonlatest_track TypeOK,InvI16,InvI79,TrackVoid "" $BR "$CU" "$XD" Pure=TRUE STOPMAX=30
./bk16.sh B16o_void5_gen_latest_track TypeOK,InvI16,InvI79,TrackVoid "" $BR "$CU" "$XD" Pure=TRUE STOPMAX=51
./bk16.sh B16o_void5_small_latest_track TypeOK,InvI15,InvI79,TrackVoid "" $BR "$CU" "$XD" STOPMAX=51
./bk16.sh B16n_void5_small_latest TypeOK,InvVoidReach "" $BR "$CU" "$XD" STOPMAX=51
./bk16.sh B16n_void5_gen_latest TypeOK,InvVoidReach "" $BR "$CU" "$XD" Pure=TRUE STOPMAX=51
# the node rule of D2-5 v14 (unbonded seats still sign the void) and nobody sells: reachable throughout
MCX='NoSale == sold = {}' CFGEXTRA2='CONSTRAINT NoSale' ./bk16.sh B16_void5_gen_latest_oblige TypeOK,InvVoidReach,TrackVoid "" $BR "$CU" "$XD" Pure=TRUE STOPMAX=51 Oblige=TRUE
./bk16.sh B16o_void5_gen_latest_oblige_sold_track TypeOK,TrackVoid "" $BR "$CU" "$XD" Pure=TRUE STOPMAX=51 Oblige=TRUE
# alternative lengths (named in D2-5 v14, not taken): general non-latest >= 37 (+ lead), latest / small >= 58 (+ lead)
./bk16.sh B16o_void5_gen_nonlatest_bg38 TypeOK,InvVoidReach,TrackVoid "" $BR "$CU" "$XD" Pure=TRUE STOPMAX=30 BG=38
./bk16.sh B16n_void5_gen_nonlatest_bg37 TypeOK,InvVoidReach "" $BR "$CU" "$XD" Pure=TRUE STOPMAX=30 BG=37
./bk16.sh B16o_void5_gen_latest_bg59 TypeOK,InvVoidReach,TrackVoid "" $BR "$CU" "$XD" Pure=TRUE STOPMAX=51 BG=59
./bk16.sh B16o_void5_small_latest_bb59 TypeOK,InvVoidReach,TrackVoid "" $BR "$CU" "$XD" STOPMAX=51 BB=59
./bk16.sh B16n_void5_small_latest_bb58 TypeOK,InvVoidReach "" $BR "$CU" "$XD" STOPMAX=51 BB=58
# regression again on the regenerated module (only the brake-part definitions changed)
./bk16.sh B16r2_text_d0 TypeOK,InvI15,InvI79,InvPendingNotSelected,TrackMargin ""
./bk16.sh B16r2_gen_bg35 TypeOK,InvI15,InvI16,InvI79,TrackMargin "" Pure=TRUE
python3 cmp16.py B16r2_text_d0=B13_text_d0 B16r2_gen_bg35=B13_gen_bg35 > cmp_bkey2.out 2>&1
echo "$(date +%H:%M:%S) NOTE regression CoreV16BKey (regenerated): $(tail -1 cmp_bkey2.out) (cmp_bkey2.out)" >> results.log
