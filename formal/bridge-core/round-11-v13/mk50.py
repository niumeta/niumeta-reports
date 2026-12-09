#!/usr/bin/env python3
"""Round 11 (generator, kept for the record): lists/5x_*.sh = C.1 #6 (b): round-10 runs of CoreV12D1Auth replayed verbatim on
CoreV13D1Auth with the v13 text ON (V13 = ALL; NoDispPi stays what it was: FALSE in these runs).  New name = D13b + the
old name without 'D12'.  Positives: TLA-10 C.1 #1 (a)(c) representatives, #2, #3, #4, #5, #6 (A'), #7, #8, #9 and the A group;
negatives / probes: every D12bn_ / D12ban_ / D12bp_ (the 48 of TLA-9) and every D12n_ / D12x_ / D12p_ of TLA-10.
pairs13.txt = "new=old" for cmpres13.py."""
import re, os
H = os.path.dirname(os.path.abspath(__file__))
rows = {}
for l in open(os.path.join(H, '..', 'v12', 'results.log')):
    m = re.match(r'(\S+) GEN (\S+) (\S+) \| (.*?) \| (.*?)\| (.*?) \| depth (\S+) \| exit=(\d+) wall=(\d+)s workers=(\d+)', l)
    if m: rows[m.group(3)] = (m.group(2), m.group(4), int(m.group(9)))
pos = '''D12_1a_lead_ns_lt_tp1 D12_1a_lead_ns_lt_tp2 D12_1a_lead_ns_lt_tp3 D12_1c_d2tgt_lag0 D12_1c_d2tgt_lag1 D12_1c_d1tgt_d2cap
D12_2_ep_strict_lt D12_2_ep_ns_lt D12_2_ep_ns_lt_p2 D12_3a_d2_e7 D12_3a_d2_e9 D12_3a_d2_e79 D12_3a_d2_e789
D12_4b_heldwitness_cap129 D12_4b_forged_never_held D12_4d_hold_forged_small_witok D12_4d_hold_forged_small D12_4d_hold_cell_text_lit
D12_4d_hold_stay_23d D12_4d_gap_held12 D12o_4d_hold_veto1
D12_5_xhead_mono D12_5_xhead_veto1_lat0_mono D12_5_xhead_veto1_lat1_mono D12_5_xhead_veto2_lat0_mono D12_5_xhead_veto2_lat1_mono
D12_5_xhead_veto3_lat0_mono D12_5_xhead_veto3_lat1_mono D12_5_xhead_fallback D12_5_fallback_pc1f D12_5_fallback_reach D12_5_stay_e79
D12_5_stay_e7 D12_5a_latest_e5_1 D12_5a_latest_e5_26 D12_5b_plat1 D12o_5a_oldfinal_nosigkeep D12o_5b_plat1_23
D12b_6_ovh_cap D12b_6_ovh_nocoop D12b_6_ovh_coop D12b_6_regout_window D12b_6_ovh_grad_cap D12_7_cos D12o_7_approve_old_reachable
D12_8_d2_pii_pi D12_9_nostop_t63
D12b_13_d212_d2closed_d2cap D12b_13_d212_d2open_d2cap D12b_13_d212_honest_d2 D12b_7_cap129_small_stay D12b_4_heldwitness_cap129
D12b_9_cell_ownrec D12b_9_cell_ownrec_cap D12b_a_1_stay_e79'''.split()
pos += [n for n in rows if n.startswith('D12ba_') and rows[n][2] <= 150]
big = 'D12_3b_spring_capto28_iso D12o_5_xhead_veto3_lat1_mono_ns D12_8b_pii_then_piii D12_9_stop_t63'.split()
neg = [n for n in rows if re.match(r'D12(bn|ban|bp|n|x|p)_', n)]
miss = [n for n in pos + big if n not in rows or rows[n][0] != 'CoreV12D1Auth']
assert not miss, miss
def emit(fn, names, title):
    out = ['#!/bin/bash', '# ' + title, 'cd 〈模型目录〉/v13', 'M=CoreV13D1Auth; O=CoreV12D1Auth']
    for n in names:
        w = rows[n][2]; tmo = min(3000, int(w * 1.6) + 180)
        out.append('TMO=%d ./rg13.sh %s D13b%s $M $O V13=ALL' % (tmo, n, n[3:]))
    open(os.path.join(H, 'lists', fn), 'w').write('\n'.join(out) + '\n'); os.chmod(os.path.join(H, 'lists', fn), 0o755)
def chunks(names, lim):
    c = []; t = 0
    for n in names:
        if c and t + rows[n][2] > lim: yield c; c = []; t = 0
        c.append(n); t += rows[n][2] + 8
    if c: yield c
k = 0
for c in chunks(neg, 600): k += 1; emit('50_neg_%02d.sh' % k, c, 'C.1 #6 (b) negatives / probes of TLA-9 / TLA-10 under V13 = ALL, part %d' % k)
k = 0
for c in chunks(pos, 900): k += 1; emit('52_pos_%02d.sh' % k, c, 'C.1 #6 (b) positives of TLA-10 under V13 = ALL, part %d' % k)
k = 0
for c in chunks(big, 1500): k += 1; emit('58_posbig_%02d.sh' % k, c, 'C.1 #6 (b) large positives of TLA-10 under V13 = ALL, part %d' % k)
open(os.path.join(H, 'pairs13.txt'), 'w').write('\n'.join('D13b%s=%s' % (n[3:], n) for n in neg + pos + big) + '\n')
print(len(neg), 'negatives', sum(rows[n][2] for n in neg), 's;', len(pos), 'positives', sum(rows[n][2] for n in pos), 's;', len(big), 'big', sum(rows[n][2] for n in big), 's')
