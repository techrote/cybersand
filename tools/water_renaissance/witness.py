#!/usr/bin/env python3
"""Does Water still feel the way it did?  Runs, compares and shows wave_witness.

  witness.py run DIR [--bin B] [--starts 0-9] [--scenes a,b] [--law "ws.fall=1"] [--frames N]
  witness.py pack DIR REF.json --held DIR2     the reference: values, spread, tolerances, hashes
  witness.py exact REF CAND                    every cell of every tick must match
  witness.py character REF CAND [--groups glug,fall,surface]   bounded: inside the reference's own spread
  witness.py controls DIR                      sealed, blocked and level scenes must do nothing
  witness.py sheet OUT.png DIR:SCENE@T,T,..  ...  [--crop x,y,w,h] [--scale N] [--cols N]
  witness.py clip OUT.mp4 DIR:SCENE [DIR:SCENE ...] [--crop ..] [--scale N] [--fps N]

REF and CAND are run directories; REF may also be a packed .json. Exit 0 pass,
1 fail, 2 unusable input. Needs only the standard library, except that sheet
uses Pillow and clip uses ffmpeg.

HOW THE CHARACTER TOLERANCE IS MADE. The reference law runs from ten starts that
a player could not tell apart: one cell of Water more or less, everything one
cell to the side, the gate a tick later. Whatever changes between those runs is
chance, not character. A measure may move as far as the ten runs did, plus half
their range again on either side, and never less than the smallest step the
measure can show (one tick, one cell, one part in 255). Distributions are held
to the same rule through the largest gap between their cumulative shares. No
number here was chosen by eye. A candidate is judged by the median of its runs.

HOW MANY MAY STRAY. Six further starts of the same law, held back while the
tolerances were made, show how often the reference itself falls outside and how
far (pack --held). A candidate fails when more checks stray than that rate
explains in 99 of 100 cases, or when one strays half as far again as the worst
held-back run did.
"""
import argparse, csv, hashlib, itertools, json, os, re, statistics, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

QUIET = ("neckshut", "neckblock", "gateshut", "still")
UNEVEN_STARTS = (1, 2, 6, 7, 9, 12, 13, 15, 16)  # a cell more or less: a level pool has to move to take it in
UNIT = 1 / 255


def parse_starts(text):
    out = []
    for part in text.split(","):
        a, _, b = part.partition("-")
        out += range(int(a), int(b or a) + 1)
    return out


# ---------------------------------------------------------------- reading runs

class Run:
    """One CSV: columns by name, numbers as floats, hashes as text."""

    def __init__(self, path):
        with open(path, newline="") as f:
            rows = list(csv.reader(f))
        head = rows[0] if rows else []
        if len(rows) < 3 or len(rows[-1]) != len(head):
            raise ValueError(f"{path} is unfinished")
        self.col = {n: [r[i] for r in rows[1:]] for i, n in enumerate(head)}
        for n in head:
            if n not in ("cells", "phys"):
                self.col[n] = [float(v) for v in self.col[n]]
        opened = self.col["open"]
        self.open = opened.index(1.0) - 1 if 1.0 in opened else len(opened) - 1
        self.hist = {}
        dist = Path(str(path)[:-4] + ".dist")
        if dist.exists():
            with open(dist, newline="") as f:
                for r in csv.DictReader(f):
                    self.hist.setdefault(r["measure"], []).append((float(r["from"]), float(r["count"])))

    def __getitem__(self, name):
        return self.col[name]

    def after(self, name):
        return self.col[name][self.open + 1:]


def runs_in(directory):
    found = {}
    for p in sorted(Path(directory).glob("*.p*.csv")):
        m = re.fullmatch(r"(\w+)\.p(\d+)\.csv", p.name)
        if m:
            found.setdefault(m[1], {})[int(m[2])] = p
    return found


# ------------------------------------------------------------------- measures

def pct(v, p):
    s = sorted(v)
    return s[min(len(s) - 1, int(p * len(s)))] if s else 0.0


def mean(v):
    return sum(v) / len(v) if v else 0.0


def smooth(v, half):
    total, out, n = [0.0], [], len(v)
    for x in v:
        total.append(total[-1] + x)
    for i in range(n):
        a, b = max(0, i - half), min(n, i + half + 1)
        out.append((total[b] - total[a]) / (b - a))
    return out


