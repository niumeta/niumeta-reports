#!/bin/sh
# Reproduce the batch-2 (P3-B V1.1) real-mainnet runs, executor only. Raw snapshot: tools/fetch.py (checkpointz SSZ
# states + beacon-API blocks / committees) and light-client bootstraps for the C1 roots (see the status doc §4).
#   RAW=/path/to/raw ./run-real.sh
set -e
H=${H:-/data/niumeta-cargo/scratch/eth-fin-r0-target/release/eth-fin-r0-host}
RAW=${RAW:-/data/niumeta-cargo/scratch/eth-fin-r0-data/raw}
W=${W:-/data/niumeta-cargo/scratch/eth-fin-r0-data/wit2}
X="systemd-run --user --scope -q -p MemoryMax=40G -p MemorySwapMax=0 nice -n 19"
mkdir -p "$W"; cd "$W"
$H build "$RAW" rb_15_16.wit        --c0 488015 --c1 488016                         # rebind: A1 = A(488015)
$H build "$RAW" tb_v15_16_17.wit    --vinit 488015 --c0 488016 --c1 488017          # table, no transfer: A1 = A0
$H build "$RAW" tx_v15_16_17_L2.wit --vinit 488015 --c0 488016 --c1 488017 --lmax 2 # forced transfer → A(488016)
for n in tb_v15_16_17 tx_v15_16_17_L2 rb_15_16; do $X $H exec $n.wit; done
$H acc "$RAW" 488016            # third-tool A, must equal tx's new_registry_accumulator
$H mutsuite "$RAW" --exec       # V1.1 mutation set (native + zkVM)
