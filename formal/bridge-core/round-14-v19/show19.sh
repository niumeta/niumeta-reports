#!/bin/bash
# show19.sh <from line>   compact view of results.log (round 14)
cd 〈模型目录〉/v19; sed -n "${1:-1},\$p" results.log | python3 -c '
import sys,re
for l in sys.stdin:
    l=l.rstrip()
    m=re.match(r"(\S+) GEN (\S+) (\S+) \| (.*?) \|(.*?)\| (.*?) \| depth (\S+) \| (exit=\d+ wall=\d+s) workers=(\d+)",l)
    if not m: print(l[:200]); continue
    t,mod,name,res,mx,st,dp,ex,wk=m.groups()
    res=res.replace("Model checking completed. No error has been found.","OK").replace("NOT FINISHED (timeout): bounded result only","BOUNDED").replace("Error: ","").replace("Invariant ","Inv ").replace(" is violated."," VIOL")
    d=re.search(r"([\d,]+) distinct",st); q=re.search(r"([\d,]+) states left",st)
    print("%s %-36s %-34s %s d=%s q=%s %s/%s" % (t,name,res[:34],mx.strip().replace("\"","").replace("NEW",""),d.group(1) if d else "-",q.group(1) if q else "-",ex.replace("exit=","x").replace(" wall="," "),wk))
'
