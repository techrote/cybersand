#!/usr/bin/env python3
"""Independent readback of #853 ZIP receipts; never treats a crash as a pass."""
import argparse
import hashlib
import json
import re
import statistics
import zipfile
from pathlib import Path

BASE = '7b991938a2b66e3d82e062873eac654eada02282'
OVERLAY = '4bc71dfce50a696b3d88512ce6b575a79245baa4'
FIXTURE = 'godot/tests/test_liquid_desktop_default_host.gd'
ARCHIVES = {
    'baseline': '99755c71056894f447a940a36c799251c100fae86975a225c9330e11e62a83f0',
    'candidate': '85f15579b9bf2cfacee27b985f92bf1a08a1554b029773eb6822b332e3bd8cab',
}
FOOTER = re.compile(rb'^LIQUID_DESKTOP_DEFAULT_HOST: (\d+) assertions; (\d+) failures\r?$', re.M)


def require(ok, why):
    if not ok:
        raise ValueError(why)


def digest(data):
    return hashlib.sha256(data).hexdigest()


def classify(process, footer):
    if process['launch_error'] or process['capture_error'] or process['skip_messages']:
        return 'invalid'
    if process['timeout_kind'] or not process['natural_completion']:
        return 'incomplete'
    code = process['returncode']
    require(type(code) is int, 'missing or malformed exit code')
    if footer == [86, 0] and code & 0xffffffff == 0xc0000005:
        return 'post_summary_access_violation'
    if footer == [86, 0] and code == 0:
        return 'pass'
    if footer is not None and footer[1] > 0:
        return 'assertion_failure'
    return 'other_failure'


def read_arm(path, arm, expected_digest):
    require(digest(Path(path).read_bytes()) == expected_digest, 'archive digest mismatch')
    with zipfile.ZipFile(path) as z:
        require(len(z.namelist()) == len(set(z.namelist())), 'duplicate archive member')
        r = json.loads(z.read('processes/receipt.json'))
        require(r['schema'] == 'liquid-desktop-exit-control-v1' and r['arm'] == arm, 'wrong schema/arm')
        require(r['base_commit'] == BASE and r['overlay_commit'] == OVERLAY, 'wrong source')
        require(r['completed'] is True and not r['errors'], 'incomplete apparatus')
        require(r['required_repetitions'] == 12 and len(r['rows']) == 12, 'wrong denominator')
        require(r['executed_fixture_sha256'] == r[arm + '_fixture_sha256'] == r['tested_inputs'][FIXTURE], 'wrong fixture identity')
        install = json.loads(z.read('acquisition/install.json'))
        require(install['status'] == 'passed' and install['run_id'] == '46772438207' and install['attempt'] == 1 and install['source_commit'] == BASE, 'wrong original producer')
        require(install['installed'][0]['sha256'] == r['runtime']['rapier_runtime']['sha256'], 'wrong installed Rapier digest')
        imp = r['import']
        require(imp['returncode'] == 0 and imp['natural_completion'] and imp['status'] == 'passed', 'import failed')
        require(digest(z.read('processes/import/import.log')) == imp['log_sha256'], 'import digest mismatch')
        require(digest(z.read('processes/debugger-second-chance.log')) == r['debugger']['log_sha256'], 'debugger digest mismatch')
        rows = []
        for i, row in enumerate(r['rows'], 1):
            require(row['number'] == i, 'missing/duplicate process index')
            p = row['process']
            require(p['name'] == 'test_liquid_desktop_default_host' and p['log'] == 'test_liquid_desktop_default_host.log', 'wrong fixture/log')
            raw = z.read(f'processes/process-{i:02d}/test_liquid_desktop_default_host.log')
            require(digest(raw) == row['log_sha256'] == p['log_sha256'], 'process log digest mismatch')
            matches = FOOTER.findall(raw)
            require(len(matches) <= 1, 'ambiguous assertion footer')
            footer = list(map(int, matches[0])) if matches else None
            require(footer == row['footer'], 'receipt/footer contradiction')
            outcome = classify(p, footer)
            require(row['passed'] is (outcome == 'pass'), 'false terminal pass/fail')
            require((p['status'] == 'passed') == (outcome == 'pass'), 'process status contradiction')
            if type(p['returncode']) is int:
                require(row['process_exit_hex'].lower() == f"0x{p['returncode'] & 0xffffffff:08x}", 'exit code contradiction')
            rows.append({'index': i, 'outcome': outcome, 'exit': p['returncode'], 'footer': footer, 'seconds': p['seconds'], 'log_sha256': row['log_sha256']})
        passed = sum(x['outcome'] == 'pass' for x in rows)
        crashes = sum(x['outcome'] == 'post_summary_access_violation' for x in rows)
        require(r['natural_passes'] == passed and r['post_footer_access_violations'] == crashes, 'aggregate contradiction')
        require((r['status'] == 'passed') == (passed == len(rows)), 'cohort status contradiction')
        return r, {'arm': arm, 'archive_sha256': expected_digest, 'rows': rows, 'passes': passed, 'access_violations': crashes, 'median_seconds': statistics.median(x['seconds'] for x in rows), 'qualified': passed == len(rows)}


def compare(baseline, candidate, digests=ARCHIVES):
    b, br = read_arm(baseline, 'baseline', digests['baseline'])
    c, cr = read_arm(candidate, 'candidate', digests['candidate'])
    for key in ('base_tree', 'overlay_tree', 'runtime', 'godot', 'baseline_fixture_sha256', 'candidate_fixture_sha256'):
        require(b[key] == c[key], f'matched identity differs: {key}')
    bi, ci = b['tested_inputs'], c['tested_inputs']
    require(set(bi) == set(ci), 'input inventory differs')
    require({k for k in bi if bi[k] != ci[k]} == {FIXTURE}, 'overlay is not fixture-only')
    return {'schema': 'lifecycle-readback-v1', 'evidence_valid': True, 'qualified': br['qualified'] and cr['qualified'], 'base': BASE, 'overlay': OVERLAY, 'matched_inputs': len(bi), 'arms': [br, cr]}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('baseline', type=Path)
    p.add_argument('candidate', type=Path)
    p.add_argument('--output', type=Path)
    p.add_argument('--require-clean', action='store_true', help='exit 1 if either valid cohort contains a failure')
    args = p.parse_args()
    try:
        result = compare(args.baseline, args.candidate)
    except (ValueError, KeyError, TypeError, IndexError, OSError, zipfile.BadZipFile) as error:
        print(json.dumps({'evidence_valid': False, 'qualified': False, 'error': str(error)}))
        return 2
    payload = json.dumps(result, indent=2) + '\n'
    if args.output:
        args.output.write_text(payload, encoding='utf-8')
    print(payload, end='')
    return int(args.require_clean and not result['qualified'])


if __name__ == '__main__':
    raise SystemExit(main())
