#!/usr/bin/env bash
# P3-M1 §11: reproducible build of the inbound Ethereum finality SP1 guest (implementation A) from a
# COMMITTED tree, and print the deployment identifiers (ELF sha256, vkey hash = genesis pin
# `sp1_vkey_hash`). Same pattern as programs/eth-r0/repro-build.sh (P3-C §3), SP1 part only.
#
#   1. `git archive <rev>` of programs/eth-fin-sp1 into $OUT/src (no untracked files, no local target
#      dirs). The workspace is self-contained (no path dependency outside eth-fin-sp1), so the docker
#      workspace directory is eth-fin-sp1 itself (mounted at /root/program);
#   2. `cargo prove build --docker --tag v6.10.0 --locked`, CLI = sp1-cli 6.10.0 ($CARGO_PROVE; the
#      docker build flags come from the CLI, so the CLI version is pinned too), image = official
#      ghcr.io/succinctlabs/sp1:v6.10.0 pinned by digest (this guest links no C code, so the P3-C
#      derived image with riscv64 gcc is not needed);
#   3. vkey via the eth-fin-sp1 host (`vkey` mode, SP1 SDK 6.10.0, feature `sp1`).
#
# Usage: ./repro-build.sh <out_dir> [<git rev, default HEAD>]
# Env:   CARGO_PROVE (default: cargo-prove from PATH; must be sp1-cli 6.10.0 for a deployment build),
#        SP1_HOST (prebuilt eth-fin-sp1-host with feature sp1, else built into $OUT/host),
#        SP1_DOCKER_IMAGE (default: the official image by digest below).
# Output: $OUT/ids.txt
set -euo pipefail
OUT="$(mkdir -p "$1" && cd "$1" && pwd)"
REV="${2:-HEAD}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
P=NiuMeta-Open-Source-Gateway/niumeta-zk-public/programs/eth-fin-sp1
# The monorepo rustc wrapper pins the repo toolchain and breaks `+succinct` builds.
PATH="$HOME/.sp1/bin:$HOME/.cargo/bin:$(printf '%s' "$PATH" | tr ':' '\n' | grep -v 'tools/local-bin' | paste -sd:)"
export PATH
CARGO_PROVE="${CARGO_PROVE:-cargo-prove}"
SP1_DOCKER_IMAGE="${SP1_DOCKER_IMAGE:-ghcr.io/succinctlabs/sp1@sha256:9363a70004271de441e863612c7aefbbc5c36f371f111cd8abb1672fa5ea99f1}"
export SP1_DOCKER_IMAGE

mkdir -p "$OUT/src" "$OUT/elf" "$OUT/log"
[ -e "$OUT/src/$P" ] && { echo "$OUT/src/$P exists; use a fresh out_dir" >&2; exit 2; }
git -C "$REPO" archive "$(git -C "$REPO" rev-parse "$REV")" "$P" | tar -x -C "$OUT/src"
SRC="$OUT/src/$P"
{
  echo "rev $(git -C "$REPO" rev-parse "$REV")"
  echo "cargo-prove $("$CARGO_PROVE" prove --version 2>&1 | head -1)"
  echo "sp1 image $SP1_DOCKER_IMAGE"
} >"$OUT/ids.txt"

echo "== SP1 docker build"
(cd "$SRC/program" && "$CARGO_PROVE" prove build --docker --tag v6.10.0 --locked \
  --workspace-directory "$SRC" --output-directory "$OUT/elf") >"$OUT/log/sp1-build.log" 2>&1
ELF="$OUT/elf/eth-fin-sp1-program"
echo "sp1-elf-sha256 $(sha256sum "$ELF" | cut -c1-64) $(basename "$ELF")" >>"$OUT/ids.txt"
if [ -z "${SP1_HOST:-}" ]; then
  (cd "$SRC" && CARGO_TARGET_DIR="$OUT/host" cargo build --release --locked -p eth-fin-sp1-host --features sp1) >"$OUT/log/host.log" 2>&1
  SP1_HOST="$OUT/host/release/eth-fin-sp1-host"
fi
"$SP1_HOST" vkey "$ELF" | sed "s#$OUT/elf/##; s/^/sp1-vkey /" >>"$OUT/ids.txt"
cat "$OUT/ids.txt"
