#!/bin/sh
# Mainnet replay (P3-B §4.3 item 2, V1.1.1 lazy cross-proof views): a chain of proofs over one raw snapshot.
#   replay.sh RAW OUT FIRST LAST CADENCE LMAX [exec]
# Proof 0 = rebind at C0 = FIRST (native only); then table-mode proofs, C0_{k+1} = C1_k, C1 = C0 + CADENCE,
# V_init = the view carried by the previous proof (lazy rule: the earliest transfer target, else the previous V_init).
# Checks: prev_registry_accumulator of each proof == new_registry_accumulator of the previous one.
set -e
RAW=$1; OUT=$2; FIRST=$3; LAST=$4; CAD=$5; LMAX=$6; EXEC=$7
H=${H:-/data/niumeta-cargo/scratch/eth-fin-r0-target/release/eth-fin-r0-host}
X="systemd-run --user --scope -q -p MemoryMax=40G -p MemorySwapMax=0 nice -n 19"
mkdir -p "$OUT"; cd "$OUT"
c0=$FIRST; c1=$((FIRST + ${FIRST_CAD:-$CAD})); vinit=""
prevA=""
k=0
# a C1 needs its checkpoint-block post-state; when the public source lacks it (e.g. empty first slot), C1 moves on
# WAIT=1: wait for data still being fetched (state of C1, blocks through epoch C1+2, C1 bootstrap)
have_state() { [ -f "$RAW/state_e$1.ssz" ]; }
blocks_ready() { s=$((($1 + 3) * 32 - 1)); [ -f "$RAW/blocks/$s.json" ] || [ -f "$RAW/blocks/$s.json.empty" ]; }
next_c1() {
  x=$1
  while [ $x -le $LAST ]; do
    if [ -n "$WAIT" ]; then while ! blocks_ready $x; do sleep 60; done; fi
    have_state $x && break
    x=$((x + 1))
  done
  echo $x
}
c1=$(next_c1 $c1)
while [ $((c1 + 2)) -le $LAST ]; do
  if [ -z "$vinit" ]; then args="--c0 $c0 --c1 $c1"; else args="--vinit $vinit --c0 $c0 --c1 $c1"; fi
  [ -n "$WAIT" ] && python3 -I "$(dirname "$0")/bootstraps.py" "$RAW" > /dev/null 2>&1
  nice -n 19 $H build "$RAW" p$k.wit $args --lmax $LMAX > p$k.build 2>&1 || { echo "proof $k c0=$c0 c1=$c1 ASSEMBLY_FAIL $(grep -m1 panicked -A1 p$k.build | tail -1)"; break; }
  $H native p$k.wit > p$k.native 2>&1
  A0=$(grep -o 'A0=[0-9a-f]*' p$k.native | cut -c4-); A1=$(grep -o 'A1=[0-9a-f]*' p$k.native | cut -c4-)
  ok=$(grep -c 'native: Ok' p$k.native || true)
  chain=ok; if [ -n "$prevA" ] && [ "$A0" != "$prevA" ]; then chain=BROKEN; fi
  views=$(grep -o 'view [0-9]*' p$k.build | sort -u | tr '\n' ' ')
  line="proof $k c0=$c0 c1=$c1 vinit=${vinit:-rebind} native_ok=$ok chain=$chain A0=$(echo $A0 | cut -c1-8) A1=$(echo $A1 | cut -c1-8) $views"
  if [ "$EXEC" = exec ] && [ -n "$vinit" ]; then
    $X $H exec p$k.wit > p$k.exec 2>&1 || true
    line="$line $(grep -E '^exec' p$k.exec | sed 's/exec ok //') same=$(grep -c 'journal: YES' p$k.exec)"
  fi
  echo "$line"
  prevA=$A1
  # carried view = last view used by this proof
  lv=$(grep -o 'view [0-9]*' p$k.build | tail -1 | cut -d' ' -f2)
  vinit=$lv
  c0=$c1; c1=$(next_c1 $((c1 + CAD))); k=$((k + 1))
done
