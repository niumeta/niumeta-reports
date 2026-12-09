#!/usr/bin/env bash
# P3-C: Ethereum-mainnet verifier bytecode parity for the outbound atm (NiuMetaBatchAtm).
#
# Rebuilds the vendored verifiers from source and compares the runtime code with the official
# Ethereum mainnet deployments (read-only eth_getCode; no transaction is sent anywhere):
#
#   RiscZeroGroth16Verifier  vendor/risc0-ethereum-v3.1.0   (solc 0.8.26, via_ir, cancun, runs 10000,
#       bytecode_hash none — upstream contracts/foundry.toml) deployed into a throw-away local anvil
#       with the ControlID constructor args, then compared in full (immutables included) with
#       0x8c915b5071206C6E328BC18529586c513408aB3b (risc0-ethereum deployment.toml "3.1.0", selector
#       0xe71e6620 — the GHSA-mm6c-35cm-g4x2 / GHSA-g6qg-9j8p-7j87 fixed verifier; ZKETH 2026-11-17).
#       The pre-fix 3.0.0 verifier 0x2a098988…a84D (selector 0x73c457ba) is no longer used anywhere.
#   SP1Verifier (PLONK / Groth16) vendor/sp1-contracts-v6.1.0  compiled with solc 0.8.20 standard
#       JSON using the exact settings of the verified deployment (Sourcify exact_match: optimizer
#       200, evm shanghai, ipfs metadata, upstream remappings) and compared in full (CBOR metadata
#       included) with 0xc3c6dDDAc8829b233Dc6536Ec024775a57b0AF2A / 0xb69f2584CBcFf99a58C4e7002E8b89Af54a6f4e2
#       (sp1-contracts v6.1.0 contracts/deployments/1.json).
#
# Also re-derives the test fixtures test/Ethereum/mocks/*_v6.1.0 / *_v3.1.0 .creation.hex and
# fails if they differ from the committed copies.
#
# Usage: ETH_RPC_URL=https://ethereum-rpc.publicnode.com bash script/verify_eth_l1_verifier_bytecode.sh
# Needs: forge, anvil, cast, python3, solc 0.8.20 / 0.8.26 (svm: ~/.local/share/svm or ~/.svm).
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
RPC="${ETH_RPC_URL:-https://ethereum-rpc.publicnode.com}"
WORK="$(mktemp -d)"
trap 'kill "${ANVIL_PID:-0}" 2>/dev/null || true; rm -rf "$WORK"' EXIT

find_solc() {
  for d in "$HOME/.local/share/svm" "$HOME/.svm"; do
    [ -x "$d/$1/solc-$1" ] && { echo "$d/$1/solc-$1"; return; }
  done
  echo "solc $1 not found (forge build once with that version, or svm install $1)" >&2; exit 2
}
SOLC_0820="${SOLC_0820:-$(find_solc 0.8.20)}"

R0_ADDR=0x8c915b5071206C6E328BC18529586c513408aB3b
SP1_PLONK_ADDR=0xc3c6dDDAc8829b233Dc6536Ec024775a57b0AF2A
SP1_GROTH_ADDR=0xb69f2584CBcFf99a58C4e7002E8b89Af54a6f4e2
for a in $R0_ADDR $SP1_PLONK_ADDR $SP1_GROTH_ADDR; do cast code "$a" --rpc-url "$RPC" > "$WORK/chain_$a.hex"; done

echo "== RISC Zero (forge, vendor profile)"
(cd "$HERE/vendor/risc0-ethereum-v3.1.0" && FOUNDRY_OUT="$WORK/r0-out" FOUNDRY_CACHE_PATH="$WORK/r0-cache" forge build --quiet)
PORT="${ANVIL_PORT:-18746}"
anvil --port "$PORT" --hardfork cancun --silent & ANVIL_PID=$!
for _ in $(seq 1 40); do cast block-number --rpc-url "http://127.0.0.1:$PORT" >/dev/null 2>&1 && break; sleep 0.25; done

