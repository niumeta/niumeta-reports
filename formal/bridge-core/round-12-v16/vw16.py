#!/usr/bin/env python3
"""vw16.py <full run> <view run> [shown,shown,...]   soundness check of a VIEW at small scale: both runs were made with
-dump dot,actionlabels g.dot; every state is projected on the VIEW variables (= all variables except the hidden ghosts;
ghosts named in the third argument are in this VIEW); the two sets of projections must be equal."""
import re, sys, os
H = os.path.dirname(os.path.abspath(__file__))
HID = set("smallDl t0 ovh ovhF badAuth reen lateForged gBad everEnd rej noform transEnd pure129 displaced recForged recNoSelf recNoD2 recOpen regress staleW minLeft xOther fSmall blkA blkR blkK xblk npd ovhA minLeftH bgap bgapH agedR lcs fx hE bgapE pidis pidA fbOld apxLate rmb rmT rmAged pis".split())
if len(sys.argv) > 3: HID -= set(sys.argv[3].split(','))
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
