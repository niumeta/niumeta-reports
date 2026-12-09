# eth-fin-diff — D-23 third-party differential harness (P3-B §4.3)

Independent of both inbound-finality guests: uses only their frozen CLIs (P3-M1 §9, P3-M2 §B3.3), the
documented raw-data layouts, the beacon API and the P3-B spec. No source of `eth-fin-sp1` / `eth-fin-r0`
was read. Results and analysis: `docs/交接班/节点/bridge-eth-p3/P3-D-SP1与RISC-Zero差分测试.md`.

| file | role |
|---|---|
| `canon.py` | build one canonical raw snapshot (union of the two teams' fetched data, cross-checked; missing header responses fetched) |
| `materialize.py` | derive each implementation's input directory from the snapshot (symlinks to the same bytes; only SP1 `cp_<E>.json` wrapper generated) |
| `diffrun.py` | run both CLIs on a list of spec-level jobs `(C0, C1, V_init | rebind, L_max)` and classify AGREE / AGREE_NONACCEPT / DISAGREE / ERROR |
| `chain.py` | chained cross-proof replay (next V_init = checkpoint of previous A1, C0 = previous C1) |
| `mutate.py` | API-response-level mutations of the snapshot |
| `acc.py` | third independent computation of A v2 (P3-B §2.2) from a raw state |
| `report.py` | summary / every non-agreement / accumulator cross-check |

Typical use (paths on the source machine):

```
D=/data/niumeta-cargo/scratch/eth-fin-diff
python3 -I canon.py --out $D/canon --sp1 <sp1-data> --r0 <r0-raw> --r0 <r0-raw3> --check-state-hash
python3 -I materialize.py --canon $D/canon --out $D/base
python3 -I diffrun.py --cases cases.jsonl --out res.jsonl --sp1 <eth-fin-sp1-host> --r0 <eth-fin-r0-host> -j 24
python3 -I report.py res.jsonl --amap amap.jsonl
```

Binaries are run under `nice -n 19`; R0 `--exec` under `systemd-run --user --scope -p MemoryMax=40G`.

PV layout (REIMB-R2-SWITCH, 2026-11-23; P3-B V1.2.2 §3.1): 434 B = 402 B statement ‖ 32 B `reimb_recipient`. `diffrun.py`
passes the same non-zero recipient (`--reimb-recipient`, default `c0c1…df`; per-case field `recipient`) to both CLIs and
classifies an ACCEPT whose PV[402..434] differs from it as ERROR, so AGREE also proves both guests echo the recipient.