# name: (group, smallest step it can show, what it says)
MEANING = {
    "half_tick": ("drain", 1, "ticks from opening until half of the vessel's Water has left"),
    "drain90_tick": ("drain", 1, "ticks from opening until nine tenths of it has left"),
    "left_end": ("drain", UNIT, "cells of Water still in the vessel when the run ends"),
    "flow_p50": ("drain", UNIT, "median outlet throughput, cells per tick, until nine tenths has left"),
    "flow_p95": ("drain", UNIT, "its 95th percentile: the strong gulps"),
    "flow_jitter": ("drain", UNIT, "RMS change of throughput from one tick to the next, cells"),
    "pulse_rate": ("glug", 0.1, "pulses per 100 ticks: rises of the flow from under 0.9 to over 1.1 of its 41-tick mean"),
    "pulse_duty": ("glug", 0.002, "share of flowing ticks that are above that mean"),
    "pulse_trough": ("glug", 0.004, "flow in the weakest tenth of ticks over its local mean: 0 is a true pause"),
    "pulse_crest": ("glug", 0.004, "flow in the strongest tenth of ticks over its local mean"),
    "pause_share": ("glug", 0.002, "share of ticks between first and last flow with under a tenth of the median flow"),
    "pause_longest": ("glug", 1, "longest such pause in ticks"),
    "beads": ("glug", 0.01, "mean number of dense packets in the air at once"),
    "bead_share": ("glug", 0.0001, "mean share of the airborne Water that is in dense packets"),
    "packets": ("glug", 0.01, "mean number of separate packets in the stream at once"),
    "blobs": ("fall", 0.01, "mean number of detached pieces in the air: shower density"),
    "blobs_big": ("fall", 0.01, "mean number of those with 8 cells or more"),
    "blob_max_p95": ("fall", 1, "cells in the largest piece, 95th percentile of ticks"),
    "air": ("fall", UNIT, "mean cells of Water in the air"),
    "wet_rows": ("fall", 0.003, "mean share of open-air rows that hold Water: 1 is an unbroken fall"),
    "width": ("fall", UNIT, "mean wet cells across a wet row"),
    "curtain_run": ("fall", 0.01, "mean longest unbroken vertical run of three-eighths-full cells in the air"),
    "reach_p50": ("fall", 1, "median distance within which 99% of the airborne Water lies"),
    "reach_p95": ("fall", 1, "its 95th percentile: the widest throw"),
    "rough": ("surface", 0.0001, "mean surface roughness: RMS of the surface minus its 9-column mean, cells"),
    "rough_p95": ("surface", 0.0001, "its 95th percentile"),
    "teeth": ("surface", 0.001, "mean surface teeth per 100 columns"),
    "stalk_p95": ("surface", 0.01, "tallest thin column over its surroundings, 95th percentile of ticks, cells"),
    "cuts": ("surface", 0.01, "mean number of nearly empty cells inside full Water"),
    "seam": ("surface", 0.01, "mean number of cells under nine tenths full, three rows or more down"),
    "ripple_up": ("surface", 0.002, "share of ripples that travel away from the outlet"),
    "ripple_speed": ("surface", 0.1, "median ripple speed, columns per tick"),
    "crest": ("wave", UNIT, "highest rise at the far probe, cells"),
    "crest_tick": ("wave", 1, "tick at which half of that rise arrives"),
    "return": ("wave", UNIT, "highest rise when the wave comes back to the near probe, cells"),
    "return_tick": ("wave", 1, "tick of that return"),
    "superpose": ("wave", UNIT, "RMS difference at mid-tank between two waves together and the sum of each alone, cells"),
    "uneven_end": ("rest", UNIT, "highest minus lowest surface column over the last 200 ticks, cells"),
    "level_tick": ("rest", 1, "tick after which the surface stays level within one cell, where it gets there"),
    "moving_end": ("rest", 1, "median cells still changing per tick at the end"),
    "difference_end": ("rest", UNIT, "height difference between two joined vessels at the end, cells"),
    "over_p95": ("pressure", UNIT, "Water squeezed in above full cells, 95th percentile of ticks, cells"),
    "over_cell": ("pressure", 1, "units in the fullest cell, 95th percentile of ticks"),
    "sunk": ("pressure", 0.01, "mean number of parcels held inside standing Water"),
    "caught": ("pressure", 0.01, "mean number of parcels held inside a body"),
}
for _t in (50, 100, 200, 400, 800):
    MEANING[f"bore_{_t}"] = ("front", 1, f"columns the 4-cell-deep front has run {_t} ticks after opening")
