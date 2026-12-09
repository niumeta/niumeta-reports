# Summarise replay logs: per-proof cycles and distribution (min / median / mean / max) per series.
import re, statistics, sys
for path in sys.argv[1:]:
    rows = []
    for l in open(path):
        m = re.search(r"proof (\d+) c0=(\d+) c1=(\d+).*?chain=(\S+).*?(view .*?)\s+total=(\d+) user=(\d+) paging=(\d+).*?same=(\d)", l)
        if m:
            k, c0, c1, chain, views, tot, usr, pag, same = m.groups()
            links = int(c1) - int(c0) + 1
            rows.append((int(k), int(c0), int(c1), links, chain, views.strip(), int(tot), int(usr), int(pag), same))
    if not rows:
        print(path, "no exec rows"); continue
    print(f"== {path}: {len(rows)} proofs (exec), chain ok {sum(r[4]=='ok' for r in rows)}, journal==native {sum(r[9]=='1' for r in rows)}")
    for r in rows:
        print(f"  p{r[0]:<3} {r[1]}→{r[2]} links {r[3]:<3} total {r[6]/1e9:6.3f} G  user {r[7]/1e9:6.3f}  paging {r[8]/1e6:7.1f} M  {r[5]}")
    tot = [r[6] / 1e9 for r in rows]
    per = [r[6] / 1e9 / r[3] for r in rows]
    print(f"  total G: min {min(tot):.3f} median {statistics.median(tot):.3f} mean {statistics.mean(tot):.3f} max {max(tot):.3f}")
    print(f"  per link G: min {min(per):.3f} median {statistics.median(per):.3f} mean {statistics.mean(per):.3f} max {max(per):.3f}")
