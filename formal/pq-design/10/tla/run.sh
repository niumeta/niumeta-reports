#!/bin/bash
# 用法：run.sh <tla2tools.jar> <输出目录>。预期一栏：ok，或应被违反的性质
J=$1; O=$2; H=$(cd "$(dirname "$0")"; pwd); mkdir -p "$O"; cp "$H"/*.tla "$O"; cd "$O"
tlc() { # 模块 名称 预期
  r=$(nice -n 19 java -Xmx8g -XX:+UseParallelGC -cp "$J" tlc2.TLC -workers 4 -noGenerateSpecTE -metadir m_$2 -config $2.cfg $1.tla 2>&1)
  v=$(grep -oE "(Invariant|Action property|Temporal properties|property) ?[A-Za-z]* ?(is|were) violated|No error has been found" <<<"$r" | head -1)
  echo "$1 $2 | 预期 $3 | ${v:-$(grep -m1 -E 'Error|error' <<<"$r")} | $(grep -oE '[0-9,]+ distinct states found' <<<"$r" | tail -1)"; rm -rf m_$2; }
I="NoFalseCanary CanaryMeansX DateMeansX NoRetroA NoLateA NoExposure NoSwitchByX Payable EvidenceLocks"
while read -r n s w o h m want; do
  { echo "SPECIFICATION Spec"; echo "CONSTANTS MaxT = 6 Sunset = $s Wait = $w Off = $o HasHash = $h Mut = \"$m\""; echo "CHECK_DEADLOCK FALSE"
    case $want in ok) echo "INVARIANTS $I"; echo "PROPERTIES Monotone NeverStops";; Monotone) echo "PROPERTIES $want";; *) echo "INVARIANTS $want";; esac; } > $n.cfg
  tlc QuantumLatches $n $want
done <<L
ok 4 2 1 TRUE none ok
nodate 99 2 1 TRUE none ok
wait3 4 3 1 TRUE none ok
off0_ra 4 2 0 TRUE none NoRetroA
off0_la 4 2 0 TRUE none NoLateA
off2_la 4 2 2 TRUE none NoLateA
both 4 2 1 TRUE both NoExposure
onlyA 4 2 1 TRUE onlyA NoExposure
noPr 4 2 1 TRUE noPr NoExposure
grace 4 2 1 TRUE grace NoExposure
slowcert 4 2 1 TRUE slowcert NoExposure
equal 4 2 1 TRUE equal NoFalseCanary
nohash 4 2 1 FALSE none Payable
nolock 4 2 1 TRUE nolock EvidenceLocks
free 4 2 1 TRUE free NoFalseCanary
late 4 2 1 TRUE late DateMeansX
rewrite 4 2 1 TRUE rewrite Monotone
L
