# Test-bed evidence

[简体中文](README.zh-CN.md)

Raw data behind the [test-bed history](../TESTBED.md) and the [incident archive](../INCIDENTS.md). Everything here is numbers exported by a script. The raw evidence itself, 154 GB of logs,
metrics, images and binaries, is not published: it contains internal network details and the node software, which is not open yet.

| File | Contents |
|---|---|
| [`blocks/`](https://github.com/niumeta/niumeta-reports/tree/main/evidence/blocks) | One file per finished run: every block height and when our monitor first saw it (Unix time, seconds). The history table can be recomputed from these |
| [`windows/`](https://github.com/niumeta/niumeta-reports/tree/main/evidence/windows) | Evaluation windows named in a [plan](../plans/README.md): block times inside the window, monitoring samples since the start of the run (numbers and rule names only), and a `check.py` that recomputes the verdict |
| [`restart-drills.csv`](restart-drills.csv) | Results of the scripted restart drills: S1 restarts single validators, S4 restarts the whole network |
| [`storage-node-memory.csv`](storage-node-memory.csv) | Memory of the storage nodes per monitoring sample: mean and maximum over all nodes that answered |
| [`raw-digests.json`](raw-digests.json) | A fingerprint of the raw evidence of each run, see below |

## Limits

- Block times are when the monitor saw a block, not when it was made. Where the monitor missed heights, the history table counts no pause.
- `restart-drills.csv` contains only the drills that wrote a machine-readable summary. Other drills, such as freezing seats or keeping one validator offline for hours, are described in the incident archive.
- Memory sample times come from the sample files. Samples taken during load and without load are mixed. See the history for which runs had load.
- The current run is added once it has ended.

## Fingerprints of the raw evidence

For every run we listed all raw files with their SHA-256 hashes and kept that list privately. `raw-digests.json` publishes the SHA-256 of each list, the number of files and the total size.
If we later show the raw evidence to an auditor, they can check that the files are the ones we had when we published this, and that nothing was added, removed or changed.
