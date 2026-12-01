#!/usr/bin/env python3
"""Independent review of the frozen Windows addon controls and Linux comparison.
Topology qualification and exact/RID-renamed observation equality are separate.
"""
from __future__ import annotations
import argparse, ast, hashlib, json, posixpath, struct, subprocess
from collections import defaultdict
from datetime import datetime, timezone
from pathlib import Path

COMMIT = '14f1d1be74152903da54227e3878d75230a4af43'
TREE = '3b541801901de9caaa5b36f33583c6973df8e2fc'
BASE = 'research/rapier-backend-forensics-001/'
EXCLUDED = ('godot', 'thread_environment', 'thread_name_counts')
MARKER = 'BACKEND_FORENSICS_ADDON_RESULT '
DIAGNOSTICS = ('SCRIPT ERROR:', 'Parse Error:', 'ERROR:', 'FATAL:', 'panicked at')

def sha(path):
    with Path(path).open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()

def canonical(value):
    return json.dumps(value, sort_keys=True, separators=(',', ':'), ensure_ascii=False)

def physics(value):
    return {k: v for k, v in value.items() if k not in EXCLUDED}

def rename_rids(value):
    names = {'body': {}, 'shape': {}}
    def visit(item, key=None):
        if key in ('subject_rid', 'body_rid', 'shape_rid'):
            kind = 'shape' if key == 'shape_rid' else 'body'
            assert isinstance(item, int) and not isinstance(item, bool)
            return kind + ':' + str(names[kind].setdefault(item, len(names[kind])))
        if isinstance(item, dict):
            return {k: visit(item[k], k) for k in sorted(item)}
        if isinstance(item, list):
            return [visit(v) for v in item]
        return item
    return visit(value)

def first_difference(a, b, path='$'):
    if type(a) is not type(b):
        return {'path': path, 'linux': a, 'windows': b, 'kind': 'type'}
    if isinstance(a, dict):
        if set(a) != set(b):
            return {'path': path, 'linux_keys': sorted(a), 'windows_keys': sorted(b), 'kind': 'keys'}
        for key in sorted(a):
            difference = first_difference(a[key], b[key], path + '.' + key)
            if difference is not None: return difference
    elif isinstance(a, list):
        if len(a) != len(b):
            return {'path': path, 'linux_length': len(a), 'windows_length': len(b), 'kind': 'length'}
        for i, (left, right) in enumerate(zip(a, b)):
            difference = first_difference(left, right, path + '[' + str(i) + ']')
            if difference is not None: return difference
    elif isinstance(a, float) and struct.pack('>d', a) != struct.pack('>d', b):
        return {'path': path, 'linux': a, 'windows': b, 'kind': 'parsed-float-bits'}
    elif a != b:
        return {'path': path, 'linux': a, 'windows': b, 'kind': 'value'}
    return None

def pe_identity(path):
    with path.open('rb') as stream:
        head = stream.read(64)
        if head[:2] != b'MZ': return {'valid': False}
        stream.seek(struct.unpack_from('<I', head, 0x3c)[0])
        header = stream.read(26)
    return {'valid': header[:4] == b'PE\0\0', 'machine': struct.unpack_from('<H', header, 4)[0], 'optional_header_magic': struct.unpack_from('<H', header, 24)[0]}

