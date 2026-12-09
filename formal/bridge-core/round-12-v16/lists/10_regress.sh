#!/bin/bash
# Regression of round 12: CoreV16D1Auth with V14 = {} (neutral round-12 constants) against the final round-11 module
# CoreV13D1Auth - replays of round-11 runs that were made with the final module; cmp16.py compares distinct / generated
# states, verdict and tracked maxima.  Then the two candidates of round 11 that are text now: C13 {"x"} = V14 {"x"}.
cd 〈模型目录〉/v16; export TMO=1200
M=CoreV16D1Auth; O=CoreV13D1Auth
P=""
R() { ./rg16.sh "$1" "R16_$1" $M $O; P="$P R16_$1=$1"; }
for n in D13_3_fb_on_ns D13o_3_regout30_fb_on D13c_3_regout30_fbwait D13_6_a51_on_safe D13x_6_ts_on_dev D13_2_gap D13_2_l4_on D13_2_gap_adv \
         D13_6_c14_on_e7 D13_6_a51_ovh_cap D13c_2_l4_nd2_t200 D13n_6_ts_off_exec D13_6_ts_back0_lag2 D13c_6_ts_on_rotmono_e9_t45 \
         D13_6_ts_on_exec_e9_t45 D13_2_a13_text_track V13_1b_ns_lt_e79_t63 V13c_2_gap_e79_nd2 D13_3_fb_on_sigkeep D13f_7b_dev_e7; do R $n; done
# candidate switch of round 11 = text switch of round 12 (same formula): C13 {"nodisp2"} -> V14 {"nodisp2"}; the same for fbwait
./rg16.sh V13c_2_gap_e79_nd2 R16e_gap_e79_nd2_as_v14 $M $O 'C13={}' 'V14={"nodisp2"}'; P="$P R16e_gap_e79_nd2_as_v14=V13c_2_gap_e79_nd2"
./rg16.sh D13c_3_fbwait R16e_fbwait_as_v14 $M $O 'C13={}' 'V14={"fbwait"}'; P="$P R16e_fbwait_as_v14=D13c_3_fbwait"
./rg16.sh D13c_3_regout30_fbwait R16e_regout30_fbwait_as_v14 $M $O 'C13={}' 'V14={"fbwait"}'; P="$P R16e_regout30_fbwait_as_v14=D13c_3_regout30_fbwait"
python3 cmp16.py $P > cmp_regress.out 2>&1; tail -1 cmp_regress.out
echo "$(date +%H:%M:%S) NOTE regression list 10: $(tail -1 cmp_regress.out) (cmp_regress.out)" >> results.log
