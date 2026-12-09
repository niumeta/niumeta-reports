# Fetch light-client bootstraps for every epoch E with state_e{E}.ssz in RAW whose checkpoint root is known from the
# fetched block headers (root at start_slot(E), empty slot ⇒ latest earlier block). Same raw-window layout as fetch.py.
import glob, json, os, sys, urllib.request
RAW = sys.argv[1]
PN = "https://ethereum-beacon-api.publicnode.com"
hdr = {}
for p in glob.glob(f"{RAW}/blocks/*.hdr.json"):
    hdr[int(os.path.basename(p).split(".")[0])] = json.load(open(p))["data"]["root"]
for p in sorted(glob.glob(f"{RAW}/state_e*.ssz")):
    e = int(os.path.basename(p)[7:-4]); s = e * 32
    cands = [x for x in hdr if x <= s]
    if not cands or max(hdr) < s:
        continue
    root = hdr[max(cands)]
    out = f"{RAW}/bootstrap_{root}.json"
    if os.path.exists(out):
        continue
    req = urllib.request.Request(f"{PN}/eth/v1/beacon/light_client/bootstrap/{root}", headers={"User-Agent": "niumeta-m2"})
    try:
        open(out, "wb").write(urllib.request.urlopen(req, timeout=60).read()); print("bootstrap", e, root, flush=True)
    except Exception as x:
        print("no bootstrap", e, root, x, flush=True)
