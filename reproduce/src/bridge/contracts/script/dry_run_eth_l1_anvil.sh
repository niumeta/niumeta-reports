#!/usr/bin/env bash
# Dry run of script/DeployEthL1.s.sol on a local anvil (chain id 1, hardfork prague by default).
# Never touches a public network: the RPC is a throw-away anvil on 127.0.0.1, key = anvil account 0.
# The two bare mainnet verifier runtimes are installed at their mainnet addresses from the pinned fixtures
# (test/Ethereum/mocks/mainnet, gate G-ZK-VERIFIER-VENDOR-PIN); USDC gets placeholder code (the vault
# only requires code at construction). Genesis values are test values unless the NIUMETA_* variables are set
# (the test genesis committee comes from script/EthL1DryRunCommittee.s.sol: public keys AND secrets, test only).
# The script's local simulation must run the same EVM as the chain (`--evm-version <hardfork>`), otherwise
# its EIP-2537 pre-flight refuses (cancun has no BLS precompiles). solc 0.8.24 clamps the compile target to
# cancun, so the bytecode is the audited one. Reuse a Prague build dir, e.g.
#   FOUNDRY_OUT=out-audit-prague FOUNDRY_CACHE_PATH=cache-audit-prague script/dry_run_eth_l1_anvil.sh prague
# Usage: script/dry_run_eth_l1_anvil.sh [hardfork]     (from contracts/)
set -euo pipefail
cd "$(dirname "$0")/.."

HARDFORK="${1:-prague}"
PORT="${ANVIL_PORT:-18545}"
RPC="http://127.0.0.1:${PORT}"
KEY0=0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80 # anvil test account 0 (public)
FIX=test/Ethereum/mocks/mainnet

anvil --chain-id 1 --hardfork "$HARDFORK" --port "$PORT" --silent &
ANVIL_PID=$!
trap 'kill $ANVIL_PID 2>/dev/null || true' EXIT
for _ in $(seq 50); do cast chain-id --rpc-url "$RPC" >/dev/null 2>&1 && break; sleep 0.2; done

cast rpc --rpc-url "$RPC" anvil_setCode 0xc3c6dDDAc8829b233Dc6536Ec024775a57b0AF2A "$(tr -d '\n' < "$FIX/SP1VerifierPlonk_v6.1.0_0xc3c6dDDA.runtime.hex")" >/dev/null
cast rpc --rpc-url "$RPC" anvil_setCode 0x8c915b5071206C6E328BC18529586c513408aB3b "$(tr -d '\n' < "$FIX/RiscZeroGroth16Verifier_0x8c915b50.runtime.hex")" >/dev/null
cast rpc --rpc-url "$RPC" anvil_setCode 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48 0xfe >/dev/null

NOW=$(cast block latest --field timestamp --rpc-url "$RPC")
# audit M-1: the script recomputes committeeRoot / pkRoot from the 129 genesis keys and checks every PoP.
# Without NIUMETA_GENESIS_COMMITTEE a deterministic TEST committee (public secret keys) is generated locally.
if [[ -z "${NIUMETA_GENESIS_COMMITTEE:-}" ]]; then
  mkdir -p broadcast
  export NIUMETA_GENESIS_COMMITTEE="$PWD/broadcast/dry-run-genesis-committee.json"
  FOUNDRY_OUT="${FOUNDRY_OUT:-out-deploy}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-cache-deploy}" \
    forge script script/EthL1DryRunCommittee.s.sol --offline --evm-version "$HARDFORK" \
    --sig 'run(string)' "$NIUMETA_GENESIS_COMMITTEE" >/dev/null
  export NIUMETA_GENESIS_COMMITTEE_ROOT="${NIUMETA_GENESIS_COMMITTEE_ROOT:-$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["committeeRoot"])' "$NIUMETA_GENESIS_COMMITTEE")}"
  export NIUMETA_GENESIS_PK_ROOT="${NIUMETA_GENESIS_PK_ROOT:-$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["pkRoot"])' "$NIUMETA_GENESIS_COMMITTEE")}"
fi
export NIUMETA_NETWORK_ID="${NIUMETA_NETWORK_ID:-$(cast keccak "$(cast concat-hex "$(cast from-utf8 NiuMeta)" "$(cast keccak dry-run-genesis)")")}"
export NIUMETA_GENESIS_EPOCH="${NIUMETA_GENESIS_EPOCH:-1}"
: "${NIUMETA_GENESIS_COMMITTEE_ROOT:?set NIUMETA_GENESIS_COMMITTEE_ROOT with NIUMETA_GENESIS_COMMITTEE}"
: "${NIUMETA_GENESIS_PK_ROOT:?set NIUMETA_GENESIS_PK_ROOT with NIUMETA_GENESIS_COMMITTEE}"
export NIUMETA_GENESIS_START_HEIGHT="${NIUMETA_GENESIS_START_HEIGHT:-1000}"
export NIUMETA_GENESIS_START_TIME="${NIUMETA_GENESIS_START_TIME:-$((NOW - 60))}"
export NIUMETA_DEPLOY_OUT="${NIUMETA_DEPLOY_OUT:-$PWD/broadcast/DeployEthL1.s.sol/1/dry-run-${HARDFORK}.json}"

FOUNDRY_OUT="${FOUNDRY_OUT:-out-deploy}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-cache-deploy}" \
  forge script script/DeployEthL1.s.sol --offline --evm-version "$HARDFORK" --rpc-url "$RPC" --broadcast --slow --private-key "$KEY0" -vv

VAULT=$(python3 -I -c 'import json,sys; print(json.load(open(sys.argv[1]))["vault"])' "$NIUMETA_DEPLOY_OUT")
echo "== re-verify from chain (verify(address)) =="
FOUNDRY_OUT="${FOUNDRY_OUT:-out-deploy}" FOUNDRY_CACHE_PATH="${FOUNDRY_CACHE_PATH:-cache-deploy}" \
  forge script script/DeployEthL1.s.sol --offline --evm-version "$HARDFORK" --rpc-url "$RPC" --sig 'verify(address)' "$VAULT" -vv
echo "== gas per deployment transaction =="
python3 -I - "broadcast/DeployEthL1.s.sol/1/run-latest.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
for tx, rc in zip(d["transactions"], d["receipts"]):
    print(f'{tx.get("contractName") or "?":28s} {tx.get("contractAddress")}  gasUsed={int(rc["gasUsed"], 16):>9,d}')
PY
