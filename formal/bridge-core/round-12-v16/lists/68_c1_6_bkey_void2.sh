#!/bin/bash
# C.1 #6 (5), corrections of list 15e.  (1) small epoch: with exit days {15, 20, 21} every exiting seat is still in the roster
# of day 14, later than act[0] (the small epoch of day 7): its release (day 67) is past the end of (c) and the runs
# B16o_void5_small_latest_track / B16n_void5_small_latest / _bb59 / _bb58 of list 15e are vacuous.  Redone with an exit day
# before the boundary of day 14 ({13, 15, 20}).  (2) B16_void5_gen_latest_oblige: TLC checks invariants also on states that
# violate a CONSTRAINT - "nobody sells" is put into the invariant instead.
cd 〈模型目录〉/v16; export TMO=900 NOSKIP=1
BR='BrakeOn=TRUE TACT=4 TSTOP=2 TVOID=3 CAPN=2 TMAX=72'; CU='CUTS={16}'; XS='XD={13, 15, 20}'; XD='XD={15, 20, 21}'
./bk16.sh B16o_void5_small_latest_track TypeOK,InvI15,InvI79,TrackVoid "" $BR "$CU" "$XS" STOPMAX=51
./bk16.sh B16n_void5_small_latest TypeOK,InvVoidReach "" $BR "$CU" "$XS" STOPMAX=51
./bk16.sh B16o_void5_small_latest_bb59 TypeOK,InvVoidReach,TrackVoid "" $BR "$CU" "$XS" STOPMAX=51 BB=59
./bk16.sh B16n_void5_small_latest_bb58 TypeOK,InvVoidReach "" $BR "$CU" "$XS" STOPMAX=51 BB=58
MCX='InvVoidReachNoSale == sold = {} => InvVoidReach' ./bk16.sh B16_void5_gen_latest_oblige TypeOK,InvVoidReachNoSale "" $BR "$CU" "$XD" Pure=TRUE STOPMAX=51 Oblige=TRUE
MCX='InvVoidReachNoSale == sold = {} => InvVoidReach' ./bk16.sh B16n_void5_gen_latest_nooblige_nosale TypeOK,InvVoidReachNoSale "" $BR "$CU" "$XD" Pure=TRUE STOPMAX=51
