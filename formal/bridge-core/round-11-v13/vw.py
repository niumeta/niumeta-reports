#!/usr/bin/env python3
"""vw.py <full run> <view run>   soundness check of the VIEW reduction at small scale: both runs were made with
-dump dot,actionlabels g.dot; every state is projected on the VIEW variables; the two sets of projections must be equal
(the VIEW run then reaches exactly the projections of the full state graph)."""
import re, sys, os
H = os.path.dirname(os.path.abspath(__file__))
HID = set("smallDl t0 ovh ovhF badAuth reen lateForged gBad everEnd rej noform transEnd pure129 displaced recForged recNoSelf recNoD2 recOpen regress staleW minLeft xOther fSmall blkA blkR blkK xblk npd ovhA minLeftH bgap bgapH agedR lcs fx hE bgapE pidis pidA fbOld apxLate".split())
def load(run):
    out = set(); n = 0
    for l in open(os.path.join(H, 'runs', run, 'g.dot')):
        m = re.match(r'(-?\d+) \[label="(.*)"', l)
        if not m: continue
        n += 1
        parts = [x.strip() for x in m.group(2).split('\\n') if x.strip()]
        keep = [x for x in parts if not (re.match(r'/\\\\ (\w+) = ', x) and re.match(r'/\\\\ (\w+) = ', x).group(1) in HID)]
        out.add('|'.join(sorted(keep)))
    return n, out
a, A = load(sys.argv[1]); b, B = load(sys.argv[2])
print('full run: %d states, %d projections; view run: %d states, %d projections; projections equal: %s; only in full %d, only in view %d'
      % (a, len(A), b, len(B), A == B, len(A - B), len(B - A)))
