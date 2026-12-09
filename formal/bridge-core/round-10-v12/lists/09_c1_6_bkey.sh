#!/bin/bash
# C.1 #6: R11-H1 (b) - I-15 / I-16 / I-79 with bought keys of unbonded signers; R11-M4 measurement.  CoreV12BKey.
cd "$(dirname "$0")/.."; export TMO=900
S7='Seats={s1, s2, s3, s4, s5, s6, s7}'; I=TypeOK,InvI15,InvI79
# exit requests on the days around the last two boundaries before the cut; the cut on one of four days (the full default of
# bk12.sh - nine request days, eight cut days - is 35 M states for 5 seats: B12_ue53_d0_n7 of the smoke run)
XDs='XD={13, 14, 15, 20, 21, 22}'; CUTs='CUTS={16, 17, 18, 23}'
BK() { n=$1; i=$2; p=$3; shift 3; ./bk12.sh "$n" "$i" "$p" "$XDs" "$CUTs" "$@"; }
# negative first: the unbonding period in force today (35 d) = the six-step sequence of joint review v11 R11-H1
BK B12x_ue35_d0_n7 TypeOK,InvI15 "" UE=35
BK B12x_ue35_d0_n7_i79 TypeOK,InvI79 "" UE=35
BK B12_noapx_ue35_d0_n7 $I "" UE=35 ApxOn=FALSE
# UE^boot = 53 / 52 / 51, header time 0..2 d ahead of the Ethereum clock; n = 7 (T_act 5) and n = 10 (T_act 7)
for ue in 53 52 51; do for d in 0 1 2; do BK B12_ue${ue}_d${d}_n7 $I "" UE=$ue DELTA=$d; done; done
for d in 0 1 2; do BK B12_ue53_d${d}_n10 $I "" UE=53 DELTA=$d "$S7" TACT=7 'XD={14, 15, 21}' 'CUTS={17, 23}'; done
BK B12_ue54_d2_n7 $I "" UE=54 DELTA=2
# where the unbonding clock starts / "an unbonding seat is not selected" (D2-15): 2 x 2
BK B12n_req_nosel_off TypeOK,InvI15 "" 'StartMode="req"' NoSelect=FALSE
BK B12_req_nosel_on   $I "" 'StartMode="req"' NoSelect=TRUE
BK B12_late_nosel_off $I "" NoSelect=FALSE
# I-16 / I-79 for a chain that rotates by pure signature (129 epoch / D2): 26 d < 35 d
BK B12_pure_ue35_d0 TypeOK,InvI15,InvI16,InvI79 "" Pure=TRUE UE=35
BK B12_pure_ue35_d2 TypeOK,InvI15,InvI16,InvI79 "" Pure=TRUE UE=35 DELTA=2
BK B12n_pure_ue26_d0 TypeOK,InvI16 "" Pure=TRUE UE=26
# R11-M4: honest hot swap after the registry stopped; is the exit open at executeHot?  (signing age of act[0])
HS='AdvOn=FALSE HonSwap=TRUE XD={}'; HC='CUTS={9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23}'
BK B12m_exit_after_swap TypeOK,TrackExitAfterSwap "" $HS "$HC"
BK B12m_exit_reachable ProbeNoExitAtExec "" $HS "$HC"
BK B12m_noexit_reachable ProbeExitAlways "" $HS "$HC"
BK B12m_exit_after_swap_noapx TypeOK,TrackExitAfterSwap "" $HS "$HC" ApxOn=FALSE
