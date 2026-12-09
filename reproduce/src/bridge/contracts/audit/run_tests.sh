#!/usr/bin/env bash
# Runs the audit-scope test suites (README §5.2).
# Usage: audit/run_tests.sh [all|cancun|prague] [extra forge args]      (default: all)
# Run from anywhere; uses separate out / cache directories so it never touches ./out
# (override with AUDIT_OUT_CANCUN / AUDIT_CACHE_CANCUN / AUDIT_OUT_PRAGUE / AUDIT_CACHE_PRAGUE).
# The Prague run sets NIUMETA_REQUIRE_EIP2537=1: a suite that would fall back to the cancun EIP-2537 stand-ins
# fails in setUp, and real-curve tests can never be skipped silently (audit L-3, 2026-11-11). Release gate
# G-ETH-BRIDGE-PRAGUE-SUITE runs `audit/run_tests.sh prague` and fails on any failed or skipped test.
set -euo pipefail
cd "$(dirname "$0")/.."

MODE=all
case "${1:-}" in
  all|cancun|prague) MODE=$1; shift ;;
esac

# Prague-only list (real EIP-2537 / EIP-7702); single source for this script and the release gate
PRAGUE_SUITES='test/{review/ReviewC11Prague,review/ReviewG10,Ethereum/PauseAuthority,Ethereum/GovernanceExecutor,Ethereum/BatchAtmGolden,Ethereum/GovCosignRustParity,Ethereum/BatchAtmRealProof,Ethereum/DeployEthL1Script,Ethereum/DeployGasCap,Ethereum/GenesisCommitteeCheck,Ethereum/FrozenShardHandoff}.t.sol'

sha256sum -c --quiet audit/SHA256SUMS

if [[ "$MODE" != prague ]]; then
  echo "== cancun profile =="
  FOUNDRY_OUT="${AUDIT_OUT_CANCUN:-out-audit}" FOUNDRY_CACHE_PATH="${AUDIT_CACHE_CANCUN:-cache-audit}" \
    forge test --offline \
    --match-path 'test/{Ethereum,review}/*' \
    --no-match-path 'test/review/ReviewC11Prague.t.sol' "$@"
fi

if [[ "$MODE" != cancun ]]; then
  echo "== prague (real EIP-2537 / EIP-7702) =="
  NIUMETA_REQUIRE_EIP2537=1 \
  FOUNDRY_OUT="${AUDIT_OUT_PRAGUE:-out-audit-prague}" FOUNDRY_CACHE_PATH="${AUDIT_CACHE_PRAGUE:-cache-audit-prague}" \
    forge test --offline --evm-version prague --match-path "$PRAGUE_SUITES" "$@"
fi
