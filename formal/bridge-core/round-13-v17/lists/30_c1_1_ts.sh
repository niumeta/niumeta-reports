#!/bin/bash
# C.1 #1 (v17), the R12-4.5 configurations WITHOUT rotmono: raw header time may go back by a day (TsBack = 1, LagX = 2),
# epoch lengths with 9; target = honest D2 chain / honest D1 chain.  Safety (InvNoFalse*) is run WITHOUT the obligation
# (TEXT=170, PiUrg FALSE): that graph contains the graph of the v17 text (the obligation only removes Tick steps), so an
# invariant that holds there holds under the text; the "t" runs repeat it under the text itself.  Negative control:
# without tseff => InvNoFalseDev.  Liveness: with the registry silent the honest chain rotates as usual and is never aged.
. 〈模型目录〉/v17/defs17.sh; export TMO=2400
X VWF V17n_5_no_tseff_dev InvNoFalseDev $D2T TsBack=1 "$E79" TMAX=49 "$NO_TE"
TEXT=170 X VWF V17n_5_no_tseff_dev_noob InvNoFalseDev $D2T TsBack=1 "$E79" TMAX=49 "$NO_TE"
# ---- safety, target D2
TEXT=170 F D17_5_d2tgt_e9_t45 TypeOK,$I3 $D2T TsBack=1 "$E9" TMAX=45
TEXT=170 X VWF V17_5_d2tgt_e9_t45 $I3 $D2T TsBack=1 "$E9" TMAX=45
TEXT=170 X VWF V17_5_d2tgt_e9_t63 $I3 $D2T TsBack=1 "$E9" TMAX=63
X VWF V17t_5_d2tgt_e9_t63 $I3 $D2T TsBack=1 "$E9" TMAX=63
TEXT=170 X VWF V17_5_d2tgt_e79_t42 $I3 $D2T TsBack=1 "$E79" TMAX=42
TEXT=170 X VWF V17_5_d2tgt_e79_t56_ts0 $I3 $D2T TsBack=0 "$E79" TMAX=56
C V17_5_d2tgt_e9_t63=V16o_5a_tseff_only_e9 V17_5_d2tgt_e9_t45=V16_5_d2tgt_e9_t45 D17_5_d2tgt_e9_t45=D16_5_d2tgt_e9_t45 V17_5_d2tgt_e79_t42=V16_5_d2tgt_e79_t42 V17_5_d2tgt_e79_t56_ts0=V16_5_d2tgt_e79_t56_ts0
# ---- liveness (Coop; v17 text): registry running / silent 12..(20, 30, 45, never); the D2 chain is never aged, no P-ii
for ob in "12 20" "12 30" "12 45"; do set -- $ob
  X VWF V17_5a_out${1}_${2}_d2tgt $I3,PNoAged,TrackRm $D2T TsBack=1 "$E9" TMAX=84 Coop=TRUE RegOut=$1 RegBack=$2 NBK=1
done
X VWF V17_5a_out12_never_d2tgt $I3,PNoAged,TrackRm $D2T TsBack=1 "$E9" TMAX=70 Coop=TRUE RegOut=12 NBK=1
X VWF V17_5a_live_d2tgt_e9 $I3,PNoAged,TrackRm $D2T TsBack=1 "$E9" TMAX=63 Coop=TRUE
X VWF V17_5a_live_d2tgt_e79 $I3,PNoAged,TrackRm $D2T TsBack=1 "$E79" TMAX=49 Coop=TRUE
TEXT=16 X VWR V17n_5a_out12_45_d2tgt_rotmono PNoAged,TrackRm $D2T TsBack=1 "$E9" TMAX=84 Coop=TRUE PiUrg=TRUE RegOut=12 RegBack=45 NBK=1
C V17_5a_out12_30_d2tgt=V16o_5a_out12_30_d2tgt_norm V17_5a_out12_45_d2tgt=V16o_5a_out12_45_d2tgt V17_5a_live_d2tgt_e9=V16_5a_live_d2tgt_e9
# ---- safety, target D1 (the large one last)
TEXT=170 X VWF V17_5_d1tgt_e9_t30 $I3 $D1T TsBack=1 "$E9" TMAX=30
X VWF V17_5a_live_d1tgt_e9 $I3,TrackRm,TrackBrakeGap13 $D1T TsBack=1 "$E9" TMAX=42 Coop=TRUE
TEXT=170 X VWF V17_5_d1tgt_e9 $I3 $D1T TsBack=1 "$E9" TMAX=42
C V17_5_d1tgt_e9_t30=V16_5_d1tgt_e9_t30 V17_5a_live_d1tgt_e9=V16_5a_live_d1tgt_e9 V17_5_d1tgt_e9=V16_5_d1tgt_e9
