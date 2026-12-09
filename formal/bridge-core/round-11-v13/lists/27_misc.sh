#!/bin/bash
# reference for D13c_2_a13_text_nd2_track (list 24): the v13 text with PiUrg, without the candidate
cd 〈模型目录〉/v13; export TMO=900
./rg13.sh D12c_a13_text_nodisp_track D13o_2_a13_text_piurg_track CoreV13D1Auth CoreV12D1Auth NoDispPi=FALSE V13=ALL PiUrg=TRUE INV=TypeOK,TrackRec,TrackPid