def main():
    parser = argparse.ArgumentParser()
    for name in ('windows-artifact-root', 'windows-campaign-root', 'linux-campaign-root', 'repository-root', 'archive', 'output'):
        parser.add_argument('--' + name, type=Path, required=True)
    parser.add_argument('--artifact-id', type=int, required=True)
    parser.add_argument('--archive-sha256', required=True)
    args = parser.parse_args()
    errors, counters, sources = [], defaultdict(int), {}
    def check(label, condition):
        counters['checks'] += 1
        if not condition: errors.append(label)
    def git_file(relative):
        content = subprocess.check_output(['git', 'show', COMMIT + ':' + BASE + relative], cwd=args.repository_root)
        sources[relative] = hashlib.sha256(content).hexdigest()
        return content
    def load(path): return json.loads(path.read_text(encoding='utf-8'))
    recipe = json.loads(git_file('addon-windows/portability.json'))
    hypotheses = json.loads(git_file('addon-removal/candidate-hypotheses.json'))
    source_runner = git_file('addon-removal/run.py').decode()
    tree = ast.parse(source_runner)
    functions = ast.Module(body=[n for n in tree.body if isinstance(n, ast.FunctionDef) and n.name in ('cases', 'product_oracle')], type_ignores=[])
    namespace = {}
    exec(compile(functions, '<frozen-case-oracles>', 'exec'), namespace)
    case_definitions = {name: (config, scope) for name, config, scope in namespace['cases']()}
    oracle = namespace['product_oracle']
    expected = hypotheses['expected_topology_correct_by_case']
    provenance_files = list(args.windows_artifact_root.rglob('provenance.json'))
    check('single_provenance', len(provenance_files) == 1)
    provenance = load(provenance_files[0])
    check('published_source_tree', provenance['source_commit'] == COMMIT and provenance['source_tree'] == TREE)
    check('archive_identity', sha(args.archive) == args.archive_sha256)
    preparation = load(next(args.windows_artifact_root.rglob('apparatus-preparation.json')))
    acquisition = load(next(args.windows_artifact_root.rglob('godot-acquisition.json')))
    check('godot_acquisition_recipe', acquisition == recipe['godot'])
    check('preparation_runner_identity', preparation['runner_sha256'] == hashlib.sha256(git_file('addon-windows/run.py')).hexdigest())
    check('preparation_recipe_identity', preparation['recipe_sha256'] == sources['addon-windows/portability.json'])
    check('frozen_cases_oracles', preparation['unchanged_case_and_oracle_definitions'])
    for name, expected_sha in recipe['base_sha256'].items():
        content = git_file('addon-removal/' + name)
        check('base-source/' + name, hashlib.sha256(content).hexdigest() == expected_sha == preparation['files'][name]['before_sha256'])
        prepared = content.decode()
        for before, after in recipe['replacements'].get(name, []):
            check('unique-replacement/' + name, prepared.count(before) == 1)
            prepared = prepared.replace(before, after)
        check('prepared-source/' + name, hashlib.sha256(prepared.encode()).hexdigest() == preparation['files'][name]['after_sha256'])
    patch = next(args.windows_artifact_root.rglob('windows-apparatus.patch'))
    check('portability_diff_receipt', sha(patch) == preparation['patch_sha256'])
    windows_build = load(args.windows_campaign_root / 'build-receipt.json')
    linux_build = load(args.linux_campaign_root / 'build-receipt.json')
    for field in ('upstream_commit', 'profile', 'profile_overrides', 'features', 'source_sha256', 'source_fingerprint_files', 'source_fingerprint_sha256', 'patch_sha256', 'variants'):
        check('same-build-input/' + field, windows_build[field] == linux_build[field])
    check('full-release-profile', windows_build['profile'] == 'upstream-release' and windows_build['profile_overrides'] == {})
    check('godot_console_identity', windows_build['godot_sha256'] == recipe['godot']['members'][recipe['godot']['console']]['sha256'])
    check('completed_build', windows_build.get('apparatus_completed'))
    for stage in windows_build['stages']:
        check('stage-status/' + stage['name'], stage['returncode'] == 0 and not stage.get('timed_out'))
        for kind in ('stdout', 'stderr'):
            check('stage-stream/' + stage['name'] + '/' + kind, sha(args.windows_campaign_root / (stage['name'] + '.' + kind)) == stage[kind + '_sha256'])
            counters['build_stage_streams'] += 1
    preflight = {r['variant']: r for r in hypotheses['source_preflight']['variants']}
    results = {}
    evaluator_tree = ast.parse(git_file('addon-removal/evaluate_candidates.py').decode())
    query_function = ast.Module(body=[n for n in evaluator_tree.body if isinstance(n, ast.FunctionDef) and n.name == 'query_identity'], type_ignores=[])
    exec(compile(query_function, '<frozen-query-identity-oracle>', 'exec'), namespace)
    for variant in expected:
        windows_path = args.windows_campaign_root / variant / 'campaign.json'
        linux_path = args.linux_campaign_root / variant / 'campaign.json'
        windows, linux = load(windows_path), load(linux_path)
        key_of = lambda row: (row['case'], row['workers'], row['attempt'])
        win_rows, linux_rows = windows['rows'], linux['rows']
        win_by_key, linux_by_key = {key_of(r): r for r in win_rows}, {key_of(r): r for r in linux_rows}
        wanted = {(name, threads, repeat) for name in expected[variant] for threads in (1, 4) for repeat in range(3)}
        check(variant + '/complete-unique-rows', len(win_rows) == len(win_by_key) == 90 and set(win_by_key) == wanted)
        check(variant + '/linux-control-rows', len(linux_rows) == len(linux_by_key) == 90 and set(linux_by_key) == wanted)
        check(variant + '/campaign-receipt', sha(windows_path) == windows_build[variant]['observation_summary']['campaign_sha256'])
        check(variant + '/linux-campaign-receipt', sha(linux_path) == linux_build[variant]['observation_summary']['campaign_sha256'])
        check(variant + '/same-patched-source', windows_build[variant]['changed_source_sha256'] == linux_build[variant]['changed_source_sha256'] == preflight[variant]['source_sha256'] and windows_build[variant]['source_fingerprint_sha256'] == linux_build[variant]['source_fingerprint_sha256'])
        library = args.windows_campaign_root / ('godot_rapier-' + variant + '.dll')
        check(variant + '/library-identity', sha(library) == windows['library_sha256'] == windows_build[variant]['library_sha256'] and library.stat().st_size == windows_build[variant]['library_bytes'])
        pe = pe_identity(library)
        check(variant + '/pe-x64', pe == {'valid': True, 'machine': 0x8664, 'optional_header_magic': 0x20b})
        check(variant + '/measured-godot', windows['godot_sha256'] == windows_build['godot_sha256'])
        for name, source_receipt in windows['source_sha256'].items():
            check(variant + '/prepared-fixture/' + name, source_receipt == preparation['files'][name]['after_sha256'])
        exact_differences, renamed_differences, groups = [], [], defaultdict(list)
        for key, row in win_by_key.items():
            name, threads, repeat = key
            other = linux_by_key[key]
            label = variant + '/' + row['id']
            config, scope = case_definitions[name]
            check(label + '/case-definition', row['parameters'] == config and row['scope'] == scope and row['result']['parameters'] == config)
            check(label + '/apparatus', row['execution_ok'] and row['returncode'] == 0 and not row['timed_out'] and not row['diagnostics'] and not row['result']['failures'])
            check(label + '/Godot-build', row['result']['godot']['hash'] == '5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88')
            check(label + '/thread-environment', row['result']['thread_environment'] == str(threads))
            streams = {}
            for kind in ('stdout', 'stderr'):
                path = windows_path.parent / (row['id'] + '.' + kind)
                check(label + '/stream/' + kind, sha(path) == row[kind + '_sha256'])
                streams[kind] = path.read_text(encoding='utf-8')
                counters['runtime_streams'] += 1
            markers = [line[len(MARKER):] for line in streams['stdout'].splitlines() if line.startswith(MARKER)]
            check(label + '/raw-json-marker', len(markers) == 1 and canonical(json.loads(markers[0])) == canonical(row['result']))
            observed_diagnostics = [word for word in DIAGNOSTICS if word in streams['stdout'] + streams['stderr']]
            check(label + '/diagnostics-classification', observed_diagnostics == row['diagnostics'])
            product = bool(oracle(config, row['result']))
            check(label + '/recomputed-product-oracle', row['topology_correct'] is product)
            check(label + '/registered-causal-hypothesis', product is expected[variant][name])
            check(label + '/cross-host-topology', row['topology_correct'] is other['topology_correct'])
            identity = namespace['query_identity'](row)
            if product and identity is not None:
                check(label + '/logical-child-and-subject', identity['matches_declared_child_indices_and_body'])
            for snapshot in row['result'].get('snapshots', []):
                check(label + '/reported-subject-identity', all(hit['subject_rid_matches'] == (hit['body_rid'] == snapshot['subject_rid']) for query in snapshot['queries'] for hit in query['hits']))
            left, right = physics(other['result']), physics(row['result'])
            exact = first_difference(left, right)
            renamed = first_difference(rename_rids(left), rename_rids(right))
            if exact is not None: exact_differences.append({'row': row['id'], 'first_difference': exact})
            if renamed is not None: renamed_differences.append({'row': row['id'], 'first_difference': renamed})
            groups[name].append(row)
            counters['runtime_rows'] += 1
        case_groups = {}
        for name, rows in groups.items():
            exact_repeat_count = len({canonical(physics(row['result'])) for row in rows})
            renamed_repeat_count = len({canonical(rename_rids(physics(row['result']))) for row in rows})
            case_groups[name] = {'rows': len(rows), 'topology_correct_rows': sum(row['topology_correct'] for row in rows), 'expected_correct': expected[variant][name], 'distinct_exact_physics_observations': exact_repeat_count, 'distinct_observations_after_rid_renaming': renamed_repeat_count}
        results[variant] = {'rows': len(win_rows), 'topology_correct_rows': sum(row['topology_correct'] for row in win_rows), 'linux_topology_correct_rows': sum(row['topology_correct'] for row in linux_rows), 'library_sha256': sha(library), 'library_bytes': library.stat().st_size, 'pe': pe, 'windows_campaign_sha256': sha(windows_path), 'linux_campaign_sha256': sha(linux_path), 'exact_cross_host_equal_rows': 90-len(exact_differences), 'cross_host_equal_rows_after_rid_renaming': 90-len(renamed_differences), 'exact_differences': exact_differences, 'differences_after_rid_renaming': renamed_differences, 'cases': case_groups}
    report = {'schema': 'rapier-windows-addon-independent-review/v1', 'reviewed_utc': datetime.now(timezone.utc).isoformat(), 'source_commit': COMMIT, 'source_tree': TREE, 'run_id': 46568458334, 'run_url': 'https://github.com/techrote/cybersand/actions/runs/46568458334', 'artifact_id': args.artifact_id, 'archive_sha256': sha(args.archive), 'archive_bytes': args.archive.stat().st_size, 'review_script_sha256': sha(Path(__file__)), 'source_checksums': sources, 'windows_build_receipt_sha256': sha(args.windows_campaign_root/'build-receipt.json'), 'linux_build_receipt_sha256': sha(args.linux_campaign_root/'build-receipt.json'), 'preparation_sha256': sha(next(args.windows_artifact_root.rglob('apparatus-preparation.json'))), 'excluded_observation_fields': EXCLUDED, 'rid_normalization': 'Only subject_rid/body_rid and shape_rid identifiers, consistently by first appearance within each row in separate body/shape namespaces; preserves aliases and all physical numbers/child indices.', 'counters': dict(counters), 'variants': results, 'errors': errors, 'verdict': 'CAUSAL_TOPOLOGY_CONFIRMED' if not errors else 'REVIEW_FAILURES', 'limits': ['Finite source-built Windows addon controls; no production promotion or owner physical acceptance.', 'Requested pool profiles do not measure solver worker participation.', 'Exact observation equality and RID-renamed equality are separate from topology qualification.', 'This isolated fixture cannot erase the synthesis owner\'s previously observed coupled-platform differences.']}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({'verdict': report['verdict'], 'counters': report['counters'], 'errors': errors, 'variants': {name: {k: value[k] for k in ['topology_correct_rows','exact_cross_host_equal_rows','cross_host_equal_rows_after_rid_renaming']} for name,value in results.items()}}))
    return int(bool(errors))

if __name__ == '__main__': raise SystemExit(main())