for _k in range(4):
    MEANING[f"height{_k}_mean"] = ("level", UNIT, f"mean Water height at probe {_k}, cells")
    MEANING[f"height{_k}_end"] = ("level", UNIT, f"mean Water height at probe {_k} over the last 100 ticks, cells")
HISTS = {
    "packet_rows": ("glug", "length in rows of whole packets in the stream"),
    "blob_gap": ("glug", "dry rows between a detached piece and the next one under it"),
    "blob_cells": ("glug", "cells in a detached piece"),
    "blob_aspect": ("glug", "height over width of a detached piece"),
    "bead_gap": ("glug", "rows between a dense packet and the next one under it"),
    "bead_cells": ("glug", "cells in a dense packet"),
    "bead_aspect": ("glug", "height over width of a dense packet"),
    "spray": ("fall", "airborne Water by distance from the outlet"),
    "ripple": ("surface", "ripple speed, positive towards the outlet"),
}

NECKS = ("glug3", "glug5", "glug9", "glug16", "glug5seal", "glug5long", "funnel", "lowhead", "baffle", "slot", "chain", "shutter", "plug", "adv2")
TANKS = {"tank": ("p2", "p0"), "crossleft": ("p2", "p0"), "crossright": ("p0", "p2"), "splash": ("p2", "p0"), "plunge": ("p2", "p0")}


