#!/bin/bash
# 负例：把错误见证交给见证求解（逐条核约束）；期望全部失败
cd 〈源机器数据盘〉/zkcirc-e1; . ./env.sh; cd src/noir
for s in bs1 bs2; do rm -rf 〈临时目录〉 for k in W inp scalar sign mulhint ellig u B otherx; do mkdir -p neg/$s; cp -r $s/Nargo.toml $s/src neg/$s/ ; sed -i 's#\.\./lib25519#../../lib25519#' neg/$s/Nargo.toml; python3 gen.py $s neg/$s 0 --bad $k && if nice nargo execute --program-dir neg/$s > ../../logs/neg_${s}_$k.log 2>&1; then echo "$s bad=$k ACCEPTED"; else echo "$s bad=$k rejected: $(grep -m1 -aE 'error|Failed' ../../logs/neg_${s}_$k.log | cut -c1-100)"; fi; done; done
mkdir -p neg/bjj; cp -r bs3bjj/Nargo.toml bs3bjj/src neg/bjj/; sed -i 's#"\.\./#"../../#' neg/bjj/Nargo.toml; for f in w r inp v b; do python3 - $f <<'P'
import sys,re
k=sys.argv[1]; L=open('bs3bjj/Prover.toml').read().split('\n')
def bump(l):
    m=list(re.finditer(r'\d+',l.split('=',1)[1]))[-1]; h,t=l.split('=',1); return h+'='+t[:m.start()]+str(int(m.group())+1)+t[m.end():]
open('neg/bjj/Prover.toml','w').write('\n'.join(bump(l) if l.startswith(k+' =') else l for l in L))
P
if nice nargo execute --program-dir neg/bjj > ../../logs/neg_bjj_$f.log 2>&1; then echo "bjj bad=$f ACCEPTED"; else echo "bjj bad=$f rejected: $(grep -m1 -aE 'error|Failed' ../../logs/neg_bjj_$f.log | cut -c1-100)"; fi; done
