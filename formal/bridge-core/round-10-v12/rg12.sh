#!/bin/bash
# usage: rg12.sh <round-9 run name> <new name> <new module> <old module> [INV=a,b,c] [K=V overrides / additions ...]
# Replays a round-9 run (../v11/runs/<name>/MC_<name>.tla + .cfg, taken verbatim: constants, invariants, MCEXTRA, constraints)
# on another module.  Constants given as K=V replace the round-9 value or are appended (the round-10 constants).
# INV=...  replaces the INVARIANT list.  The round-10 constants of CoreV12D1Auth get their neutral values unless overridden.
HERE="$(cd "$(dirname "$0")" && pwd)"; old="$1"; name="$2"; mod="$3"; omod="$4"; shift 4
# deferred runs: a name listed in .skip is not run now (NOSKIP=1 runs it); one NOTE line per deferral
if [ -z "${NOSKIP:-}" ] && grep -qxF "$name" "$HERE/.skip" 2>/dev/null; then echo "$(date +%H:%M:%S) NOTE deferred $name (.skip)" >> "$HERE/results.log"; exit 0; fi
o="$HERE/../v11/runs/$old"; [ -f "$o/MC_$old.cfg" ] || { echo "no such round-9 run $old"; exit 2; }
src="$HERE/$mod.tla"; for d in ../v11 ../v10 ../v9; do [ -f "$src" ] || src="$HERE/$d/$mod.tla"; done
d="$HERE/runs/$name"; mkdir -p "$d"; rm -f "$d/$mod.tla"; cp "$src" "$d/$mod.tla"
sed -e "s/MODULE MC_$old /MODULE MC_$name /" -e "s/^EXTENDS $omod, TLC/EXTENDS $mod, TLC/" -e 's/^ASSUME TLCSet(1, 0).*$/ASSUME \\A i \\in 1..16 : TLCSet(i, 0)/' "$o/MC_$old.tla" > "$d/MC_$name.tla"
grep -q "^EXTENDS $mod, TLC" "$d/MC_$name.tla" || { echo "EXTENDS not rewritten ($old)"; exit 2; }
# MCADD (environment): extra definitions appended to the replayed MC module
if [ -n "${MCADD:-}" ]; then python3 - "$d/MC_$name.tla" "$MCADD" <<'PY2'
import sys
p, add = sys.argv[1], sys.argv[2]; s = open(p).read().rstrip('\n'); assert s.endswith('====')
open(p, 'w').write(s[:-4] + add + '\n====\n')
PY2
fi
python3 - "$o/MC_$old.cfg" "$d/MC_$name.cfg" "$mod" "$@" <<'PY'
import sys, re
src, dst, mod = sys.argv[1:4]; ov = sys.argv[4:]
neutral = {'V12': '{}', 'Role': '"D1"', 'LagX': '0', 'ESEQ': '0', 'CapTo': '999', 'PiUrg': 'FALSE', 'StopOn': 'FALSE', 'OthCap': 'FALSE',
           'CosOn': 'FALSE', 'SigKeep': 'FALSE', 'E5': '1', 'PLAT': '0', 'NoDispPi': 'FALSE'} if mod == 'CoreV12D1Auth' else {}
pres = {'V12': {'ALL': '{"hold12", "pgenrole"}'}}
inv = None; kv = dict(neutral)
for a in ov:
    k, v = a.split('=', 1)
    if k == 'INV': inv = v.split(',')
    else: kv[k] = pres.get(k, {}).get(v, v)
out = []; seen = set(); incons = False
for l in open(src).read().split('\n'):
    m = re.match(r'  (\w+) = (.*)$', l)
    if l.startswith('CONSTANTS'): incons = True; out.append(l); continue
    if incons and m:
        k = m.group(1)
        if k in kv: out.append('  %s = %s' % (k, kv[k])); seen.add(k)
        else: out.append(l)
        continue
    if incons and not m:
        for k, v in kv.items():
            if k not in seen: out.append('  %s = %s' % (k, v)); seen.add(k)
        incons = False
    if l.startswith('INVARIANT') and inv is not None: continue
    out.append(l)
if inv is not None: out += ['INVARIANT ' + i for i in inv if i]
open(dst, 'w').write('\n'.join([x for x in out if x != '']) + '\n')
PY
[ -n "${CFGEXTRA:-}" ] && echo "$CFGEXTRA" >> "$d/MC_$name.cfg"
par="replay of round-9 $old on $mod: $*"; echo "$par" > "$d/params.txt"
TMO="${TMO:-420}" "$HERE/run12.sh" "$name" ${EXTRA:-}
"$HERE/log12.sh" "$mod" "$name" "$par"
