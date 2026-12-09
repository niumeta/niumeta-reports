#!/usr/bin/env python3
"""hidscan.py   mechanical scan behind the VIEW reduction (R12-2 (10)): for every hidden ghost of CoreV16D1Auth list the lines
of the module (before `Spec ==`; comments stripped; Init, VARIABLES, tuple definitions and UNCHANGED lists excluded) in
which it is READ (occurs unprimed) - and say whether each such line is an update of a hidden ghost (`x' = ...`, x hidden;
allowed) or something else (not allowed: a guard or the update of a VIEW variable would read it)."""
import re, os
H = os.path.dirname(os.path.abspath(__file__))
HID = "smallDl t0 ovh ovhF badAuth reen lateForged gBad everEnd rej noform transEnd pure129 displaced recForged recNoSelf recNoD2 recOpen regress staleW minLeft xOther fSmall blkA blkR blkK xblk npd ovhA minLeftH bgap bgapH agedR lcs fx hE bgapE pidis pidA fbOld apxLate rmb rmT rmAged pis".split()
src = open(os.path.join(H, 'CoreV16D1Auth.tla')).read()
src = re.sub(r'\(\*.*?\*\)', '', src, flags=re.S)
body = src[src.index('Init =='):src.index('Spec ==')]
lines = [re.sub(r'\\\*.*$', '', l) for l in body.split('\n')]
# drop Init (up to the first blank line after it) and the tuple / UNCHANGED parts of lines
out = []; in_init = True
for l in lines:
    if in_init:
        if l.strip() == '': in_init = False
        continue
    l2 = re.sub(r'UNCHANGED\s*<<[^>]*>>', '', l); l2 = re.sub(r'UNCHANGED\s+\w+', '', l2)
    out.append(l2)
bad = 0; ok = 0
for v in HID:
    for l in out:
        for m in re.finditer(r'(?<![\w.])' + v + r'(?![\w\'])', l):
            # the line must be (part of) an update of a hidden variable: find the primed variable assigned on this line
            tgt = re.findall(r'(\w+)\'\s*=', l)
            if tgt and all(t in HID for t in tgt): ok += 1
            else:
                # continuation lines of a multi-line update: accept only if the line has no primed VIEW variable and is
                # not a guard line - reported for manual reading
                bad += 1; print('READ of %-10s outside a hidden update: %s' % (v, l.strip()[:150]))
print('hidden ghosts: %d; reads inside updates of hidden ghosts: %d; other reads (listed above, to be read by hand): %d' % (len(HID), ok, bad))
