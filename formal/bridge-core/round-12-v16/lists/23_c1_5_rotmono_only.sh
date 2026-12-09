#!/bin/bash
# C.1 #5a, control "rotmono alone" again.  In V16o_5a_rotmono_only_e9 (list 22) the start point of rotmono followed the
# registry's matured read, which under "tsmono" still answers for TP days after the regression - the start point passed the
# regression although no checkpoint at or after it can ever be accepted there (model slip in a configuration that is NOT the
# v16 text; with "tseff" - every text run - nothing changes).  Module regenerated (one line); the control re-run.
. 〈模型目录〉/v16/defs16.sh; export TMO=2400
X VWR V16o_5a_rotmono_only_e9 $I3,TrackRm $D2T TsBack=1 "$E9" TMAX=63 "$NO_TE"
X VWR V16o_5a_rotmono_only_e9_coop $I3,TrackRm $D2T TsBack=1 "$E9" TMAX=63 "$NO_TE" Coop=TRUE PiUrg=TRUE
# hygiene: two regression pairs and two text runs on the regenerated module
./rg16.sh D13_3_fb_on_ns R16b_D13_3_fb_on_ns $M $O13; ./rg16.sh D13_2_gap R16b_D13_2_gap $M $O13
python3 cmp16.py R16b_D13_3_fb_on_ns=D13_3_fb_on_ns R16b_D13_2_gap=D13_2_gap > cmp_regress2.out 2>&1
echo "$(date +%H:%M:%S) NOTE regression after the one-line regeneration: $(tail -1 cmp_regress2.out) (cmp_regress2.out)" >> results.log
X VWR V16b_5a_live_d2tgt_e9 $I3,InvRmNoAge,PRm2,TrackRm $D2T TsBack=1 "$E9" TMAX=63 Coop=TRUE
X VWR V16b_5a_out12_45_d2tgt $I3,TrackRm $D2T TsBack=1 "$E9" TMAX=84 Coop=TRUE PiUrg=TRUE RegOut=12 RegBack=45 NBK=1
