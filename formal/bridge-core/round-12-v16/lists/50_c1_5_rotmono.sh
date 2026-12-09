#!/bin/bash
# C.1 #5 and #5a: rotmono (CRV-NODE-3 v16: start point = newest checkpoint verified locally AND registered) x the monotone
# envelope (D2-16 v14).  Block producers may set the RAW header time back (TsBack = 1, LagX = 2); real epoch length contains
# 9 d (O11-6).  Targets: the honest D2 chain (captured D1 produces the blocks and co-signs every P-ii the contract accepts)
# and the honest D1 chain (129 epoch, pure-signature rotation; captured D2).  Registry running / silent for a while.
#  safety  : InvNoFalseDev /\ InvNoFalseProp /\ InvNoFalseExec (I-74 v14)
#  liveness: with Coop (the honest chain rotates the day it can) - rmb (days in a row a rotate is refused by rotmono alone),
#            rmT (episode until the chain is fresh and has nothing left to rotate to), InvRmNoAge (never aged while held)
#  negative: C13 "rotmono" (the TLA-11 reading: the start point never moves) with the registry running;
#            "rm_strict" (rotmono refuses equal header times);  controls: tseff alone, rotmono alone, neither (v13 text)
. 〈模型目录〉/v16/defs16.sh; export TMO=2400
C13RM='C13={"rotmono"}'; STR='Mode={"d2_final", "rm_strict"}'
# ---- negatives and controls first (small)
X VWR V16n_5_neither_dev InvNoFalseDev $D2T TsBack=1 "$E79" TMAX=49 'V14={"nodisp2", "fbwait"}'
X VWR V16n_5a_c13_noage InvRmNoAge,TrackRm $D2T TsBack=1 "$E9" TMAX=63 Coop=TRUE "$NO_RM" "$C13RM"
X VWR V16n_5a_c13_prm3 PRm3 $D2T TsBack=1 "$E9" TMAX=63 Coop=TRUE "$NO_RM" "$C13RM"
X VWR V16o_5a_c13_track $I3,TrackRm $D2T TsBack=1 "$E9" TMAX=63 Coop=TRUE "$NO_RM" "$C13RM" PiUrg=TRUE
X VWR V16n_5_strict_idle InvRmIdle $D2T TsBack=0 "$E9" TMAX=45 Coop=TRUE "$STR"
X VWR V16n_5_strict_regout_noage InvRmNoAge,TrackRm $D2T TsBack=0 "$E9" TMAX=63 Coop=TRUE "$STR" RegOut=12
X VWR V16o_5_strict_track TrackRm,InvRmNoAge $D2T TsBack=0 "$E9" TMAX=45 Coop=TRUE "$STR"
# ---- equal header times are NOT refused: no regression (TsBack = 0; the header time may stall for LagX days = equal times)
X VWR V16_5_eq_ok $I3,InvRmIdle,InvRmNoAge $D2T TsBack=0 "$E9" TMAX=63 Coop=TRUE
X VWR V16_5_eq_ok_regout $I3,InvRmIdle,InvRmNoAge $D2T TsBack=0 "$E9" TMAX=63 Coop=TRUE RegOut=12
# ---- #5a liveness positive, registry running: SPLAG 0 / 1 / 2
X VWR V16_5a_live_d2tgt_e9 $I3,InvRmNoAge,PRm2,TrackRm $D2T TsBack=1 "$E9" TMAX=63 Coop=TRUE
X VWR V16n_5a_live_d2tgt_e9_prm1 PRm1 $D2T TsBack=1 "$E9" TMAX=63 Coop=TRUE
X VWR V16_5a_live_d2tgt_e9_lag0 $I3,InvRmNoAge,InvRmIdle,TrackRm $D2T TsBack=1 "$E9" TMAX=63 Coop=TRUE SPLAG=0
X VWR V16_5a_live_d2tgt_e9_lag2 $I3,InvRmNoAge,PRm3,TrackRm $D2T TsBack=1 "$E9" TMAX=63 Coop=TRUE SPLAG=2
X VWR V16_5a_live_d2tgt_e79 $I3,InvRmNoAge,PRm2,TrackRm $D2T TsBack=1 "$E79" TMAX=49 Coop=TRUE
X VWR V16_5a_live_d1tgt_e9 $I3,InvRmNoAge,PRm2,TrackRm $D1T TsBack=1 "$E9" TMAX=42 Coop=TRUE
# ---- #5a, registry silent at the same time: outage RegOut .. RegBack - 1 (one regression per run: NBK = 1)
for ob in "12 20" "12 30" "12 45"; do set -- $ob
  X VWR V16o_5a_out${1}_${2}_d2tgt $I3,TrackRm $D2T TsBack=1 "$E9" TMAX=84 Coop=TRUE PiUrg=TRUE RegOut=$1 RegBack=$2 NBK=1
done
X VWR V16o_5a_out12_never_d2tgt $I3,TrackRm $D2T TsBack=1 "$E9" TMAX=70 Coop=TRUE PiUrg=TRUE RegOut=12 NBK=1
X VWR V16o_5a_out12_30_d2tgt_norm $I3,TrackRm,InvRmNoAge $D2T TsBack=1 "$E9" TMAX=84 Coop=TRUE PiUrg=TRUE RegOut=12 RegBack=30 NBK=1 "$NO_RM"
X VWR V16o_5a_out12_30_d1tgt $I3,TrackRm,TrackBrakeGap13 $D1T TsBack=1 "$E9" TMAX=84 Coop=TRUE PiUrg=TRUE RegOut=12 RegBack=30 NBK=1
# ---- controls: one of the two alone
X VWR V16o_5a_tseff_only_e9 $I3 $D2T TsBack=1 "$E9" TMAX=63 "$NO_RM"
X VWR V16o_5a_rotmono_only_e9 $I3,TrackRm $D2T TsBack=1 "$E9" TMAX=63 "$NO_TE"
# ---- #5 safety, exhaustive: honest D1 target chain / D2 target chain, TsBack 0 and 1 (not Coop: the honest chain may also wait)
X VWF V16_5_d1tgt_e9 $I3 $D1T TsBack=1 "$E9" TMAX=42
X VWF V16_5_d1tgt_e9_t56 $I3 $D1T TsBack=1 "$E9" TMAX=56
X VWF V16_5_d1tgt_e79 $I3 $D1T TsBack=1 "$E79" TMAX=42
X VWF V16_5_d2tgt_e9_t63 $I3 $D2T TsBack=1 "$E9" TMAX=63
X VWF V16_5_d2tgt_e79_t56 $I3 $D2T TsBack=1 "$E79" TMAX=56
F D16_5_d2tgt_e9_t45 TypeOK,$I3 $D2T TsBack=1 "$E9" TMAX=45
X VWF V16_5_d2tgt_e9_t45 $I3 $D2T TsBack=1 "$E9" TMAX=45
X VWF V16_5_d2tgt_e79_t56_ts0 $I3 $D2T TsBack=0 "$E79" TMAX=56
