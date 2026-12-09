#!/bin/bash
# C.1 #5: D2-15 v13 / I-79 v13 in the B model (CoreV13BKey): binding counted from the LAST D1 roster, by identity, block
# count AND header time, CRV_BIND_BOOT 53 d (in-window small epoch) / CRV_BIND_GEN 35 d (general branch); pending item M
# variant A (the witness clause as a further lower bound: the largest applies).
cd 〈模型目录〉/v13; export TMO=900
I=TypeOK,InvI15,InvI79
# ---- regression: U14 = BB = 53 and the header-time branch only = D2-15 v12 ("late"); state count = TLA-10 B12_ue53_d0_n7 / _d2_n7
./bk13.sh B13r_eq12_ue53_d0_n7 $I "" U14=53 'BindMode="time"' 'WKS={0, 1, 2, 3, 4, 5, 6}'
./bk13.sh B13r_eq12_ue53_d2_n7 $I "" U14=53 'BindMode="time"' 'WKS={0, 1, 2, 3, 4, 5, 6}' DELTA=2
# ---- negative controls first
./bk13.sh B13n_blocks_fast $I "" 'BindMode="blocks"' BRATE=11                 # block count only, blocks 10 % fast
./bk13.sh B13n_blocks_fast_i15 TypeOK,InvI15 "" 'BindMode="blocks"' BRATE=11
./bk13.sh B13n_time_lead2 $I "" 'BindMode="time"' DRIFT=2                     # header time only, lead grown by 2 d
./bk13.sh B13n_time_lead11 $I "" 'BindMode="time"' DELTA=1 DRIFT=1
./bk13.sh B13n_and_d2 $I "" DELTA=2                                           # the strict inequality: snapshot lead exactly 2 d (N10-2)
./bk13.sh B13o_and_fast_lead2 $I "" BRATE=11 DRIFT=2                          # both branches beaten at once (observation)
./bk13.sh B13n_bykey $I "" 'KeyMode="key"' 'RK={15, 16, 22, 23}'              # binding by key: the seat changes its key
./bk13.sh B13n_bykey_i15 TypeOK,InvI15 "" 'KeyMode="key"' 'RK={15, 16, 22, 23}'
./bk13.sh B13n_ebmr_free $I "" 'EbmrMode="free"' 'ED={15, 22}'                # EBMR removal treated as a release
./bk13.sh B13n_req_nosel_off $I "" 'StartMode="req"' NoSelect=FALSE           # binding from the exit request only
./bk13.sh B13n_bb51 $I "" BB=51
./bk13.sh B13n_bb52_d1 $I "" BB=52 DELTA=1
# ---- positive: the text (and), clock lead below 2 d in every split; fast blocks alone do not release
./bk13.sh B13_text_d0 $I,InvPendingNotSelected,TrackMargin ""
./bk13.sh B13_text_d1 $I "" DELTA=1
./bk13.sh B13_text_drift1 $I "" DRIFT=1
./bk13.sh B13_text_d1_drift1 $I,TrackMargin "" DELTA=1 DRIFT=1                # the header-time branch alone would fail here (B13n_time_lead11)
./bk13.sh B13_text_drift2 $I "" DRIFT=2                                       # the block branch holds the line (B13n_time_lead2)
./bk13.sh B13_text_fast $I,TrackMargin "" BRATE=11                            # the time branch holds the line (B13n_blocks_fast)
./bk13.sh B13_text_slow $I "" BRATE=9
./bk13.sh B13_text_bykey_id $I "" 'RK={15, 16, 22, 23}'                       # key change does not shorten the binding
./bk13.sh B13_text_ebmr $I "" 'ED={15, 22}'                                   # EBMR removal is not an unbonding
./bk13.sh B13_text_nosel_off $I "" NoSelect=FALSE                             # counted from the last roster: still holds
./bk13.sh B13_text_n10 $I "" 'Seats={s1, s2, s3, s4, s5, s6, s7}' 'D1S={s1, s2, s3, s4, s5, s6, s7}' TACT=7 'XD={14, 15, 21}' 'CUTS={17, 23}'
./bk13.sh B13_text_n10_d1 $I "" 'Seats={s1, s2, s3, s4, s5, s6, s7}' 'D1S={s1, s2, s3, s4, s5, s6, s7}' TACT=7 'XD={14, 15, 21}' 'CUTS={17, 23}' DELTA=1
./bk13.sh B13p_release_reachable ProbeNoRelease ""
# ---- the general branch (a chain that rotates by pure signature: 129 epoch; captured D2 + bought D1 keys): 35 d
IP=TypeOK,InvI15,InvI16,InvI79
./bk13.sh B13_gen_bg35 $IP,TrackMargin "" Pure=TRUE
./bk13.sh B13_gen_bg35_d1_drift1 $IP "" Pure=TRUE DELTA=1 DRIFT=1
./bk13.sh B13_gen_bg35_fast $IP "" Pure=TRUE BRATE=11
./bk13.sh B13n_gen_bg26 $IP "" Pure=TRUE BG=26
./bk13.sh B13n_gen_bg26_i16 TypeOK,InvI16 "" Pure=TRUE BG=26
./bk13.sh B13o_gen_bg27 $IP "" Pure=TRUE BG=27
./bk13.sh B13n_gen_blocks_fast $IP "" Pure=TRUE 'BindMode="blocks"' BRATE=14
# ---- pending item M, variant A: a seat never in a D1 roster but in the witness set (s6); a seat in both (s5)
W='Seats={s1, s2, s3, s4, s5, s6} D1S={s1, s2, s3, s4, s5} WS={s5, s6}'; export PERM='{s1, s2, s3, s4}'
./bk13.sh B13_m_max $I,InvWitEv "" $W
./bk13.sh B13n_m_d1only TypeOK,InvWitEv "" $W 'WMode="d1only"'
./bk13.sh B13_m_d1only_crv $I "" $W 'WMode="d1only"'
./bk13.sh B13n_m_min $I,InvWitEv "" $W 'WMode="min"'
./bk13.sh B13n_m_wu32 TypeOK,InvWitEv "" $W WU=32
unset PERM
# ---- R11-M4 measurement again (the round-10 measurement; the binding plays no part)
HS='AdvOn=FALSE HonSwap=TRUE XD={}'; HC='CUTS={9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23}'
./bk13.sh B13m_exit_after_swap TypeOK,TrackExitAfterSwap "" $HS "$HC" 'WKS={0, 1, 2, 3, 4, 5, 6}'
