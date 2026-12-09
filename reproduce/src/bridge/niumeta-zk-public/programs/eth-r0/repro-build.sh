#!/usr/bin/env bash
# P3-C: reproducible build of the four outbound guests (SP1 + RISC Zero, withdrawal batch 0xE1 and
# keep-alive / activation 0xE2) from a COMMITTED tree, and print the deployment identifiers.
#
#   1. `git archive <rev>` of NiuMeta-Open-Source-Gateway/niumeta-zk-public into $OUT/src (no
#      untracked files, no local target dirs);
#   2. SP1: `cargo prove build --docker --tag v6.10.0 --locked`, workspace directory =
#      niumeta-zk-public (mounted at /root/program; eth-v10 reaches ../../crates), CLI = sp1-cli
#      6.10.0 ($CARGO_PROVE; the docker build flags come from the CLI, so the CLI version is pinned
#      too), image = eth-v10/docker/Dockerfile.sp1-cc (official sp1:v6.10.0 by digest + the pinned
#      riscv64 gcc the official image lacks; built here if absent), then the vkeys via the eth-v10
#      host (`vkey` mode, SP1 SDK 6.10.0);
#   3. RISC Zero: `RISC0_USE_DOCKER=1` (methods/build.rs) ⇒ guests compiled with `--locked` inside
#      risczero/risc0-guest-builder:r0.1.97.0 (pinned in methods/build.rs; risc0-build 3.0.6 default r0.1.88.0 is too old), docker context = eth-r0/,
#      then `niumeta-eth-r0-host image-id`.
#
# Usage: ./repro-build.sh <out_dir> [<git rev, default HEAD>]
# Env:   CARGO_PROVE (default: cargo prove from PATH; must report sp1 6.10.0 for a deployment build),
#        SP1_HOST (prebuilt niumeta-eth-batch-host, else built into $OUT/sp1-host).
# Output: $OUT/ids.txt — ELF sha256, SP1 vkeys, RISC Zero image ids.
set -euo pipefail
OUT="$(mkdir -p "$1" && cd "$1" && pwd)"
REV="${2:-HEAD}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
ZK=NiuMeta-Open-Source-Gateway/niumeta-zk-public
# The monorepo rustc wrapper pins the repo toolchain and breaks `+succinct` / `+risc0` builds.
PATH="$HOME/.sp1/bin:$HOME/.risc0/bin:$(printf '%s' "$PATH" | tr ':' '\n' | grep -v 'tools/local-bin' | paste -sd:)"
export PATH
CARGO_PROVE="${CARGO_PROVE:-cargo-prove}"

mkdir -p "$OUT/src" "$OUT/elf" "$OUT/log"
[ -e "$OUT/src/$ZK" ] && { echo "$OUT/src/$ZK exists; use a fresh out_dir" >&2; exit 2; }
git -C "$REPO" archive "$(git -C "$REPO" rev-parse "$REV")" "$ZK" | tar -x -C "$OUT/src"
SRC="$OUT/src/$ZK"
{
  echo "rev $(git -C "$REPO" rev-parse "$REV")"
  echo "cargo-prove $("$CARGO_PROVE" prove --version 2>&1 | head -1)"
  echo "sp1 image $(docker image inspect --format '{{index .RepoDigests 0}}' ghcr.io/succinctlabs/sp1:v6.10.0 2>/dev/null || echo '?')"
  echo "r0 image $(docker image inspect --format '{{index .RepoDigests 0}}' risczero/risc0-guest-builder:r0.1.97.0 2>/dev/null || echo '?')"
} >"$OUT/ids.txt"

echo "== SP1 docker build"
SP1_DOCKER_IMAGE="${SP1_DOCKER_IMAGE:-niumeta/sp1-cc:v6.10.0-rv64gcc-2026.02.13}"
docker image inspect "$SP1_DOCKER_IMAGE" >/dev/null 2>&1 \
  || docker build -f "$SRC/programs/eth-v10/docker/Dockerfile.sp1-cc" -t "$SP1_DOCKER_IMAGE" "$SRC/programs/eth-v10/docker" >"$OUT/log/sp1-image.log" 2>&1
export SP1_DOCKER_IMAGE
echo "sp1 build image $SP1_DOCKER_IMAGE $(docker image inspect --format '{{.Id}}' "$SP1_DOCKER_IMAGE")" >>"$OUT/ids.txt"
for p in withdrawal-batch keepalive; do
  (cd "$SRC/programs/eth-v10/$p" && "$CARGO_PROVE" prove build --docker --tag v6.10.0 --locked \
    --workspace-directory "$SRC" --output-directory "$OUT/elf") >>"$OUT/log/sp1-build.log" 2>&1
done
WB="$OUT/elf/niumeta-withdrawal-batch-program"
KA="$OUT/elf/niumeta-anchor-keepalive-program"
if [ -z "${SP1_HOST:-}" ]; then
  (cd "$SRC/programs/eth-v10" && CARGO_TARGET_DIR="$OUT/sp1-host" cargo build --release --locked -p niumeta-eth-batch-host) >>"$OUT/log/sp1-host.log" 2>&1
  SP1_HOST="$OUT/sp1-host/release/niumeta-eth-batch-host"
fi
for f in "$WB" "$KA"; do echo "sp1-elf-sha256 $(sha256sum "$f" | cut -c1-64) $(basename "$f")"; done >>"$OUT/ids.txt"
"$SP1_HOST" vkey "$WB" "$KA" | sed "s#$OUT/elf/##; s/^/sp1-vkey /" >>"$OUT/ids.txt"

echo "== RISC Zero docker build"
(cd "$SRC/programs/eth-r0" && RISC0_USE_DOCKER=1 CARGO_TARGET_DIR="$OUT/r0" cargo build --release --locked -p niumeta-eth-r0-host) >"$OUT/log/r0-build.log" 2>&1
find "$OUT/r0" "$SRC/programs/eth-r0" -type f -path '*riscv32im-risc0-zkvm-elf/docker/*' \
  \( -name withdrawal-batch -o -name keepalive \) 2>/dev/null | sort | while read -r f; do
  echo "r0-elf-sha256 $(sha256sum "$f" | cut -c1-64) $(basename "$f")"
done >>"$OUT/ids.txt"
"$OUT/r0/release/niumeta-eth-r0-host" image-id | sed 's/^/r0-image-id /' >>"$OUT/ids.txt"
cat "$OUT/ids.txt"
