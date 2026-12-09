#!/usr/bin/env bash
# D-26 differential test: SP1 (eth-v10) vs RISC Zero (eth-r0) outbound guests, executor mode only.
#
#   1. builds both SP1 ELFs (cargo prove build) and the SP1 host;
#   2. SP1 host writes every case as a §10.11 canonical witness + the SP1 outcome:
#        matrix   — 19 golden vectors (asserts guest PV == host-recomputed PV), also re-emits the
#                   fixtures (pv.hex + json) into $OUT/fixtures for comparison with the repo copies;
#        negative — the 41 negative fixtures (withdrawal-batch/fixtures/negative.txt; all must reject);
#        mutate   — $MUTATE single-bit flips per base case of batch_b10_h0 / keepalive_s1_h0;
#   3. builds the RISC Zero host (embeds both guests via risc0-build) and runs `diff`: every case
#      must have the same outcome in both zkVMs — byte-identical journal == public values on
#      accept, no receipt on reject;
#   4. checks the regenerated fixtures equal the committed ones (guest dirs and contracts copy).
#
# Usage: ./diff-sp1-r0.sh            (env: OUT=/data/niumeta-cargo/scratch/p3a-diff MUTATE=150 R0_JOBS=…)
#        reproducible ELFs (P3-C): OUT=<repro out_dir> SP1_ELF_DIR=<repro out_dir>/elf RISC0_USE_DOCKER=1 [SP1_HOST=…]
# Needs: ~/.sp1/bin (cargo-prove, succinct toolchain), ~/.risc0 (rzup, risc0 toolchain).
# Runtime: SP1 ≈ 15 min, RISC Zero ≈ 30–60 min with 12 jobs (executor only, no proving).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
V10="$HERE/../eth-v10"
CONTRACTS="$HERE/../../../contracts"
OUT="${OUT:-/data/niumeta-cargo/scratch/p3a-diff}"
MUTATE="${MUTATE:-150}"
# The monorepo rustc wrapper pins the repo toolchain and breaks `+succinct` / `+risc0` builds.
PATH="$HOME/.sp1/bin:$HOME/.risc0/bin:$(printf '%s' "$PATH" | tr ':' '\n' | grep -v 'tools/local-bin' | paste -sd:)"
export PATH
mkdir -p "$OUT"/{elf,wit,fixtures,log}

echo "== SP1 build"
if [ -n "${SP1_ELF_DIR:-}" ]; then
  # P3-C: use the reproducible (docker) ELFs from repro-build.sh instead of a local build; pair with
  # RISC0_USE_DOCKER=1 (inherited by the RISC Zero host build below) and OUT=<repro out_dir> to
  # reuse its RISC Zero target.
  mkdir -p "$OUT/elf"
  for e in niumeta-withdrawal-batch-program niumeta-anchor-keepalive-program; do
    [ "$SP1_ELF_DIR/$e" -ef "$OUT/elf/$e" ] || cp "$SP1_ELF_DIR/$e" "$OUT/elf/$e"
  done
else
  (cd "$V10/withdrawal-batch" && CARGO_TARGET_DIR="$OUT/sp1-guest" cargo prove build --output-directory "$OUT/elf") >"$OUT/log/sp1-build.log" 2>&1
  (cd "$V10/keepalive" && CARGO_TARGET_DIR="$OUT/sp1-guest" cargo prove build --output-directory "$OUT/elf") >>"$OUT/log/sp1-build.log" 2>&1
fi
if [ -n "${SP1_HOST:-}" ]; then
  H="$SP1_HOST"
else
  (cd "$V10" && CARGO_TARGET_DIR="$OUT/sp1-host" cargo build --release -p niumeta-eth-batch-host) >>"$OUT/log/sp1-build.log" 2>&1
  H="$OUT/sp1-host/release/niumeta-eth-batch-host"
fi
WB="$OUT/elf/niumeta-withdrawal-batch-program"
KA="$OUT/elf/niumeta-anchor-keepalive-program"
sha256sum "$WB" "$KA"
"$H" vkey "$WB" "$KA"

echo "== SP1 execute (matrix / negative / mutate)"
"$H" matrix "$WB" "$KA" "$OUT/fixtures" "$OUT/wit" >"$OUT/sp1-matrix.csv"
"$H" negative "$WB" "$KA" "$OUT/wit" >"$OUT/sp1-negative.txt"
"$H" mutate "$WB" "$KA" "$OUT/wit" "$MUTATE" >"$OUT/sp1-mutate.csv"
echo "SP1: $(($(wc -l <"$OUT/sp1-matrix.csv") - 1)) golden, $(grep -c ': rejected' "$OUT/sp1-negative.txt") negative rejected, $(($(wc -l <"$OUT/sp1-mutate.csv") - 1)) mutations"

echo "== RISC Zero build"
(cd "$HERE" && CARGO_TARGET_DIR="$OUT/r0" cargo build --release -p niumeta-eth-r0-host) >"$OUT/log/r0-build.log" 2>&1
R="$OUT/r0/release/niumeta-eth-r0-host"
"$R" image-id

echo "== RISC Zero differential"
"$R" diff "$OUT/wit" >"$OUT/r0-diff.csv"

echo "== fixtures"
rc=0
for f in "$OUT"/fixtures/*/*; do
  sub="$(basename "$(dirname "$f")")"; n="$(basename "$f")"
  cmp -s "$f" "$V10/$sub/fixtures/$n" || { echo "DIFF guest fixture $sub/$n"; rc=1; }
  cmp -s "$f" "$CONTRACTS/test/Ethereum/fixtures/guest/$n" || { echo "DIFF contracts fixture $n"; rc=1; }
done
python3 -I - "$OUT/fixtures" "$CONTRACTS/test/Ethereum/fixtures/d26/journal_sha256.json" <<'EOF' || rc=1
import glob, hashlib, json, os, sys
want = json.load(open(sys.argv[2]))
got = {os.path.basename(p)[:-7]: "0x" + hashlib.sha256(bytes.fromhex(open(p).read().strip())).hexdigest()
       for p in glob.glob(sys.argv[1] + "/*/*.pv.hex")}
if got != want:
    print("DIFF d26/journal_sha256.json", sorted(set(got.items()) ^ set(want.items())))
    sys.exit(1)
print(f"journal_sha256.json: {len(got)} entries match")
EOF
[ "$rc" = 0 ] && echo "PASS: SP1 == RISC Zero on every case; fixtures up to date" || echo "FAIL"
exit "$rc"