def measures(scene, r):
    """The numbers one run is judged by."""
    m = {}
    n = len(r["tick"])
    source = r["source"]
    start = source[r.open]
    if scene in NECKS or scene in ("ledge", "ledge12", "pools", "dam", "silly", "sheet"):
        t = r.open
        half = next((i for i in range(t, n) if source[i] <= start / 2), n - 1) - t
        ninety = next((i for i in range(t, n) if source[i] <= start / 10), n - 1) - t
        flow = r["out"][t + 1:t + ninety + 1]
        m.update(half_tick=half, drain90_tick=ninety, left_end=source[-1], flow_p50=pct(flow, .5), flow_p95=pct(flow, .95))
        m["flow_jitter"] = mean([(a - b) ** 2 for a, b in zip(flow[31:], flow[30:-1])]) ** .5
    if scene in NECKS:
        # The six rows under the outlet hold what passes it in one tick.
        x = r["gate_mass"][r.open + 1:]
        flowing = [v for v in x if v > 0.25]
        if flowing:
            level = statistics.median(flowing) / 10
            first = next(i for i, v in enumerate(x) if v > 0.25)
            passed, goal, last = 0.0, sum(x) * .98, len(x) - 1
            for i, v in enumerate(x):
                passed += v
                if passed >= goal:
                    last = i
                    break
            x = x[first:last + 1]
            local = smooth(x, 20)
            ratio = [a / b for a, b in zip(x, local) if b >= 0.25][10:]
            high, pulses = True, 0
            for v in ratio:
                if high and v < .9:
                    high = False
                elif not high and v > 1.1:
                    high, pulses = True, pulses + 1
            longest = run = 0
            for v in x:
                run = run + 1 if v < level else 0
                longest = max(longest, run)
            m.update(pulse_rate=100 * pulses / max(1, len(ratio)), pulse_duty=mean([v > 1 for v in ratio]), pulse_trough=pct(ratio, .1),
                     pulse_crest=pct(ratio, .9), pause_share=mean([v < level for v in x]), pause_longest=longest)
        m.update(packets=mean(r.after("packets")), beads=mean(r.after("beads")), bead_share=mean(r.after("bead_share")))
    if any(r["air"]) and scene not in ("splash", "plunge"):
        m.update(blobs=mean(r.after("blobs")), blobs_big=mean(r.after("blobs_big")), blob_max_p95=pct(r.after("blob_max"), .95), air=mean(r.after("air")),
                 wet_rows=mean(r.after("wet_rows")), width=mean(r.after("width")), curtain_run=mean(r.after("curtain_run")),
                 reach_p50=pct(r.after("reach"), .5), reach_p95=pct(r.after("reach"), .95))
    m.update(rough=mean(r.after("rough")), rough_p95=pct(r.after("rough"), .95), teeth=mean(r.after("teeth")), stalk_p95=pct(r.after("stalk"), .95),
             cuts=mean(r.after("cut_cells")), seam=mean(r.after("seam")), over_p95=pct(r.after("over"), .95), over_cell=pct(r.after("over_max"), .95),
             sunk=mean(r.after("sunk")), caught=mean(r.after("caught")))
    ripple = r.hist.get("ripple", [])
    total = sum(c for _, c in ripple)
    if total >= 50:
        m["ripple_up"] = sum(c for v, c in ripple if v < -.1) / total
        speeds = sorted((abs(v + .05), c) for v, c in ripple if v > -2)
        run = 0
        for v, c in speeds:
            run += c
            if run >= total / 2:
                m["ripple_speed"] = v
                break
    if scene in TANKS:
        far, near = (r[k] for k in TANKS[scene])
        base = far[0]
        crest = max(far) - base
        arrive = next(i for i, v in enumerate(far) if v - base >= crest / 2)
        peak = far.index(max(far))
        rest = near[peak:]
        final = mean(near[-200:]) if scene in ("splash", "plunge") else mean(near[peak:])
        m.update(crest=crest, crest_tick=arrive)
        if not scene.startswith("cross"):  # the long tank ends before its waves come back
            m.update({"return": max(rest) - final, "return_tick": peak + rest.index(max(rest))})
    if scene in ("tank", "cross", "vessels", "hull", "plunge", "splash", "puddle", "wedge", "sheet"):
        u = r["uneven"]
        m["uneven_end"] = max(u[-200:])
        last = max((i for i, v in enumerate(u) if v > 1), default=-1)
        if last + 1 < n:
            m["level_tick"] = last + 1
        m["moving_end"] = statistics.median(r["moved"][-200:])
    if scene == "vessels":
        m["difference_end"] = mean(r["p0"][-50:]) - mean(r["p1"][-50:])
    if scene in ("dam", "wedge"):
        for t in (50, 100, 200, 400, 800):
            if r.open + t < n:
                m[f"bore_{t}"] = r["bore"][r.open + t]
    for k in range(4):
        p = r[f"p{k}"]
        if any(p):
            m[f"height{k}_mean"] = mean(p[r.open + 1:])
            m[f"height{k}_end"] = mean(p[-100:])
    return m


def superpose(both, left, right):
    """Two waves crossing: how far mid-tank is from the sum of each wave alone."""
    calm = min(both["p1"][0], left["p1"][0], right["p1"][0])
    d = [(b - calm) - (l - calm) - (g - calm) for b, l, g in zip(both["p1"], left["p1"], right["p1"])]
    return mean([v * v for v in d]) ** .5


def share(hist, least=200):
    """Cumulative shares of a histogram, or None when it holds too little to compare."""
    total = sum(c for _, c in hist)
    if total < least:
        return None
    out, run = [], 0.0
    for _, c in hist:
        run += c / total
        out.append(run)
    return out


def gap(a, b):
    return max(abs(x - y) for x, y in zip(a, b))


# ------------------------------------------------------------------- the pack

def load_set(directory, scenes=None):
    data = {}
    found = runs_in(directory)
    if not found:
        raise ValueError(f"no runs in {directory}")
    for scene, starts in found.items():
        if scenes and scene not in scenes:
            continue
        data[scene] = {k: Run(p) for k, p in starts.items()}
    return data


def table(data):
    """{scene: {start: measures}} with the two-wave comparison added where all three runs exist."""
    out = {s: {k: measures(s, r) for k, r in runs.items()} for s, runs in data.items() if s not in QUIET}
    if all(s in data for s in ("cross", "crossleft", "crossright")):
        for k in data["cross"]:
            if k in data["crossleft"] and k in data["crossright"]:
                out["cross"][k]["superpose"] = superpose(data["cross"][k], data["crossleft"][k], data["crossright"][k])
    return out


