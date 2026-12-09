#!/bin/bash
# C.1 #4: R13-L3 third branch.  The chain is aged; a P-i is proposed the moment it is possible (by the adversary or by
# anybody: PiUrg); inside its 21-day time lock Working falls back; at readyAt the P-i writes the SMALL matured head record:
# the chain is fresh again, still without authority (ghost pis).  Working returns to 129 (t0 with T0Stay = the day of that
# return): how long until a 129 record is act[0]?  TrackRec3 = recovery time on exactly these paths; TrackRec = all paths.
. 〈模型目录〉/v16/defs16.sh; export TMO=1800
A='SunH=14 SunE=14 V10=ALL PiUrg=TRUE T0Stay=TRUE'
# the branch is reachable (probe: violated = reachable; full graph, for the trace)
F D16p_4_third_reach TypeOK,PNoPiSmall $A TMAX=84
F D16_4_third_e7 TypeOK,TrackRec,TrackRec3,InvPiNotDisplaced $A TMAX=112
X VWT V16_4_third_e7 TrackRec,TrackRec3,InvPiNotDisplaced $A TMAX=112
X VWT V16_4_third_e7_p24 P3B24,PB24 $A TMAX=112
X VWT V16n_4_third_e7_p23 P3B23 $A TMAX=112
X VWT V16_4_third_e79 TrackRec,TrackRec3,InvPiNotDisplaced $A TMAX=112 "$E79"
X VWT V16_4_third_e79_t140 TrackRec,TrackRec3 $A TMAX=140 "$E79"
X VWT V16_4_third_e789 TrackRec,TrackRec3 $A TMAX=112 'ELEN={7, 8, 9}'
# strict header time (the round-9 reading of the 23-day figure)
X VWT V16o_4_third_e79_strict TrackRec,TrackRec3 $A TMAX=112 "$E79" 'TS="strict"' 'CMP="le"'
# the same under the v13 text (reference: what the third branch costs there) and the v12 text (the fallback branch at t0 + 23)
TEXT=13 X VWT V16o_4_third_e79_v13text TrackRec,TrackRec3 $A TMAX=112 "$E79" 'V14={"trk"}'
# with the execution co-signature late / a voided veto on the P-iii that follows
X VWT V16o_4_third_e79_xlat2 TrackRec,TrackRec3 $A TMAX=112 "$E79" XLAT=2
X VWT V16o_4_third_e79_veto1 TrackRec,TrackRec3 $A TMAX=112 "$E79" VK=1 VLAT=1
