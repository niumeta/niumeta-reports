#!/bin/bash
# usage: rg19.sh <old run name> <new name> <new module> <old module> [INV=a,b,c] [K=V overrides / additions ...]
# Replays an earlier run verbatim (MC_<old>.tla + .cfg: constants, invariants, MCEXTRA, constraints) on another module.
# The old run is looked up in ../v16/runs (round 12), ../v13/runs (round 11), ../v12/runs (round 10), then ../v11/runs (round 9).  Constants given as K=V replace the old
# value or are appended.  INV=... replaces the INVARIANT list.  The round-10 / round-11 constants of CoreV13D1Auth get their
# neutral values unless present in the old .cfg or overridden (round 13: V17 = {}, PIL = 0).  presets: V12=ALL, V13=ALL,
# V14=ALL16 (the four v16 switches) / T17 (the three of the v17 text), V17=ALL ({"piob"}).
# MCADD (environment): extra definitions appended to the replayed MC module;  CFGEXTRA: extra .cfg lines.
HERE="$(cd "$(dirname "$0")" && pwd)"; old="$1"; name="$2"; mod="$3"; omod="$4"; shift 4
if [ -z "${NOSKIP:-}" ] && grep -qxF "$name" "$HERE/.skip" 2>/dev/null; then echo "$(date +%H:%M:%S) NOTE deferred $name (.skip)" >> "$HERE/results.log"; exit 0; fi
o=""; for r in ../v17 ../v16 ../v13 ../v12 ../v11; do [ -z "$o" ] && [ -f "$HERE/$r/runs/$old/MC_$old.cfg" ] && o="$HERE/$r/runs/$old"; done
[ -n "$o" ] || { echo "no such earlier run $old"; echo "$(date +%H:%M:%S) NOTE rg19: no such earlier run $old (wanted as $name)" >> "$HERE/results.log"; exit 2; }
src="$HERE/$mod.tla"; for d in ../v17 ../v16 ../v13 ../v12 ../v11 ../v10 ../v9; do [ -f "$src" ] || src="$HERE/$d/$mod.tla"; done
d="$HERE/runs/$name"; mkdir -p "$d"; rm -f "$d/$mod.tla"; cp "$src" "$d/$mod.tla"
sed -e "s/MODULE MC_$old /MODULE MC_$name /" -e "s/^EXTENDS $omod, TLC/EXTENDS $mod, TLC/" -e 's/^ASSUME TLCSet(1, 0).*$/ASSUME \\A i \\in 1..24 : TLCSet(i, 0)/' -e 's/^ASSUME \\A i \\in 1\.\.\(16\|20\) : TLCSet(i, 0)/ASSUME \\A i \\in 1..24 : TLCSet(i, 0)/' "$o/MC_$old.tla" > "$d/MC_$name.tla"
grep -q "^EXTENDS $mod, TLC" "$d/MC_$name.tla" || { echo "EXTENDS not rewritten ($old)"; echo "$(date +%H:%M:%S) NOTE rg19: EXTENDS not rewritten for $old -> $name" >> "$HERE/results.log"; exit 2; }
if [ -n "${MCADD:-}" ]; then python3 - "$d/MC_$name.tla" "$MCADD" <<'PY2'
import sys
p, add = sys.argv[1], sys.argv[2]; s = open(p).read().rstrip('\n'); assert s.endswith('====')
open(p, 'w').write(s[:-4] + add + '\n====\n')
PY2
fi
python3 - "$o/MC_$old.cfg" "$d/MC_$name.cfg" "$mod" "$@" <<'PY'
import sys, re
src, dst, mod = sys.argv[1:4]; ov = sys.argv[4:]
n12 = {'V12': '{}', 'Role': '"D1"', 'LagX': '0', 'ESEQ': '0', 'CapTo': '999', 'PiUrg': 'FALSE', 'StopOn': 'FALSE', 'OthCap': 'FALSE',
       'CosOn': 'FALSE', 'SigKeep': 'FALSE', 'E5': '1', 'PLAT': '0', 'NoDispPi': 'FALSE'}
n13 = {'V13': '{}', 'C13': '{}', 'TsBack': '0', 'D2NoX': 'FALSE', 'HeldSig': '"none"', 'KeyDrop': 'FALSE', 'PSigX': 'FALSE', 'XLAT': '0'}
n14 = {'V14': '{}', 'SPLAG': '1', 'RegBack': '9999', 'NBK': '0'}
n17 = {'V17': '{}', 'PIL': '0'}
neutral = dict(n12, **n13, **n14, **n17) if mod == 'CoreV17D1Auth' else dict(n12, **n13, **n14) if mod == 'CoreV16D1Auth' else dict(n12, **n13) if mod == 'CoreV13D1Auth' else n12 if mod == 'CoreV12D1Auth' else {}
pres = {'V12': {'ALL': '{"hold12", "pgenrole"}'}, 'V13': {'ALL': '{"nodisp", "fbfinal", "tsmono", "c14", "a51"}'}, 'V14': {'ALL16': '{"nodisp2", "fbwait", "rotmono", "tseff"}', 'T17': '{"nodisp2", "fbwait", "tseff"}'}, 'V17': {'ALL': '{"piob"}'}}
inv = None; kv = {}
for a in ov:
    k, v = a.split('=', 1)
    if k == 'INV': inv = v.split(',')
    else: kv[k] = pres.get(k, {}).get(v, v)
out = []; seen = set(); incons = False
for l in open(src).read().split('\n'):
    m = re.match(r'  (\w+) = (.*)$', l)
    if l.startswith('CONSTANTS'): incons = True; out.append(l); continue
    if incons and m:
        k = m.group(1); seen.add(k)
        out.append('  %s = %s' % (k, kv[k]) if k in kv else l)
        continue
    if incons and not m:
        for k, v in list(kv.items()) + list(neutral.items()):
            if k not in seen: out.append('  %s = %s' % (k, v)); seen.add(k)
        incons = False
    if l.startswith('INVARIANT') and inv is not None: continue
    out.append(l)
if inv is not None: out += ['INVARIANT ' + i for i in inv if i]
open(dst, 'w').write('\n'.join([x for x in out if x != '']) + '\n')
PY
[ -n "${CFGEXTRA:-}" ] && echo "$CFGEXTRA" >> "$d/MC_$name.cfg"
par="replay of $(basename "$(dirname "$(dirname "$o")")")/$old on $mod: $*"; echo "$par" > "$d/params.txt"
TMO="${TMO:-420}" "$HERE/run19.sh" "$name" ${EXTRA:-}
"$HERE/log19.sh" "$mod" "$name" "$par"
