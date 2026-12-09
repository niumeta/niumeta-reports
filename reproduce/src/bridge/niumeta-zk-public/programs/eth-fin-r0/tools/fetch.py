# Fetch raw mainnet beacon data (SSZ states via checkpointz, JSON blocks/committees via publicnode).
import json, os, sys, time, urllib.request
OUT = sys.argv[1]
E0 = int(sys.argv[2]); NE = int(sys.argv[3])   # states for epochs E0..E0+NE-1 ; blocks/committees through E0+NE+1
PN = "https://ethereum-beacon-api.publicnode.com"
CPZ = ["https://beaconstate.ethstaker.cc", "https://sync-mainnet.beaconcha.in", "https://mainnet-checkpoint-sync.attestant.io"]
def get(url, accept="application/json", tries=6):
    for i in range(tries):
        try:
            req = urllib.request.Request(url, headers={"Accept": accept, "User-Agent": "niumeta-m2"})
            with urllib.request.urlopen(req, timeout=600) as r:
                return r.read()
        except Exception as e:
            print("retry", url, e, flush=True); time.sleep(5 + 5 * i)
    raise SystemExit("failed " + url)
def fin_epoch():
    return int(json.loads(get(PN + "/eth/v1/beacon/states/head/finality_checkpoints"))["data"]["finalized"]["epoch"])
os.makedirs(OUT + "/blocks", exist_ok=True)
for e in range(E0, E0 + NE):
    p = f"{OUT}/state_e{e}.ssz"
    if os.path.exists(p):
        continue
    while True:
        f = fin_epoch()
        if f == e:
            break
        if f > e:
            print("missed finalized window for", e, "now", f, flush=True); break
        time.sleep(20)
    # checkpointz caches lag the finality head: retry for a few minutes before giving up on this epoch.
    # NB: if start_slot(e) is empty, providers serve a state that is not header(cp).state_root — unusable.
    for _round in range(10 if f == e else 0):
        if os.path.exists(p):
            break
        for c in CPZ:
            if os.path.exists(p):
                break
            try:
                d = get(c + "/eth/v2/debug/beacon/states/finalized", "application/octet-stream", 2)
                slot = int.from_bytes(d[40:48], "little")
                if slot // 32 == e:
                    open(p + ".tmp", "wb").write(d); os.rename(p + ".tmp", p); print("state", e, len(d), flush=True); break
                print("cpz", c, "served slot", slot, flush=True)
            except SystemExit as x:
                print(x, flush=True)
        if not os.path.exists(p):
            time.sleep(30)
last_epoch = E0 + NE + 1
while fin_epoch() < last_epoch + 1:
    time.sleep(30)
for e in range(E0, last_epoch + 1):
    cp = f"{OUT}/committees_e{e}.json"
    if not os.path.exists(cp):
        open(cp, "wb").write(get(f"{PN}/eth/v1/beacon/states/finalized/committees?epoch={e}"))
    for s in range(e * 32, e * 32 + 32):
        bp = f"{OUT}/blocks/{s}.json"; hp = f"{OUT}/blocks/{s}.hdr.json"
        if os.path.exists(bp) or os.path.exists(bp + ".empty"):
            continue
        try:
            h = get(f"{PN}/eth/v1/beacon/headers/{s}", tries=2)
        except SystemExit:
            open(bp + ".empty", "w").write(""); continue
        open(hp, "wb").write(h)
        open(bp, "wb").write(get(f"{PN}/eth/v2/beacon/blocks/{s}"))
    print("epoch done", e, flush=True)
print("ALL DONE", flush=True)
