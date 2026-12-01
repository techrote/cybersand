#!/usr/bin/env python3
"""Independently verify retained browser files, source identities and control joins."""
import argparse, copy, hashlib, json, posixpath, subprocess
from datetime import datetime, timezone
from pathlib import Path
TRACE_SHA = '1f22ee84641a28e47da55c11710e9a7e4dd28bacaea4f95670bd4a4ac15543f6'
ARCHIVE_SHA = 'bc3bcc64efa12af0cee369a601b211dbc2623973339c7df09af18e2e1ea64a3f'
COMMIT = '1dc8c449fdd8842bbc40a5545bae8a57db5e02f1'
TREE = '8e7578aca730c68453057a2c76fc94861e4c0805'
BASE = 'research/rapier-backend-forensics-001/wasm-threads'
def sha(data): return hashlib.sha256(data).hexdigest()
def main():
    parser = argparse.ArgumentParser()
    for name in ['artifact-dir', 'archive', 'repository-root', 'native-reference-trace', 'output']:
        parser.add_argument('--' + name, required=True, type=Path)
    args = parser.parse_args()
    root = args.artifact_dir
    data = json.loads((root / 'rapier-wasm-threads-results.json').read_text())
    provenance = json.loads((root / 'rapier-wasm-threads-provenance.json').read_text())
    checks, cases, source_checks, asset_checks = {}, [], {}, {}
    def check(label, condition): checks[label] = bool(condition)
    def matches(path, receipt):
        content = path.read_bytes()
        return len(content) == receipt['bytes'] and sha(content) == receipt['sha256']
    check('archive_digest', sha(args.archive.read_bytes()) == ARCHIVE_SHA)
    check('source_commit_and_tree', data['source_commit'] == provenance['source_commit'] == COMMIT and provenance['source_tree'] == TREE)
    check('five_cases', len(data['cases']) == 5)
    for relative, receipt in data['source_files'].items():
        path = posixpath.normpath(BASE + '/' + relative)
        assert path.startswith('research/rapier-backend-forensics-001/')
        blob = subprocess.check_output(['git', 'show', COMMIT + ':' + path], cwd=args.repository_root)
        source_checks[path] = {'sha256': sha(blob), 'bytes': len(blob), 'matches': sha(blob) == receipt['sha256'] and len(blob) == receipt['bytes']}
    check('published_source_blobs', all(r['matches'] for r in source_checks.values()))
    for relative, receipt in data['generated_assets'].items():
        assert not relative.startswith('/') and '..' not in Path(relative).parts
        asset_checks[relative] = matches(root / 'rapier-wasm-threads/web' / relative, receipt)
    check('retained_generated_assets', all(asset_checks.values()))
    check('synchronized_hooks_graph', 'unsync-callbacks' not in data['feature_graph'] and 'web_spin_lock' in data['feature_graph'] and 'wasm_sync' in data['feature_graph'])
    reference_bytes = args.native_reference_trace.read_bytes()
    reference = json.loads(reference_bytes)
    check('native_reference_identity', sha(reference_bytes) == TRACE_SHA)
    diagnostics, control_hashes, realms = [], [], []
    for case in data['cases']:
        key = case['id']
        raw_path = root / 'rapier-wasm-threads/artifacts' / Path(case['raw_result']['path']).name
        check(key + '/raw_identity', matches(raw_path, case['raw_result']))
        raw = json.loads(raw_path.read_text())
        normalized = copy.deepcopy(raw)
        if raw.get('probe'):
            normalized['probe'].pop('control_trace')
            normalized['events'] = [{k: v for k, v in e.items() if k != 'probe'} for e in normalized['events']]
        check(key + '/summary_matches_raw', normalized == case['result'])
        record = {'case': key, 'isolated': case['isolated'], 'requested_workers': case['threads'], 'status': raw['status']}
        if case['isolated']:
            probe, n = raw['probe'], case['threads']
            workers = probe['pool_bootstrap']
            check(key + '/distinct_actual_workers', len(workers) == n and sorted(w['rayon_index'] for w in workers) == list(range(n)) and len({w['realm_id'] for w in workers}) == n and all(w['is_web_worker'] and w['rayon_index'] == w['rayon_current_index'] and w['realm_id'] != probe['coordinator_realm'] for w in workers))
            check(key + '/actual_isolation_shared_memory', raw['cross_origin_isolated'] and raw['runtime']['cross_origin_isolated'] and raw['runtime']['shared_memory'] and case['response_headers'].get('cross-origin-opener-policy') == 'same-origin' and case['response_headers'].get('cross-origin-embedder-policy') == 'require-corp')
            realms += [probe['coordinator_realm'], *[w['realm_id'] for w in workers]]
            observed, baseline = probe['diagnostic_with_hook'], probe['diagnostic_without_hook']
            counts = observed['worker_contact_filter_calls']
            check(key + '/actual_contact_work', sum(counts) == 20480 and all(v > 0 for v in counts[:n]) and not any(counts[n:]) and observed['owner_contact_filter_calls'] == 0)
            check(key + '/hook_neutrality', observed['finite'] and baseline['finite'] and observed['per_tick_digest'] == baseline['per_tick_digest'] and len(observed['per_tick_digest']) == 10)
            diagnostics += [observed['per_tick_digest'], baseline['per_tick_digest']]
            trace_path = root / 'rapier-wasm-threads/artifacts' / Path(case['control_trace']['path']).name
            trace_bytes = trace_path.read_bytes()
            trace = json.loads(trace_bytes)
            check(key + '/trace_receipt', matches(trace_path, case['control_trace']))
            check(key + '/trace_equals_native_and_raw', sha(trace_bytes) == TRACE_SHA and trace == reference and trace['rows'] == probe['control_trace'] and trace['fields'] == probe['control_trace_fields'])
            check(key + '/control_oracles', probe['control_digest'] == '21f0cccee30b7cfe' and probe['control_stats']['sleeping_at_end'] == 125 and probe['control_stats']['query_hits'] == 768 and probe['control_stats']['finite_values'] == 1)
            control_hashes.append(sha(trace_bytes))
            record.update(actual_narrowphase_worker_indices=[i for i, count in enumerate(counts) if count], contact_filter_calls=counts, owner_contact_filter_calls=observed['owner_contact_filter_calls'], diagnostic_digest=observed['digest'], control_trace_sha256=sha(trace_bytes), hardware_concurrency=raw['hardware_concurrency'])
        else:
            error = raw['error']
            check(key + '/explicit_refusal', raw['status'] == 'refused' and raw['phase'] == 'init_thread_pool' and error['name'] == 'DataCloneError' and 'SharedArrayBuffer transfer requires self.crossOriginIsolated' in error['message'] and not raw['cross_origin_isolated'])
            check(key + '/instantiation_before_refusal', raw['runtime']['initial_memory_bytes'] > 0 and [e['phase'] for e in raw['events'] if e['type'] == 'progress'] == ['instantiate', 'init_thread_pool'])
            check(key + '/headers_absent', 'cross-origin-opener-policy' not in case['response_headers'] and 'cross-origin-embedder-policy' not in case['response_headers'])
            record.update(refusal_phase=raw['phase'], error_name=error['name'], error_message=error['message'])
        cases.append(record)
    check('eight_large_world_traces_equal', len(diagnostics) == 8 and all(t == diagnostics[0] for t in diagnostics))
    check('four_control_traces_equal_native', len(control_hashes) == 4 and len(set(control_hashes)) == 1)
    check('four_fresh_contexts', len(realms) == 14 and len(set(realms)) == 14)
    output = {'schema': 'rapier-wasm-threads-artifact-review/v1', 'reviewed_utc': datetime.now(timezone.utc).isoformat(), 'run_id': 46565889638, 'run_url': 'https://github.com/techrote/cybersand/actions/runs/46565889638', 'job_id': 142364596537, 'artifact_id': 15448655250, 'artifact_bytes': args.archive.stat().st_size, 'archive_sha256': sha(args.archive.read_bytes()), 'expires_at': '2027-03-01T03:05:01Z', 'source_commit': COMMIT, 'source_tree': TREE, 'review_script_sha256': sha(Path(__file__).read_bytes()), 'result_sha256': sha((root / 'rapier-wasm-threads-results.json').read_bytes()), 'provenance_sha256': sha((root / 'rapier-wasm-threads-provenance.json').read_bytes()), 'source_checks': source_checks, 'asset_checks': asset_checks, 'checks': checks, 'cases': cases, 'browser': data['browser'], 'rustc': data['rustc'], 'profile': data['profile'], 'verdict': 'PASS' if all(checks.values()) else 'FAIL', 'limits': ['Narrowphase callback participation, not solver worker count or proof of simultaneous execution; no speedup claim.', 'Plain-case shared_memory=false is an inconclusive instanceof check because the constructor is unavailable; the wrapper requests shared:true and DataCloneError proves transfer refusal after instantiation.', 'Four fresh-context pool lifetimes and three successive worlds per isolated case; no long-lived production pool teardown/reinitialization qualification.', 'Raw wasm-bindgen worker adapter, distinct compiler/profile and extended graph; not Godot Emscripten or a selected CyberSand Web recipe.']}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(output, indent=2, sort_keys=True) + '\n')
    print(json.dumps({'verdict': output['verdict'], 'checks': len(checks), 'failures': [k for k, v in checks.items() if not v], 'output': str(args.output)}))
    return 0 if output['verdict'] == 'PASS' else 1
if __name__ == '__main__': raise SystemExit(main())
