#!/usr/bin/env python3
"""Recompute the four pass criteria of run v37, hours 84 to 120, from the two files next to this script.

Criteria: plans/2026-12-11-v37-past-five-days.md (published 2026-12-11, not edited afterwards).
Usage:  python3 check.py            (reads blocks.csv and monitor.csv from this directory)
Only the Python standard library is used. Prints the numbers quoted in the report.
"""
import collections, csv, datetime as dt, pathlib, sys

HERE = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else __file__).resolve()
HERE = HERE if HERE.is_dir() else HERE.parent
UTC = dt.timezone.utc


def ts(s):
    return dt.datetime.strptime(s, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=UTC).timestamp()


def iso(t):
    return dt.datetime.fromtimestamp(t, UTC).strftime("%Y-%m-%d %H:%M:%SZ")


START = ts("2026-12-08T02:10:47Z")          # run v37 started
T0, T1 = START + 84 * 3600, START + 120 * 3600
PAUSE_MAX_S = 12.0                         # criterion 1
HOUR = lambda t: (t - START) / 3600

blocks = [(int(r["height"]), float(r["first_seen_unix"])) for r in csv.DictReader(open(HERE / "blocks.csv"))]
mon_all = list(csv.DictReader(open(HERE / "monitor.csv")))
for r in mon_all:
    r["t"] = ts(r["sampled_at_utc"])
    r["fail"], r["warn"] = set(r["failed_rules"].split()), set(r["warned_rules"].split())
mon = [r for r in mon_all if T0 <= r["t"] < T1]

print(f"Window: {iso(T0)} to {iso(T1)} (hours 84 to 120 of run v37)")
print()

# ---- 1. pauses between consecutive blocks (any pause overlapping the window counts) ----
gaps, unobserved = [], []
for (h0, a), (h1, b) in zip(blocks, blocks[1:]):
    if b <= T0 or a >= T1:
        continue
    (gaps if h1 == h0 + 1 else unobserved).append((b - a, h0, h1, a))
inside = [h for h, t in blocks if T0 <= t < T1]
over = [g for g in gaps if g[0] > PAUSE_MAX_S]
c1 = not over and not unobserved
print("1. Pauses between consecutive blocks")
print(f"   blocks first seen in the window: {len(inside)} (heights {inside[0]} to {inside[-1]})")
tin = [t for _, t in blocks if T0 <= t < T1]
print(f"   mean interval: {(tin[-1] - tin[0]) / (len(tin) - 1):.3f} s")
print(f"   pauses over {PAUSE_MAX_S:.0f} s: {len(over)}")
print(f"   heights the monitor did not see: {sum(h1 - h0 - 1 for _, h0, h1, _ in unobserved)}")
print("   longest pauses: " + "; ".join(f"{g:.3f} s before height {h1} at {iso(a + g)}" for g, _, h1, a in sorted(gaps, reverse=True)[:5]))
print(f"   pauses of 10 s or more: {sum(g[0] >= 10 for g in gaps)}")
print(f"   -> {'MET' if c1 else 'NOT MET'}")
print()


def rule(tag, name):
    f = [r for r in mon if tag in r["fail"]]
    w = [r for r in mon if tag in r["warn"]]
    ok = bool(mon) and not f and not w
    print(f"{name}")
    print(f"   monitoring samples in the window: {len(mon)}; {tag} failed in {len(f)}, warned in {len(w)}")
    if f or w:
        print(f"   first: {iso(min(r['t'] for r in f + w))}, last: {iso(max(r['t'] for r in f + w))}")
    print(f"   -> {'MET' if ok else 'NOT MET'}")
    print()
    return ok


c2 = rule("F11", "2. Committee rotation: at least 8 distinct seats swapped in per 600 blocks (rule F11)")
c3 = rule("F4", "3. No seat whose own transactions stop being included, per seat, 10-minute window (rule F4)")

# ---- 4. fast-sync snapshot size (rule F5; fails at 80 % of the limit) ----
f5 = [r for r in mon if "F5" in r["fail"]]
c4 = bool(mon) and not f5 and not any("F5" in r["warn"] for r in mon)
print("4. Fast-sync snapshot stays under 80 % of its size limit, no snapshot refused as too large (rule F5)")
print(f"   F5 failed in {len(f5)} of {len(mon)} samples in the window")
first = lambda pred: next((r for r in mon_all if pred(r)), None)
cap = lambda r: float(r["f5_max_cap_ratio_listed"] or 0)
for label, r in (("first sample over 80 % of the limit", first(lambda r: "F5" in r["fail"] and cap(r) > 0.8)),
                 ("first sample with a snapshot refused as too large", first(lambda r: int(r["f5_seats_with_too_large"]) > 0)),
                 ("first sample at or over 100 % of the limit", first(lambda r: cap(r) >= 1.0))):
    print(f"   {label}: " + (f"{iso(r['t'])} (hour {HOUR(r['t']):.1f}), size {cap(r):.3f} of the limit" if r else "none"))
last = mon[-1] if mon else None
if last:
    print(f"   last sample in the window: {iso(last['t'])}, size {cap(last):.3f} of the limit, "
          f"seats with refused snapshots in the 10 minutes before: {last['f5_seats_with_too_large']} of {last['expert_seats']}")
print(f"   samples in the window with at least one refused snapshot: {sum(int(r['f5_seats_with_too_large']) > 0 for r in mon)}")
print(f"   -> {'MET' if c4 else 'NOT MET'}")
print()

# ---- conditions that make the run "incomplete" ----
lost = [r for r in mon if r["expert_reachable"] != r["expert_seats"] or r["guardian_reachable"] != r["guardian_seats"]]
seatsets = sorted({(r["expert_seats"], r["guardian_seats"]) for r in mon})
cover = [b["t"] - a["t"] for a, b in zip(mon, mon[1:])] + ([mon[0]["t"] - T0, T1 - mon[-1]["t"]] if mon else [])
chain_to_end = bool(inside) and max(t for _, t in blocks) >= T1
incomplete = bool(lost) or len(seatsets) != 1 or not chain_to_end or bool(unobserved)
print("Conditions for 'incomplete' (seat lost, chain halted, seats replaced)")
print(f"   samples with an unreachable seat: {len(lost)}; seat counts seen (validator, storage): {seatsets}")
print(f"   blocks continued past the end of the window: {chain_to_end}")
print(f"   longest gap between monitoring samples: {max(cover):.0f} s" if cover else "   no monitoring samples")
print()

# ---- other rules, for context ----
print("Other monitoring rules in the window (samples failed / warned)")
fc, wc = collections.Counter(), collections.Counter()
for r in mon:
    fc.update(r["fail"])
    wc.update(r["warn"])
for k in sorted(set(fc) | set(wc)):
    print(f"   {k}: {fc[k]} / {wc[k]}")
ep, prev = [], False
for r in mon:
    cur = "F18b" in r["fail"]
    if cur and not prev:
        ep.append([r["t"], r["t"]])
    if cur:
        ep[-1][1] = r["t"]
    prev = cur
print(f"   F18b episodes (consecutive failing samples): {len(ep)}" + "".join(f"\n      {iso(a)} to {iso(b)}" for a, b in ep))
print()

verdict = "INCOMPLETE" if incomplete else "PASSED" if c1 and c2 and c3 and c4 else "FAILED"
print(f"Criteria met: 1 {c1}, 2 {c2}, 3 {c3}, 4 {c4}")
print(f"Verdict: {verdict}")
