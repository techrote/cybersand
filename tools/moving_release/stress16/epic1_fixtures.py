"""Epic 1 fixture equality: the 19 cases of Clumps19/cycle/v2/compare.py run
through stress16.exe builds of each arm; every JSON field except timing and
allocation must equal the stock arm. Usage:
  python epic1_fixtures.py OUTDIR S.exe ARM1=path.exe [ARM2=path.exe ...]
Writes OUTDIR/<arm>-<case>.json and prints one line per arm and case."""
import json, subprocess, sys
from pathlib import Path

CASES = {f'{n}{kind[0]}{chip}': f'--path lane --motion {kind} --feeders {n} --chips {chip}'
         for n in (2, 4, 8) for kind in ('gravity', 'arc') for chip in (0, 1)}
for k, extra in [('45', '--survivor-speed 45'), ('90', ''), ('180', '--survivor-speed 180'),
                 ('delay', '--survivor-delay 5'), ('8m', '--survivor-count 8'),
                 ('park', '--survivors parked'), ('grav', '--motion gravity --survivor-count 8')]:
    CASES[k] = '--path attached --motion arc --feeders 4 --survivors moving --survivor-count 1 ' + extra
IGNORED = {'all', 'first120', 'lane_bytes', 'tick_alloc_calls', 'tick_alloc_bytes'}

def state(raw):
    r = json.loads(raw[9:])
    return {k: v for k, v in r.items() if k not in IGNORED}

def run(exe, case, out):
    raw = subprocess.check_output([exe, '--ticks', '480', *CASES[case].split()], timeout=600)
    out.write_bytes(raw)
    return state(raw)

def main():
    outdir = Path(sys.argv[1]); outdir.mkdir(parents=True, exist_ok=True)
    stock = sys.argv[2]
    arms = dict(a.split('=', 1) for a in sys.argv[3:])
    failures = 0
    for case in CASES:
        ref = run(stock, case, outdir / f'S-{case}.json')
        for arm, exe in arms.items():
            got = run(exe, case, outdir / f'{arm}-{case}.json')
            diff = sorted(k for k in set(ref) | set(got) if ref.get(k) != got.get(k))
            failures += bool(diff)
            print(arm, case, 'EQUAL' if not diff else 'DIFF ' + ','.join(diff),
                  ref['completed_intervals'], ref['hold'], ref['first_hold_interval'], ref['trace'], flush=True)
    print('fixture_failures', failures)
    return 1 if failures else 0

if __name__ == '__main__':
    sys.exit(main())
