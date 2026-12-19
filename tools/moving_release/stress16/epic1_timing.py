"""Epic 1 uncapped native ABBA timing (frozen rules in EPIC1-SCORING.md).
Usage: python epic1_timing.py OUTDIR A.exe B.exe CASE[,CASE...] [rounds]
Each round runs A B B A per case (two repetitions per process; the harness
reports the first repetition's timing). Paired saving = median over adjacent
pairs of (1 - B/A). Exactness is checked separately; here A and B must also
agree on trace, hold and completed intervals, or the case is marked DIVERGED."""
import json, statistics, subprocess, sys
from pathlib import Path

LADDER = {
    'g0':    '--path lane --motion gravity --grid 0x0 --packet 16',
    'g32':   '--path lane --motion gravity --grid 2x1 --packet 4',
    'g128':  '--path lane --motion gravity --grid 2x1 --packet 8',
    'g512':  '--path lane --motion gravity --grid 4x2 --packet 8',
    'g1k':   '--path lane --motion gravity --feeders 2',
    'g4k':   '--path lane --motion gravity --feeders 4',
    'g16k':  '--path lane --motion gravity --feeders 8',
    'g32k':  '--path lane --motion gravity --grid 16x8 --packet 16 --side 1024',
    'g64k':  '--path lane --motion gravity --grid 16x16 --packet 16 --side 1024',
    'a4k':   '--path lane --motion arc --feeders 4',
    'a16k':  '--path lane --motion arc --feeders 8',
    'a32k':  '--path lane --motion arc --grid 16x8 --packet 16 --side 1024',
    'a64k':  '--path lane --motion arc --grid 16x16 --packet 16 --side 1024',
    'cg4k':  '--path lane --motion gravity --feeders 4 --chips 1',
    'ca4k':  '--path lane --motion arc --feeders 4 --chips 1',
    'cg16k': '--path lane --motion gravity --feeders 8 --chips 1',
    'ca16k': '--path lane --motion arc --feeders 8 --chips 1',
    'cg64k': '--path lane --motion gravity --grid 16x16 --packet 16 --side 1024 --chips 1',
    's45':   '--path attached --motion arc --feeders 4 --survivors moving --survivor-count 1 --survivor-speed 45',
    'sp4k':  '--path attached --motion arc --feeders 4 --survivors parked --survivor-count 1',
    'sg4k':  '--path attached --motion gravity --feeders 4 --survivors moving --survivor-count 8',
}
KEYS = ('first120', 'p50'), ('first120', 'p95'), ('first120', 'p99'), ('first120', 'worst'), ('all', 'p99'), ('all', 'worst')

def run(exe, case, out, ticks):
    raw = subprocess.check_output([exe, '--ticks', str(ticks), *LADDER[case].split()], timeout=900)
    out.write_bytes(raw)
    return json.loads(raw[9:])

def main():
    outdir = Path(sys.argv[1]); outdir.mkdir(parents=True, exist_ok=True)
    a, b = sys.argv[2], sys.argv[3]
    cases = sys.argv[4].split(',')
    rounds = int(sys.argv[5]) if len(sys.argv) > 5 else 1
    ticks = int(sys.argv[6]) if len(sys.argv) > 6 else 480
    for case in cases:
        rows = []
        for rnd in range(rounds):
            for j, arm in enumerate('ABBA'):
                r = run(a if arm == 'A' else b, case, outdir / f'{case}-{rnd}{j}{arm}.json', ticks)
                rows.append((arm, r))
        ids = {(r['trace'], r['hold'], r['completed_intervals']) for _, r in rows}
        line = {'case': case, 'population': rows[0][1]['requested'], 'completed': rows[0][1]['completed_intervals'],
                'hold': rows[0][1]['hold'], 'first_hold': rows[0][1]['first_hold_interval'], 'identical': len(ids) == 1}
        for sec, q in KEYS:
            pairs = []
            for k in range(0, len(rows), 2):
                (x, rx), (y, ry) = rows[k], rows[k + 1]
                av = (rx if x == 'A' else ry)[sec]['whole_ns'][q]; bv = (ry if y == 'B' else rx)[sec]['whole_ns'][q]
                if av: pairs.append(1 - bv / av)
            line[f'{sec}_{q}_saving'] = round(statistics.median(pairs) * 100, 1) if pairs else None
            line[f'{sec}_{q}_A_ms'] = round(statistics.median(r[sec]['whole_ns'][q] for x, r in rows if x == 'A') / 1e6, 3)
            line[f'{sec}_{q}_B_ms'] = round(statistics.median(r[sec]['whole_ns'][q] for x, r in rows if x == 'B') / 1e6, 3)
        for x in 'AB':
            sel = [r for y, r in rows if y == x]
            line[f'over_{x}'] = [r['all']['over_60hz_budget'] for r in sel]
            line[f'alloc_{x}'] = sorted({r['tick_alloc_calls'] for r in sel})
            line[f'pairq_worst_{x}'] = sel[0]['all']['peer_pair_queries']['worst']
            line[f'bytes_{x}'] = sel[0]['lane_bytes']
        print(json.dumps(line), flush=True)

if __name__ == '__main__':
    main()
