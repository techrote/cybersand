#!/usr/bin/env python3
"""Symbolize an engine_bench --profile sample file (WSL; needs binutils addr2line).

Usage: symbolize_profile.py <engine_bench_gxx> <samples.txt> [top] [--callers <function substring>]
With --callers, also lists the frame-pointer caller of samples whose innermost
or outermost function contains the substring.
Prints the share of CPU samples by innermost (inlined) function, by outermost
non-inlined function, and by thread (the owner thread is the one with the lowest
TID, normally the main thread).
"""
import collections, subprocess, sys

exe, path = sys.argv[1], sys.argv[2]
top = int(sys.argv[3]) if len(sys.argv) > 3 and not sys.argv[3].startswith("--") else 25
callers_of = sys.argv[sys.argv.index("--callers") + 1] if "--callers" in sys.argv else None
samples = []
caller_pc = []
for line in open(path):
    parts = line.split()
    samples.append((int(parts[0]), int(parts[1], 16)))
    caller_pc.append(int(parts[2], 16) if len(parts) > 2 else 0)
unique = sorted({pc for _, pc in samples} | ({c for c in caller_pc if c} if callers_of else set()))
proc = subprocess.run(["addr2line", "-f", "-C", "-i", "-e", exe] + [hex(pc) for pc in unique],
                      capture_output=True, text=True)
# addr2line -i prints 2 lines per frame, a variable number of frames per address;
# re-run per address in batches is slow, so delimit with a sentinel address.
inner, outer, where = {}, {}, {}
batch = 500
for start in range(0, len(unique), batch):
    chunk = unique[start:start + batch]
    args = []
    for pc in chunk:
        args += [hex(pc), "0x0"]
    out = subprocess.run(["addr2line", "-f", "-C", "-i", "-e", exe] + args, capture_output=True, text=True).stdout.splitlines()
    i = 0
    for pc in chunk:
        frames = []
        while i < len(out) and not (out[i] == "??" and i + 1 < len(out) and out[i + 1].startswith("??:0")):
            frames.append(out[i].split("(")[0][:110] if not out[i].startswith("/") else out[i])
            i += 1
        i += 2  # sentinel
        names = frames[0::2]
        inner[pc] = names[0] if names else "??"
        outer[pc] = names[-1] if names else "??"
        # Deepest frame located in an engine source file (inlined helpers skipped).
        locs = [f.split("/")[-1].split(" ")[0] for f in frames[1::2]]
        where[pc] = next((l for l in locs if l.startswith("world")), locs[0] if locs else "??")
n = len(samples)
threads = collections.Counter(t for t, _ in samples)
owner = min(threads) if threads else 0
print(f"samples {n}, threads {len(threads)}, owner tid {owner} share {threads[owner] / max(n, 1):.1%}")
for label, table in (("innermost", inner), ("outermost", outer)):
    count = collections.Counter(table.get(pc, "??") for _, pc in samples)
    print(f"\n-- by {label} function")
    for name, c in count.most_common(top):
        print(f"{c / n:6.1%}  {name}")
line_count = collections.Counter(where.get(pc, "??") for _, pc in samples)
print("\n-- by engine source line (deepest world* frame)")
for name, c in line_count.most_common(top):
    print(f"{c / n:6.1%}  {name}")
owner_count = collections.Counter(outer.get(pc, "??") for t, pc in samples if t == owner)
print("\n-- owner-thread outermost")
for name, c in owner_count.most_common(12):
    print(f"{c / n:6.1%}  {name}")
if callers_of:
    picked = collections.Counter()
    for (t, pc), c in zip(samples, caller_pc):
        if callers_of in inner.get(pc, "") or callers_of in outer.get(pc, ""):
            picked[(outer.get(c, "??") if c else "<no frame>") + "  @" + where.get(c, "??")] += 1
    total = sum(picked.values())
    print(f"\n-- callers of '{callers_of}' ({total} samples)")
    for name, k in picked.most_common(top):
        print(f"{k / max(total, 1):6.1%}  {name}")
