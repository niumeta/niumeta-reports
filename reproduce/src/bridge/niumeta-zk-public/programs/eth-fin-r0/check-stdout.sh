#!/usr/bin/env bash
# P3-M2 §B6.1: protocol stdout is exactly one line (diagnostics go to stderr); P3-B V1.2.2 §3.1 (REIMB-R2-R0): PV is
# 434 B, bytes 402..434 echo `--reimb-recipient` verbatim (default all-zero) and bytes 0..402 do not depend on it.
# Usage:
#   HOST=/path/eth-fin-r0-host [EXPECT_PV402=<804 hex>] ./check-stdout.sh <raw_dir> <c0> <c1> [<vinit>]
# EXPECT_PV402: the pre-change 402 B PV of the same input (e.g. from a pre-REIMB host); compared byte for byte.
set -euo pipefail
H="${HOST:?set HOST}"; RAW="$1"; C0="$2"; C1="$3"; V="${4:-}"
ARGS=(--raw "$RAW" --c0 "$C0" --c1 "$C1"); [ -n "$V" ] && ARGS+=(--vinit "$V")
OUT="$(mktemp -d)"; trap "rm -rf $OUT" EXIT
R=a0a1a2a3a4a5a6a7a8a9aaabacadaeafb0b1b2b3b4b5b6b7b8b9babbbcbdbebf
Z=0000000000000000000000000000000000000000000000000000000000000000
for cmd in "pv" "prove-raw --out $OUT/o"; do
  n=$($H $cmd "${ARGS[@]}" --exec 2>/dev/null | wc -l)
  [ "$n" = 1 ] || { echo "FAIL: $cmd --exec stdout has $n lines" >&2; exit 1; }
done
[ "$($H version | wc -l)" = 1 ] || { echo "FAIL: version" >&2; exit 1; }
# recipient echo (zkVM executor): default zero, explicit recipient, explicit zero; base 402 B identical across all
P0=$($H pv "${ARGS[@]}" --exec 2>/dev/null | sed -n 's/^PV //p')
P1=$($H pv "${ARGS[@]}" --reimb-recipient "$R" --exec 2>/dev/null | sed -n 's/^PV //p')
P2=$($H prove-raw "${ARGS[@]}" --reimb-recipient "0x$Z" --out "$OUT/z" --exec 2>/dev/null | sed -n 's/^PV //p')
P3=$($H prove-raw "${ARGS[@]}" --reimb-recipient "$R" --out "$OUT/r" --exec 2>/dev/null | sed -n 's/^PV //p')
for p in "$P0" "$P1" "$P2" "$P3"; do [ "${#p}" = 868 ] || { echo "FAIL: PV hex length ${#p} != 868" >&2; exit 1; }; done
[ "${P0:804}" = "$Z" ] && [ "${P2:804}" = "$Z" ] || { echo "FAIL: zero recipient not echoed as zero" >&2; exit 1; }
[ "${P1:804}" = "$R" ] && [ "${P3:804}" = "$R" ] || { echo "FAIL: recipient not echoed at 402..434" >&2; exit 1; }
for p in "$P1" "$P2" "$P3"; do [ "${p:0:804}" = "${P0:0:804}" ] || { echo "FAIL: PV 0..402 depends on recipient" >&2; exit 1; }; done
[ "$(cat "$OUT/r/pv.hex")" = "$P3" ] && [ "$(cat "$OUT/r/reimb_recipient.hex")" = "$R" ] && [ "$(cat "$OUT/z/reimb_recipient.hex")" = "$Z" ] \
  || { echo "FAIL: prove-raw out dir (pv.hex / reimb_recipient.hex)" >&2; exit 1; }
# malformed recipient: usage error (rc 1), nothing on stdout
set +e; o=$($H pv "${ARGS[@]}" --reimb-recipient abcd 2>/dev/null); rc=$?; set -e
[ "$rc" = 1 ] && [ -z "$o" ] || { echo "FAIL: short recipient rc=$rc stdout='$o'" >&2; exit 1; }
if [ -n "${EXPECT_PV402:-}" ]; then
  [ "${P0:0:804}" = "$EXPECT_PV402" ] || { echo "FAIL: PV 0..402 differs from EXPECT_PV402" >&2; exit 1; }
  echo "OK: PV 0..402 == EXPECT_PV402 (pre-change), byte for byte"
fi
echo "OK: stdout exactly one line (pv --exec, prove-raw --exec, version); PV 434 B, recipient echoed at 402..434"