def chain(run):
    return hashlib.sha256("".join(run["cells"]).encode()).hexdigest()[:24]


def pack(directory):
    data = load_set(directory)
    values = table(data)
    ref = {"what": "wave_witness reference", "scenes": {}}
    for scene, runs in sorted(data.items()):
        first = runs[min(runs)]
        ticks = len(first["tick"]) - 1
        e = {"ticks": ticks, "starts": sorted(runs), "water": int(first["total"][0]),
             "chain": {str(k): chain(r) for k, r in runs.items()},
             "phys_end": {str(k): next(h for h in reversed(r["phys"]) if int(h, 16)) for k, r in runs.items()},
             "check": {str(t): [first["cells"][t], first["phys"][t]] for t in range(0, ticks + 1, 100)}}
        if scene in values:
            names = sorted({n for v in values[scene].values() for n in v}, key=list(MEANING).index)
            # Only what every start shows is a trait of the law; the rest came and went by chance.
            e["measures"] = {n: [float("%.6g" % v[n]) for v in values[scene].values()] for n in names if all(n in v for v in values[scene].values())}
            e["hist"] = {}
            for h in HISTS:
                shares = {k: share(r.hist.get(h, []), 400) for k, r in runs.items()}
                if len(shares) < 3 or not all(shares.values()):
                    continue
                middle = [mean([s[i] for s in shares.values()]) for i in range(len(next(iter(shares.values()))))]
                away = [gap(s, middle) for s in shares.values()]
                e["hist"][h] = {"from": [v for v, _ in first.hist[h]], "share": [round(v, 5) for v in middle], "away": [round(v, 5) for v in away]}
        ref["scenes"][scene] = e
    return ref


def reference(path):
    if str(path).endswith(".json"):
        with open(path) as f:
            return json.load(f)
    return pack(path)


def band(values, step):
    """The tolerance: the reference's own range, half of it again on both sides, at least one step."""
    low, high = min(values), max(values)
    more = max((high - low) / 2, step)
    return low - more, high + more


def compare(ref, cand):
    """Every check as (scene, group, name, reference median, low, high, candidate, distance); distance 1 is the edge of the tolerance."""
    values = table(cand)
    out = []
    for scene in sorted(cand):
        e = ref["scenes"].get(scene)
        if e is None or "measures" not in e:
            continue
        for name, was in e["measures"].items():
            now = [v.get(name, 0.0) if name.startswith("height") else v[name] for v in values[scene].values() if name in v or name.startswith("height")]
            group, step, _ = MEANING[name]
            low, high = band(was, step)
            if not now:
                out.append((scene, group, name, statistics.median(was), low, high, float("nan"), float("inf")))
                continue
            x, mid = statistics.median(now), (low + high) / 2
            out.append((scene, group, name, statistics.median(was), low, high, x, abs(x - mid) / ((high - low) / 2)))
        for h, was in e["hist"].items():
            shares = [s for s in (share(r.hist.get(h, [])) for r in cand[scene].values()) if s]
            edge = max(was["away"]) + max((max(was["away"]) - min(was["away"])) / 2, 0.002)
            if not shares:
                out.append((scene, HISTS[h][0], h + "*", 0.0, 0.0, edge, float("nan"), float("inf")))
                continue
            middle = [mean([s[i] for s in shares]) for i in range(len(shares[0]))]
            d = gap(middle, was["share"])
            out.append((scene, HISTS[h][0], h + "*", 0.0, 0.0, edge, d, d / edge))
    return out


def calibrate(ref, held):
    """How often, and how far, the reference law itself strays: for one run, for the median of three and of six."""
    out = {}
    starts = sorted({k for runs in held.values() for k in runs})
    for size in (1, 3, 6):
        strayed = total = 0
        worst = 1.0
        for group in itertools.combinations(starts, size):
            checks = compare(ref, {s: {k: runs[k] for k in group if k in runs} for s, runs in held.items() if any(k in runs for k in group)})
            total += len(checks)
            strayed += sum(not c[7] <= 1 for c in checks)
            worst = max([worst] + [c[7] for c in checks if c[7] < float("inf")])
        out[str(size)] = {"rate": round(max(strayed, 1) / total, 6), "worst": round(worst, 3), "checks": total}
    return out


