#!/bin/bash
# w.sh [seconds]   block up to <seconds> (default 160) or until a new line appears in results.log, then print the lines
# added since the last call in a compact form (python only; no JVM)
cd 〈模型目录〉/v16; t=${1:-160}; off=$(cat .woff 2>/dev/null || echo 0); n=0
while [ $n -lt $t ]; do [ "$(wc -l < results.log)" -gt "$off" ] && [ "${2:-}" != full ] && break; sleep 5; n=$((n+5)); done
[ "${2:-}" = full ] && { while [ $n -lt $t ]; do sleep 5; n=$((n+5)); done; }
tot=$(wc -l < results.log)
tail -n +$((off+1)) results.log | python3 -c '
import sys,re
for l in sys.stdin:
    l=l.rstrip()
    m=re.match(r"(\S+) GEN (\S+) (\S+) \| (.*?) \|(.*?)\| (.*?) \| depth (\S+) \| (exit=\d+ wall=\d+s) workers=(\d+)",l)
    if not m: print(l[:230]); continue
    t,mod,name,res,mx,st,dp,ex,wk=m.groups()
    res=res.replace("Model checking completed. No error has been found.","OK").replace("NOT FINISHED (timeout): bounded result only","BOUNDED").replace("Error: ","")
    d=re.search(r"([\d,]+) distinct",st); q=re.search(r"([\d,]+) states left",st)
    print("%s %-34s %-44s %s d=%s q=%s %s/%s" % (t,name,res[:44],mx.strip().replace("\"","").replace("NEW",""),d.group(1) if d else "-",q.group(1) if q else "-",ex.replace("exit=","x").replace(" wall="," "),wk))
'
echo $tot > .woff
r=$(ls runs/*/jvm.pid 2>/dev/null | head -1); echo "$(date +%T) running: $(ls queue/running/*.sh 2>/dev/null | xargs -n1 basename 2>/dev/null | tr '\n' ' ') ${r:+$(basename $(dirname $r)) $(grep -E 'Progress\(' $(dirname $r)/tlc.log 2>/dev/null | tail -1 | sed -E 's/.*: ([0-9,]+) states generated.*, ([0-9,]+) distinct states found.*, ([0-9,]+) states left.*/dist \2 left \3/')} | queued: $(ls queue/*.sh 2>/dev/null | wc -l)"
