#!/bin/bash
# C.2 #10: second-person review of CoreV12BKey (TLA-10 R10-6: "no second-person review").  Reviewer = the round-11 agent
# (did not write the module).  CoreV12BKeyR = the round-10 module + one reviewer mutation (LiMode) + two reviewer properties.
cd 〈模型目录〉/v13; export TMO=900
M=CoreV12BKeyR; O=CoreV12BKey; L='LiMode="last"'
# neutral = the round-10 module (state count of B12_ue53_d0_n7)
./rg13.sh B12_ue53_d0_n7 B13v_ue53_d0_n7 $M $O "$L" INV=TypeOK,InvI15,InvI79,InvSoldOut,InvStartLate
# the round-10 negative controls again
./rg13.sh B12x_ue35_d0_n7 B13vn_ue35_d0_n7 $M $O "$L"
./rg13.sh B12_ue53_d2_n7 B13vn_ue53_d2_n7 $M $O "$L"
./rg13.sh B12n_req_nosel_off B13vn_req_nosel_off $M $O "$L"
./rg13.sh B12n_pure_ue26_d0 B13vn_pure_ue26_d0 $M $O "$L"
./rg13.sh B12_noapx_ue35_d0_n7 B13v_noapx_ue35_d0_n7 $M $O "$L"
# the reviewer's property finds the same violations
./rg13.sh B12x_ue35_d0_n7 B13vn_ue35_soldout $M $O "$L" INV=TypeOK,InvSoldOut
./rg13.sh B12_ue53_d2_n7 B13vn_ue53_d2_soldout $M $O "$L" INV=TypeOK,InvSoldOut
# reviewer mutation: 'last entry' read as 'first entry'
./rg13.sh B12_late_nosel_off B13vn_first_nosel_off $M $O 'LiMode="first"'
./rg13.sh B12_ue53_d0_n7 B13vo_first_nosel_on $M $O 'LiMode="first"'
./rg13.sh B12_late_nosel_off B13v_late_nosel_off $M $O "$L" INV=TypeOK,InvI15,InvI79,InvSoldOut,InvStartLate
# the restriction of the exit-request days (XD) does not hide anything: every day between the first boundary and the cut
./rg13.sh B12_ue53_d0_n7 B13v_xd_all_cut17 $M $O "$L" 'XD={6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23}' 'CUTS={17}' 'Seats={s1, s2, s3, s4, s5}'
./rg13.sh B12_ue53_d0_n7 B13v_xd_all_cut23 $M $O "$L" 'XD={6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23}' 'CUTS={23}' 'Seats={s1, s2, s3, s4, s5}'
