#!/bin/bash
# bignum 库在提示函数（Brillig）里有一条调试断言，会先于约束报错。这里用去掉该断言的库副本重跑，使拒绝只能来自约束。
cd 〈源机器数据盘〉/zkcirc-e1; . ./env.sh; rm -rf bignum-neg; cp -r noir-bignum bignum-neg
python3 - <<'P'
f='〈源机器数据盘〉/expressions.nr'; s=open(f).read(); assert s.count('    assert(__is_zero(remainder));')==1
open(f,'w').write(s.replace('    assert(__is_zero(remainder));','    let _ = remainder;'))
P
cd src/noir; rm -rf neg2; mkdir neg2; cp -r lib25519 neg2/; sed -i 's#^bignum = .*#bignum = { path = "../../../../bignum-neg" }#; s#\.\./\.\./sha512#../../../sha512#' neg2/lib25519/Nargo.toml
for s in bs1 bs2; do mkdir -p neg2/$s; cp -r $s/Nargo.toml $s/src neg2/$s/
 for k in none scalar sign mulhint ellig B; do python3 gen.py $s neg2/$s 0 --bad $k; l=../../logs/neg2_${s}_$k.log; if nice nargo execute --program-dir neg2/$s > $l 2>&1; then echo "$s bad=$k ACCEPTED"; else echo "$s bad=$k rejected: $(grep -m1 -aE '^error' $l | cut -c1-120) @ $(grep -m1 -aE '┌─' $l | sed 's/.*zkcirc-e1.//' | cut -c1-80)"; fi; done; done