echo "== compare (RISC Zero: local anvil deploy; SP1: solc 0.8.20 standard JSON with the deployment settings)"
python3 -I - "$HERE" "$WORK" "$SOLC_0820" "$PORT" "$R0_ADDR" "$SP1_PLONK_ADDR" "$SP1_GROTH_ADDR" <<'EOF'
import json, subprocess, sys
here, work, solc, port, r0, plonk, groth = sys.argv[1:]
rc = 0
def chain(a): return open(f"{work}/chain_{a}.hex").read().strip()[2:]
def local_rpc(cmd, *args):
    r = subprocess.run(["cast", cmd, "--rpc-url", f"http://127.0.0.1:{port}", *args], capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit(f"cast {cmd} failed: {r.stderr.strip()[:400]}")
    return r.stdout.strip()
def fixture(name, hexstr, prefix):
    global rc
    p = f"{here}/test/Ethereum/mocks/{name}"
    want = (("0x" if prefix else "") + hexstr)
    got = open(p).read().strip()
    ok = got == want
    print(f"  fixture {name}: {'OK' if ok else 'DIFF'}")
    rc |= (not ok)

# RISC Zero: creation ‖ abi.encode(CONTROL_ROOT, BN254_CONTROL_ID); router fixture admin 0x…a11c
CR = "e6feef13db7aed4a731c7b0852de1f5c89b137726073f625d05333184d3a551d"
BN = "0ac2eaf9d5ae64ffb75c4747fde32456e9ee6db3b32350cb2a0614ba91d081de"
g = json.load(open(f"{work}/r0-out/RiscZeroGroth16Verifier.sol/RiscZeroGroth16Verifier.json"))["bytecode"]["object"][2:]
rt = json.load(open(f"{work}/r0-out/RiscZeroVerifierRouter.sol/RiscZeroVerifierRouter.json"))["bytecode"]["object"][2:]
pk = "0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80"  # anvil dev key, local only
out = json.loads(local_rpc("send", "--private-key", pk, "--json", "--create", "0x" + g + CR + BN))
code = local_rpc("code", out["contractAddress"])[2:]
eq = code == chain(r0)
print(f"  RiscZeroGroth16Verifier runtime {len(code)//2} B vs {r0}: {'FULL EQUAL' if eq else 'DIFFERENT'}")
rc |= (not eq)
fixture("RiscZeroGroth16Verifier_v3.1.0.creation.hex", g + CR + BN, False)
fixture("RiscZeroVerifierRouter_v3.1.0.creation.hex", rt + "00" * 30 + "a11c", False)

settings = {
    "viaIR": False,
    "metadata": {"appendCBOR": True, "bytecodeHash": "ipfs", "useLiteralContent": False},
    "optimizer": {"runs": 200, "enabled": True},
    "evmVersion": "shanghai",
    "remappings": [
        "@openzeppelin/contracts/=lib/openzeppelin-contracts/contracts/",
        "ds-test/=lib/openzeppelin-contracts/lib/forge-std/lib/ds-test/src/",
        "erc4626-tests/=lib/openzeppelin-contracts/lib/erc4626-tests/",
        "forge-std/=lib/forge-std/src/",
        "openzeppelin-contracts/=lib/openzeppelin-contracts/",
    ],
    "outputSelection": {"*": {"*": ["evm.bytecode.object", "evm.deployedBytecode.object"]}},
}
V = f"{here}/vendor/sp1-contracts-v6.1.0/"
for kind, inner, addr in [("Plonk", "PlonkVerifier", plonk), ("Groth16", "Groth16Verifier", groth)]:
    main = f"src/v6.1.0/SP1Verifier{kind}.sol"
    srcs = ["src/ISP1Verifier.sol", f"src/v6.1.0/{inner}.sol", main]
    inp = {"language": "Solidity", "sources": {s: {"content": open(V + s).read()} for s in srcs}, "settings": settings}
    o = json.loads(subprocess.run([solc, "--standard-json"], input=json.dumps(inp), capture_output=True, text=True, check=True).stdout)
    c = o["contracts"][main]["SP1Verifier"]["evm"]
    eq = c["deployedBytecode"]["object"] == chain(addr)
    print(f"  SP1Verifier{kind} runtime {len(c['deployedBytecode']['object'])//2} B vs {addr}: {'FULL EQUAL' if eq else 'DIFFERENT'}")
    rc |= (not eq)
    fixture(f"BatchAtmSP1Verifier{kind}_v6.1.0.creation.hex", c["bytecode"]["object"], True)
sys.exit(1 if rc else 0)
EOF
echo "PASS"