def allowance(checks, rate):
    """The most checks that stray by chance in 99 of 100 cases."""
    p = (1 - rate) ** checks
    total, k = p, 0
    while total < 0.99 and k < checks:
        p *= (checks - k) / (k + 1) * rate / (1 - rate)
        k += 1
        total += p
    return k


def control_failures(data):
    bad = []
    for scene in QUIET:
        for k, r in data.get(scene, {}).items():
            for name in ("out", "air", "blobs") + (() if k in UNEVEN_STARTS else ("moved", "parcels")):
                worst = max(abs(v) for v in r[name])
                if worst > 0:
                    bad.append(f"{scene} start {k}: {name} reached {worst:g}, must stay 0")
    for scene, runs in data.items():
        for k, r in runs.items():
            if len(set(r["total"])) != 1:
                bad.append(f"{scene} start {k}: the Water total changed")
    return bad


# ------------------------------------------------------------------- commands

def cmd_run(a):
    out = Path(a.dir)
    out.mkdir(parents=True, exist_ok=True)
    names = a.scenes.split(",") if a.scenes else subprocess.run([a.bin, "list"], capture_output=True, text=True, check=True).stdout.split()
    share = Path(a.share).expanduser() if a.share else None
    prefix = [str(share)] if share and share.exists() else []  # taken per run, so that timing runs can step in

    def one(job):
        scene, k = job
        base = out / f"{scene}.p{k}"
        cmd = prefix + [a.bin, scene, f"perturb={k}", f"csv={base}.part", f"dist={base}.dist"] + a.law.split()
        if a.frames:
            cmd += [f"frames={base}", f"frameevery={a.frames}", f"spacetime={base}.st.ppm"]
        r = subprocess.run(cmd, capture_output=True, text=True)
        if r.returncode == 0:
            os.replace(f"{base}.part", f"{base}.csv")  # an interrupted run leaves no .csv behind
        return None if r.returncode == 0 else f"{scene} start {k}: {r.stderr.strip()}"

    with ThreadPoolExecutor(a.jobs) as pool:
        bad = [e for e in pool.map(one, [(s, k) for s in names for k in parse_starts(a.starts)]) if e]
    print("\n".join(bad) if bad else f"{len(names)} scenes in {out}")
    return 1 if bad else 0


def cmd_pack(a):
    ref = pack(a.dir)
    ref["law"] = a.law
    if a.held:
        ref["strays"] = calibrate(ref, load_set(a.held))
        print("strays:", ref["strays"])
    with open(a.out, "w", newline="\n") as f:
        json.dump(ref, f, separators=(",", ":"))
        f.write("\n")
    print(f"{a.out}: {len(ref['scenes'])} scenes, {os.path.getsize(a.out)} bytes")
    return 0


def cmd_exact(a):
    ref, cand = (None if a.ref.endswith(".json") else load_set(a.ref)), load_set(a.cand)
    packed = reference(a.ref) if ref is None else None
    same = differ = 0
    for scene, runs in cand.items():
        for k, r in sorted(runs.items()):
            if ref is not None:
                other = ref.get(scene, {}).get(k)
                if other is None:
                    continue
                at = next((f"from tick {t}" for t, (x, y) in enumerate(zip(other["cells"], r["cells"])) if x != y), None)
                if at is None and len(other["cells"]) != len(r["cells"]):
                    at = "in length"
                hidden = next((f"from tick {t}" for t, (x, y) in enumerate(zip(other["phys"], r["phys"])) if x != y), None)
            else:
                e = packed["scenes"].get(scene)
                if e is None or str(k) not in e["chain"]:
                    continue
                at = None if chain(r) == e["chain"][str(k)] else "somewhere in the run"
                if at and k == e["starts"][0]:
                    at = next((f"before tick {t}" for t, (c, _) in e["check"].items() if int(t) >= len(r["cells"]) or r["cells"][int(t)] != c), "after the last checkpoint")
                end = next((h for h in reversed(r["phys"]) if int(h, 16)), "")
                hidden = None if end == e["phys_end"][str(k)] else "at the end"
            if at is None and hidden is None:
                same += 1
                continue
            differ += 1
            print(f"DIFFERS  {scene} start {k}: " + (f"cells or parcels, {at}" if at is not None else f"cells equal, World hash differs {hidden}"))
    bad = control_failures(cand)
    if bad:
        print("\n".join(bad))
    print(f"EXACT {'FAIL' if differ or bad or not same else 'PASS'}: {same} runs identical, {differ} differ")
    return 1 if differ or bad or not same else 0


