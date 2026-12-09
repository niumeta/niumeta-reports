// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {console} from "forge-std/Test.sol";
import {DeployEthL1} from "../../script/DeployEthL1.s.sol";
import {NiuMetaBatchAtm, NiuMetaAnchorCodec} from "../../src/Ethereum/NiuMetaBatchAtm.sol";
import {NiuMetaL1Vault} from "../../src/Ethereum/NiuMetaL1Vault.sol";
import {NiuMetaPauseAuthority} from "../../src/Ethereum/NiuMetaPauseAuthority.sol";
import {NiuMetaGovernanceAuthority} from "../../src/Ethereum/NiuMetaGovernanceAuthority.sol";
import {NiuMetaGovernanceExecutor} from "../../src/Ethereum/NiuMetaGovernanceExecutor.sol";
import {MockG1Add} from "./PauseAuthority.t.sol";
import {RealCommitteeKit} from "./RealCommitteeKit.sol";

/// @notice Regression gate for the Osaka per-transaction gas cap (EIP-7825: 2^24 = 16 777 216).
///         Every deployment transaction and every atm-replacement transaction (real mainnet bare verifier
///         runtimes etched at their addresses, C-8 parameters) must stay <= 85 % of the cap — including the
///         REAL governance path `executor.queue` + `executor.execute(PROPOSE_ATM)` (audit H-1: the executor's
///         own extra config-hash scan pushed `execute` to 20.4 M, above the cap, while this gate only measured a
///         pranked direct `vault.proposeAtm`). Under Prague the PROPOSE_ATM action is queued by a real 99/129
///         co-signature of a real genesis committee; without EIP-2537 (cancun run) the queue step is replaced by
///         writing `eta[h]` (the measured `execute` path is identical; `NIUMETA_REQUIRE_EIP2537=1` forbids the
///         fallback).
///         Reason for 15 % headroom (2 516 582 gas): (a) the in-test figure is execution gas measured with
///         `gasleft` plus an analytic intrinsic cost, not a node receipt; (b) cold/warm access differences
///         (verifier code, EXTCODEHASH scans) and genesis-value / address-dependent zero-byte counts move the
///         figure by tens of thousands; (c) a future compiler / library bump or a larger atm must not silently
///         eat the whole slack — the gate trips long before the cap is reached.
///         Run: `forge test --evm-version prague --match-contract DeployGasCap -vv`.
contract DeployGasCapTest is RealCommitteeKit {
    address internal constant SP1 = 0xc3c6dDDAc8829b233Dc6536Ec024775a57b0AF2A;
    address internal constant R0 = 0x8c915b5071206C6E328BC18529586c513408aB3b;
    address internal constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    bytes internal constant G1 =
        hex"0000000000000000000000000000000017f1d3a73197d7942695638c4fa9ac0fc3688c4f9774b905a14e3a3f171bac586c55e83ff97a1aeffb3af00adb22c6bb0000000000000000000000000000000008b3f481e3aaa0f1a09e30ed741d8ae4fcf5e095d5d00af600db18cb2c04b3edd03cc744a2888ae40caa232946c5e7e1";

    uint256 internal constant CAP = 1 << 24; // EIP-7825
    uint256 internal constant LIMIT = (CAP * 85) / 100; // >= 15 % headroom

    DeployEthL1 internal s;
    address internal me = address(0xD3910);
    bool internal real;
    RealCommittee internal com; // real mode only

    function setUp() public {
        vm.chainId(1);
        vm.warp(1_800_000_000);
        real = _hasBls();
        if (!real) {
            require(!vm.envOr("NIUMETA_REQUIRE_EIP2537", false), "EIP-2537 required: run with --evm-version prague");
            vm.etch(address(0x0b), address(new MockG1Add()).code);
        } else {
            RealCommittee memory c = _realCommittee(7);
            com.committeeRoot = c.committeeRoot;
            com.pkRoot = c.pkRoot;
            for (uint256 i = 0; i < 129; i++) {
                com.pks.push(c.pks[i]);
                com.sks.push(c.sks[i]);
                com.leaves.push(c.leaves[i]);
            }
        }
        vm.etch(SP1, vm.parseBytes(vm.readFile("test/Ethereum/mocks/mainnet/SP1VerifierPlonk_v6.1.0_0xc3c6dDDA.runtime.hex")));
        vm.etch(R0, vm.parseBytes(vm.readFile("test/Ethereum/mocks/mainnet/RiscZeroGroth16Verifier_0x8c915b50.runtime.hex")));
        vm.etch(USDC, hex"fe");
        s = new DeployEthL1();
    }

    /// intrinsic gas of a transaction with `data` (EIP-2028 calldata, 21000 base, 32000 create, EIP-3860 words),
    /// at least the EIP-7623 floor.
    function _intrinsic(bytes memory data, bool create) internal pure returns (uint256 g) {
        uint256 tokens;
        for (uint256 i; i < data.length; ++i) {
            tokens += data[i] == 0 ? 1 : 4;
        }
        g = 21_000 + tokens * 4;
        if (create) g += 32_000 + 2 * ((data.length + 31) / 32);
        uint256 floor = 21_000 + tokens * 10;
        if (floor > g) g = floor;
    }

    function _assertBudget(string memory label, uint256 execGas, bytes memory data, bool create)
        internal
        pure
        returns (uint256 total)
    {
        total = execGas + _intrinsic(data, create);
        console.log(label, total);
        assertLe(total, LIMIT, label);
    }

    function _genesis() internal view returns (DeployEthL1.Genesis memory g) {
        g.networkId = keccak256(abi.encodePacked("NiuMeta", keccak256("test genesis")));
        g.end = NiuMetaBatchAtm.Endpoint({
            epoch: 7,
            committeeRoot: real ? com.committeeRoot : keccak256("committeeRoot"),
            pkRoot: real ? com.pkRoot : keccak256("pkRoot"),
            startHeight: 42_000,
            startTime: uint64(vm.getBlockTimestamp() - 1 hours)
        });
    }

    function _newAtm(address vault, address pauseAuth, address exec, DeployEthL1.Genesis memory g)
        internal
        returns (NiuMetaBatchAtm a, uint256 gas, bytes memory initcode)
    {
        uint16[] memory shards = new uint16[](1);
        NiuMetaBatchAtm.Endpoint[] memory ends = new NiuMetaBatchAtm.Endpoint[](1);
        ends[0] = g.end;
        NiuMetaBatchAtm.Params memory p = s.params(vault, pauseAuth, exec, g.networkId);
        initcode = abi.encodePacked(type(NiuMetaBatchAtm).creationCode, abi.encode(p, shards, ends));
        gas = gasleft();
        a = new NiuMetaBatchAtm(p, shards, ends);
        gas -= gasleft();
    }

    function test_gasCap_deployment_and_proposeAtm() public {
        DeployEthL1.Genesis memory g = _genesis();
        uint64 n = vm.getNonce(address(this));
        address vaultAddr = vm.computeCreateAddress(address(this), n + 4);
        uint256 t;
        uint256 gs;

        gs = gasleft();
        NiuMetaPauseAuthority pa = new NiuMetaPauseAuthority();
        gs -= gasleft();
        _assertBudget("1 PauseAuthority          ", gs, type(NiuMetaPauseAuthority).creationCode, true);

        gs = gasleft();
        NiuMetaGovernanceAuthority ga = new NiuMetaGovernanceAuthority();
        gs -= gasleft();
        _assertBudget("2 GovernanceAuthority     ", gs, type(NiuMetaGovernanceAuthority).creationCode, true);

        gs = gasleft();
        NiuMetaGovernanceExecutor ex = new NiuMetaGovernanceExecutor(vaultAddr, address(ga));
        gs -= gasleft();
        _assertBudget(
            "3 GovernanceExecutor      ",
            gs,
            abi.encodePacked(type(NiuMetaGovernanceExecutor).creationCode, abi.encode(vaultAddr, address(ga))),
            true
        );

        (NiuMetaBatchAtm atm, uint256 atmGas, bytes memory atmInit) =
            _newAtm(vaultAddr, address(pa), address(ex), g);
        _assertBudget("4 BatchAtm (+Pv)          ", atmGas, atmInit, true);

        NiuMetaL1Vault.BudgetParams memory bp = NiuMetaL1Vault.BudgetParams(100_000e6, 5_000e6, 1_000_000e6);
        gs = gasleft();
        NiuMetaL1Vault vault = new NiuMetaL1Vault(USDC, address(ex), address(pa), address(atm), bp, 50_000_000);
        gs -= gasleft();
        t = _assertBudget(
            "5 L1Vault (installs atm)  ",
            gs,
            abi.encodePacked(
                type(NiuMetaL1Vault).creationCode, abi.encode(USDC, address(ex), address(pa), address(atm), bp, 50_000_000)
            ),
            true
        );
        assertEq(address(vault), vaultAddr);

        // ── proposeAtm of a fresh atm: deploy + propose (governance = executor) + timelock + execute ──
        (NiuMetaBatchAtm atm2, uint256 atm2Gas, bytes memory atm2Init) =
            _newAtm(address(vault), address(pa), address(ex), g);
        _assertBudget("6 new BatchAtm (+Pv)      ", atm2Gas, atm2Init, true);

        bytes memory cd = abi.encodeCall(NiuMetaL1Vault.proposeAtm, (address(atm2)));
        vm.prank(address(ex));
        gs = gasleft();
        vault.proposeAtm(address(atm2));
        gs -= gasleft();
        t = _assertBudget("7 vault.proposeAtm (prank)", gs, cd, false);

        // ── H-1: the real governance path — executor.queue (99/129) + executor.execute(PROPOSE_ATM) ──
        NiuMetaGovernanceExecutor.Action memory a = NiuMetaGovernanceExecutor.Action({
            shard: 0,
            seq: 1,
            kind: 3,
            target: address(vault),
            arg: bytes32(uint256(uint160(address(atm2)))),
            nonce: 0,
            codeHash: address(atm2).codehash,
            configHash: vault.atmConfigHash(address(atm2)),
            prevValidUntil: 0,
            validUntil: uint64(block.timestamp + 7 days)
        });
        bytes32 h = ex.actionHash(a);
        if (real) {
            bytes memory cs = _govCosign(atm, ga, g, h);
            cd = abi.encodeCall(NiuMetaGovernanceExecutor.queue, (a, cs));
            gs = gasleft();
            ex.queue(a, cs);
            gs -= gasleft();
            _assertBudget("7a executor.queue (99/129)", gs, cd, false);
        } else {
            // cancun: no EIP-2537 ⇒ place the queued state directly (execute below is the real path)
            vm.store(address(ex), keccak256(abi.encode(h, uint256(1))), bytes32(block.timestamp + 3 days));
        }
        assertEq(ex.eta(h), block.timestamp + 3 days, "queued");
        vm.warp(block.timestamp + 3 days);
        cd = abi.encodeCall(NiuMetaGovernanceExecutor.execute, (a));
        gs = gasleft();
        ex.execute(a);
        gs -= gasleft();
        t = _assertBudget("7b executor.execute(PROPOSE_ATM)", gs, cd, false);
        assertEq(vault.pendingAtm(), address(atm2));
        assertEq(vault.pendingAtmConfigHash(), a.configHash);

        vm.warp(block.timestamp + 3 days + 1);
        cd = abi.encodeCall(NiuMetaL1Vault.executeAtm, ());
        gs = gasleft();
        vault.executeAtm();
        gs -= gasleft();
        _assertBudget("8 vault.executeAtm       ", gs, cd, false);
        assertEq(vault.atm(), address(atm2));
    }

    /// @dev ≥ 99 co-signature of the genesis committee (effective committee of shard 0 of `atm`), governance DST.
    function _govCosign(NiuMetaBatchAtm atm, NiuMetaGovernanceAuthority ga, DeployEthL1.Genesis memory g, bytes32 h)
        internal
        view
        returns (bytes memory)
    {
        NiuMetaBatchAtm.AnchorState memory st = _genesisAnchor(atm, g);
        return abi.encode(_cosignStruct(g, st, ga.hashToG2(h)));
    }

    function _cosignStruct(DeployEthL1.Genesis memory g, NiuMetaBatchAtm.AnchorState memory st, bytes memory hm)
        internal
        view
        returns (NiuMetaPauseAuthority.CoSign memory cs)
    {
        RealCommittee memory c;
        c.pks = com.pks;
        c.sks = com.sks;
        c.leaves = com.leaves;
        uint256 mask = _firstN(99);
        cs.shard = 0;
        cs.end = g.end;
        cs.st = st;
        cs.signers = mask;
        cs.signerKeys = _signerKeys(c, mask);
        cs.otherLeaves = _otherLeaves(c, mask);
        cs.signature = _aggSign(c, mask, hm);
    }

    function _genesisAnchor(NiuMetaBatchAtm atm, DeployEthL1.Genesis memory g)
        internal
        view
        returns (NiuMetaBatchAtm.AnchorState memory st)
    {
        NiuMetaBatchAtm.AnchorView memory v;
        v.effCommit = keccak256(
            abi.encode(
                atm.ANCHOR_COMMIT_TAG(),
                g.networkId,
                uint16(0),
                g.end.epoch,
                g.end.committeeRoot,
                g.end.pkRoot,
                g.end.startHeight,
                g.end.startTime
            )
        );
        v.effEpoch = g.end.epoch;
        v.effTime = g.end.startTime; // M-1: genesis anchor ages from the committee start time
        st = NiuMetaAnchorCodec.packAnchor(v);
        assertEq(keccak256(abi.encode(st)), atm.anchorHash(0), "genesis anchor preimage");
    }
}
