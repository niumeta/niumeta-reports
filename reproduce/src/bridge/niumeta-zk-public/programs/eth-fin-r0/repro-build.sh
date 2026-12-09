#!/usr/bin/env bash
# P3-M2: reproducible build of the RISC Zero inbound finality guest (`eth-fin-r0`) from a COMMITTED tree, and
# print its image id. Same method as the outbound guests (P3-C §3.2 / §3.3, programs/eth-r0/repro-build.sh):
#
#   1. `git archive <rev>` of programs/eth-fin-r0 into $OUT/src (no untracked files, no local target dirs);
#   2. `RISC0_USE_DOCKER=1` (methods/build.rs) ⇒ the guest is compiled with `--locked` inside
#      risczero/risc0-guest-builder:r0.1.97.0 (pinned in methods/build.rs; the image carries rustc 1.97.0-dev and
#      the RISC Zero C toolchain that the blst fork needs), docker context = eth-fin-r0/;
#   3. `eth-fin-r0-host image-id`.
#
# Use a fresh BuildKit instance per build (`docker buildx create --driver docker-container`, BUILDX_BUILDER=…) so
# that no layer cache is reused.
#
# Usage: ./repro-build.sh <out_dir> [<git rev, default HEAD>]
# Output: $OUT/ids.txt — rev, builder image digest, ELF sha256, image id; $OUT/r0/release/eth-fin-r0-host.
set -euo pipefail
OUT="$(mkdir -p "$1" && cd "$1" && pwd)"
REV="${2:-HEAD}"
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
P=NiuMeta-Open-Source-Gateway/niumeta-zk-public/programs/eth-fin-r0
# The monorepo rustc wrapper pins the repo toolchain and breaks `+risc0` builds.
PATH="$HOME/.cargo/bin:$HOME/.risc0/bin:$(printf '%s' "$PATH" | tr ':' '\n' | grep -v 'tools/local-bin' | paste -sd:)"
export PATH

mkdir -p "$OUT/src" "$OUT/log"
[ -e "$OUT/src/$P" ] && { echo "$OUT/src/$P exists; use a fresh out_dir" >&2; exit 2; }
git -C "$REPO" archive "$(git -C "$REPO" rev-parse "$REV")" "$P" | tar -x -C "$OUT/src"
SRC="$OUT/src/$P"
{
  echo "rev $(git -C "$REPO" rev-parse "$REV")"
  echo "r0 image $(docker image inspect --format '{{index .RepoDigests 0}}' risczero/risc0-guest-builder:r0.1.97.0 2>/dev/null || echo '?')"
  echo "buildx builder ${BUILDX_BUILDER:-default}"
} >"$OUT/ids.txt"

echo "== RISC Zero docker build"
(cd "$SRC" && RISC0_USE_DOCKER=1 CARGO_TARGET_DIR="$OUT/r0" nice -n 19 cargo build --release --locked -j 8 -p niumeta-eth-fin-r0-host) >"$OUT/log/r0-build.log" 2>&1
find "$OUT/r0" "$SRC" -type f -path '*riscv32im-risc0-zkvm-elf/docker/*' -name eth-fin-r0 2>/dev/null | sort | while read -r f; do
  echo "r0-elf-sha256 $(sha256sum "$f" | cut -c1-64) $(basename "$f")"
done >>"$OUT/ids.txt"
"$OUT/r0/release/eth-fin-r0-host" image-id | sed 's/^image_id=/r0-image-id 0x/' >>"$OUT/ids.txt"
cat "$OUT/ids.txt"
# P3-M2 B6: `version` must report the same image id; with EXPECT_IMAGE_ID set, fail on mismatch.
V="$("$OUT/r0/release/eth-fin-r0-host" version)"
echo "r0-version $V" | tee -a "$OUT/ids.txt"
if [ -n "${EXPECT_IMAGE_ID:-}" ] && ! grep -q "image_id=$EXPECT_IMAGE_ID " <<<"$V"; then
  echo "image id mismatch: expected $EXPECT_IMAGE_ID" >&2
  exit 3
fi