def cmd_character(a):
    ref, cand = reference(a.ref), load_set(a.cand)
    checks = compare(ref, cand)
    if a.groups:
        checks = [c for c in checks if c[1] in a.groups.split(",")]
    if not checks:
        raise ValueError("the two sets share no checks")
    bad = control_failures(cand)
    fails = [c for c in checks if not c[7] <= 1]
    size = min(len(runs) for s, runs in cand.items() if s not in QUIET)
    known = ref.get("strays") or {"1": {"rate": 0.0, "worst": 1.0}}
    chance = known[max((k for k in known if int(k) <= size), key=int)]
    may, far = allowance(len(checks), chance["rate"]), 1.5 * chance["worst"]
    lost = [c for c in fails if not c[7] <= far]
    shown = checks if a.all else sorted(fails, key=lambda c: -c[7])
    if shown:
        print(f"{'scene':<10} {'group':<8} {'measure':<15} {'was':>10} {'allowed':>23} {'now':>10} {'x edge':>7}")
    for s, g, n, was, low, high, now, d in shown[:None if a.all else a.top]:
        print(f"{s:<10} {g:<8} {n:<15} {was:>10.4g} {low:>11.4g} ..{high:>10.4g} {'gone' if now != now else format(now, '.4g'):>10} {d:>7.2f}{'' if d <= 1 else ' out' if d <= far else ' FAR'}")
    if not a.all and len(shown) > a.top:
        print(f"... and {len(shown) - a.top} more")
    if bad:
        print("\n".join(bad))
    print("group     inside  outside  median distance (1 = edge)")
    for g in dict.fromkeys(c[1] for c in checks):
        ds = [c[7] for c in checks if c[1] == g]
        print(f"{g:<9} {sum(d <= 1 for d in ds):>6} {sum(not d <= 1 for d in ds):>8}  {statistics.median(ds):.2f}")
    failed = bool(bad or lost or len(fails) > may)
    print(f"{size} runs a scene: up to {may} checks may stray, none beyond {far:.2f}")
    print(f"CHARACTER {'FAIL' if failed else 'PASS'}: {len(checks) - len(fails)} of {len(checks)} checks inside the reference's own spread, {len(fails)} outside, {len(lost)} far outside")
    return 1 if failed else 0


def cmd_controls(a):
    data = load_set(a.dir)
    bad = control_failures(data)
    print("\n".join(bad) or f"controls PASS: {', '.join(s for s in QUIET if s in data)}")
    return 1 if bad else 0


def frame_of(where, scene, k, tick):
    return Path(where) / f"{scene}.p{k}-t{tick:05d}.ppm"


def split_source(text):
    m = re.fullmatch(r"(.+):([\w-]+?)(?:\.p(\d+))?(?:@([\d,]+))?", text)
    if not m:
        sys.exit(f"expected DIR:SCENE@T,T not {text}")
    return m[1], m[2], int(m[3] or 0), [int(t) for t in (m[4] or "").split(",") if t]


