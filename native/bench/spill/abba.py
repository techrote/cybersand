#!/usr/bin/env python3
"""ABBA-ordered same-host tick-cost comparison of two pf_renaissance_bench builds.

  python native/bench/spill/abba.py A_BENCH B_BENCH REPS -- "scene args ; scene args ..."

Scenes are separated by " ; "; "argsA||argsB" gives each build its own arguments.
Canvas scenes read DATA (default native/bench/data/pf_renaissance). Reports the
median of the per-run mean/p95/p99/prep/kernel ms and whether both builds
produced identical hash streams (exact=YES).
"""
import os
import re
import statistics
import subprocess
import sys

a, b, reps = sys.argv[1], sys.argv[2], int(sys.argv[3])
scenes = ' '.join(sys.argv[sys.argv.index('--') + 1:]).split(' ; ')
data = os.environ.get('DATA', 'native/bench/data/pf_renaissance')
flags = {'creationflags': 0x00000080} if os.name == 'nt' else {}  # high priority on Windows


def run(exe, args):
    out = subprocess.run([exe] + args.split() + ['data=' + data], capture_output=True, text=True, timeout=3600, **flags)
    m = re.search(r'RESULT .*', out.stdout)
    if not m:
        raise SystemExit(f'FAIL {exe} {args}\n{out.stdout}\n{out.stderr}')
    return dict(x.split('=', 1) for x in m.group(0).split()[1:] if '=' in x)


for sc in scenes:
    res = {'A': [], 'B': []}
    order = []
    for r in range(reps):
        order += ['A', 'B', 'B', 'A'] if r % 2 == 0 else ['B', 'A', 'A', 'B']
    sa, sb = sc.split('||') if '||' in sc else (sc, sc)
    for o in order:
        res[o].append(run(a if o == 'A' else b, sa if o == 'A' else sb))
    streams = {k: {x['stream'] for x in res[k]} for k in res}
    same = streams['A'] == streams['B'] and len(streams['A']) == 1
    line = f"{sc[:90]:90s}"
    for key in ['mean_ms', 'p95_ms', 'p99_ms', 'prep_ms', 'kernel_ms']:
        av = statistics.median(float(x[key]) for x in res['A'])
        bv = statistics.median(float(x[key]) for x in res['B'])
        line += f" {key[:-3]}:{av:.3f}->{bv:.3f}({(bv - av) / av * 100 if av else 0:+.1f}%)"
    print(line + f" n={len(res['A'])} exact={'YES' if same else 'NO'}", flush=True)