def cmd_sheet(a):
    try:
        from PIL import Image, ImageDraw
    except ImportError:
        sys.exit("sheet needs Pillow")
    crop = [int(v) for v in a.crop.split(",")] if a.crop else None
    tiles = []
    for src in a.sources:
        where, scene, k, ticks = split_source(src)
        for t in ticks:
            im = Image.open(frame_of(where, scene, k, t)).convert("RGB")
            if crop:
                im = im.crop((crop[0], crop[1], crop[0] + crop[2], crop[1] + crop[3]))
            im = im.resize((round(im.width * a.scale), round(im.height * a.scale)), Image.NEAREST if a.scale >= 1 else Image.BOX)
            ImageDraw.Draw(im).text((4, 2), f"{Path(where).name} {scene} t{t}", fill=(255, 240, 130))
            tiles.append(im)
    cols = a.cols or len(split_source(a.sources[0])[3])
    w, h = max(i.width for i in tiles) + 2, max(i.height for i in tiles) + 2
    sheet = Image.new("RGB", (w * cols, h * ((len(tiles) + cols - 1) // cols)), (64, 64, 64))
    for n, im in enumerate(tiles):
        sheet.paste(im, (n % cols * w, n // cols * h))
    sheet.save(a.out, optimize=True)
    print(f"{a.out} {sheet.size[0]}x{sheet.size[1]} {os.path.getsize(a.out)} bytes")
    return 0


def cmd_clip(a):
    """Side by side, one picture per saved frame, whatever the number of ticks between them."""
    with tempfile.TemporaryDirectory() as temp:
        inputs, filters = [], []
        for n, src in enumerate(a.sources):
            where, scene, k, _ = split_source(src)
            files = sorted(Path(where).glob(f"{scene}.p{k}-t*.ppm"))
            if len(files) < 2:
                raise ValueError(f"no frames for {src}")
            names = Path(temp) / f"{n}.txt"
            names.write_text("".join(f"file '{f.as_posix()}'\nduration {1 / a.fps:.6f}\n" for f in files), encoding="utf-8")
            inputs += ["-f", "concat", "-safe", "0", "-i", str(names)]
            cut = "crop={2}:{3}:{0}:{1},".format(*a.crop.split(",")) if a.crop else ""
            filters.append(f"[{n}]{cut}scale=iw*{a.scale}:-2:flags=neighbor,pad=iw+4:ih:0:0:gray[v{n}]")
        names = "".join(f"[v{n}]" for n in range(len(filters)))
        joined = ";".join(filters) + f";{names}" + (f"hstack={len(filters)}" if len(filters) > 1 else "null") + ",pad=ceil(iw/2)*2:ceil(ih/2)*2[o]"
        return subprocess.run(["ffmpeg", "-y", "-loglevel", "error", *inputs, "-filter_complex", joined, "-map", "[o]", "-r", str(a.fps),
                               "-c:v", "libx264", "-crf", str(a.crf), "-pix_fmt", "yuv420p", a.out]).returncode


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = p.add_subparsers(dest="cmd", required=True)
    c = sub.add_parser("run"); c.add_argument("dir"); c.add_argument("--bin", default="build/wave_witness"); c.add_argument("--starts", default="0-4")
    c.add_argument("--scenes", default=""); c.add_argument("--law", default=""); c.add_argument("--jobs", type=int, default=3)
    c.add_argument("--frames", type=int, default=0); c.add_argument("--share", default="~/wf2/share", help="wrapper that yields the machine to timing runs, used when it exists"); c.set_defaults(f=cmd_run)
    c = sub.add_parser("pack"); c.add_argument("dir"); c.add_argument("out"); c.add_argument("--law", default="game"); c.add_argument("--held", default=""); c.set_defaults(f=cmd_pack)
    c = sub.add_parser("exact"); c.add_argument("ref"); c.add_argument("cand"); c.set_defaults(f=cmd_exact)
    c = sub.add_parser("character"); c.add_argument("ref"); c.add_argument("cand"); c.add_argument("--all", action="store_true"); c.add_argument("--groups", default="", help="judge only these, for a change that is meant to alter the others"); c.add_argument("--top", type=int, default=40); c.set_defaults(f=cmd_character)
    c = sub.add_parser("controls"); c.add_argument("dir"); c.set_defaults(f=cmd_controls)
    for name, f in (("sheet", cmd_sheet), ("clip", cmd_clip)):
        c = sub.add_parser(name); c.add_argument("out"); c.add_argument("sources", nargs="+"); c.add_argument("--crop", default=""); c.set_defaults(f=f)
        c.add_argument("--scale", type=float if name == "sheet" else int, default=1)
        if name == "sheet": c.add_argument("--cols", type=int, default=0)
        else: c.add_argument("--fps", type=int, default=30); c.add_argument("--crf", type=int, default=20)
    a = p.parse_args()
    try:
        return a.f(a)
    except (ValueError, OSError) as error:
        print(f"error: {error}", file=sys.stderr)
        return 2


if __name__ == "__main__":
    sys.exit(main())
