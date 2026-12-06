"""Independently authenticate every allocation and reduce the original AMD cohort.

This reads the retained native outputs; it executes no native producer and does
not transfer a source-specific result to a different implementation.
"""
from __future__ import annotations
import argparse
import ast
import hashlib
import json
import math
from pathlib import Path, PurePosixPath
import re
import statistics
import subprocess
import sys
import tempfile
from types import SimpleNamespace
import zipfile


def require(value, message):
    if not value:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def registered_mature_screen(publication_bytes, report, source):
    """Execute only the exact frozen mature-screen function, without publication."""
    tree = ast.parse(publication_bytes)
    functions = [node for node in tree.body
                 if isinstance(node, ast.FunctionDef) and node.name == 'mature_rest_screen']
    require(len(functions) == 1, 'frozen mature-rest screen missing or ambiguous')
    namespace = {'statistics': statistics, 'math': math, 're': re,
                 'custody': SimpleNamespace(require=require)}
    module = ast.Module(body=functions, type_ignores=[])
    exec(compile(module, 'frozen-publication-mature-rest-screen', 'exec'), namespace)
    result = namespace['mature_rest_screen']([report], source)
    return {'publication_input_sha256': sha(publication_bytes),
            'original_function_only_executed': True,
            'runtime_publication_executed': False, 'result': result}


def cohort_status(allocations):
    """Preserve the original four-slot rule and actual four-CPU 7763 coverage."""
    require([row['allocation'] for row in allocations] == [1, 2, 3, 4],
            'complete original four-allocation cohort required')
    adverse = sum(row['status'] == 'passed' and
                  bool(re.search(r'\bEPYC\s+7763\b', row['host_screen']['hardware']['cpu_model'])) and
                  row['host_screen']['hardware']['logical_cpus'] == 4 and
                  len(row['host_screen']['hardware']['affinity']) == 4
                  for row in allocations)
    bad = any(row['status'] not in ('passed', 'unsupported-host-screen-only') for row in allocations)
    return ('failed' if bad else ('passed' if adverse else 'incomplete')), adverse


def check_intervals(rows, report):
    for row in rows:
        ticks = 4096 if row['scene'] == 'sparse_rest' else 128
        warmup = 1024 if row['scene'] == 'mature_ecology' else 32
        values = row['tick_ms']
        require(len(values) == ticks == row['semantic_ticks'] and
                row['first_tick'] == warmup and row['last_tick'] == warmup + ticks and
                row['warmup_ticks'] == warmup and row['seed'] == 807, 'ordinary horizon changed')
        require(all(type(x) in (int, float) and math.isfinite(x) and x >= 0 for x in values), 'invalid raw interval')
        total = sum(values)
        require(total > 0 and math.isclose(total, row['elapsed_ms'], rel_tol=1e-9, abs_tol=1e-9), 'interval sum differs')
        require(math.isclose(row['ticks_per_second'], 1000 * ticks / total, rel_tol=1e-9), 'throughput differs')
        ordered = sorted(values)
        for key, fraction in (('median_tick_ms', .5), ('p95_tick_ms', .95), ('p99_tick_ms', .99)):
            require(math.isclose(row[key], ordered[math.ceil(fraction * ticks) - 1], rel_tol=1e-9, abs_tol=1e-9), 'nearest-rank percentile differs')
        require(math.isclose(row['maximum_tick_ms'], ordered[-1], rel_tol=1e-9, abs_tol=1e-9), 'maximum differs')
        require(all(re.fullmatch('[0-9a-f]{64}', row[k]) for k in ('setup_tuple_digest', 'final_tuple_digest')), 'invalid tuple hash')
        expected = [report['executables'][row['role']]['path'], '--scene', row['scene'], '--size', str(row['side']),
                    '--workers', str(row['workers']), '--ticks', str(ticks), '--warmup', str(warmup), '--seed', '807']
        require(row['command'] == expected and row['stderr'] == '', 'native arguments or execution differ')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--repository', type=Path, required=True)
    parser.add_argument('--source', required=True)
    parser.add_argument('--run-id', type=int, required=True)
    parser.add_argument('--archives', type=Path, nargs=4, required=True)
    parser.add_argument('--artifact-ids', type=int, nargs=4, required=True)
    parser.add_argument('--archive-digests', nargs=4, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    root = args.repository.resolve()
    for directory in ('tools/material_renaissance', 'tools/megaflora_performance'):
        sys.path.insert(0, str(root / directory))
    import benchmark
    import compare
    import delivery_contract as custody
    import review
    import timing
    def git_bytes(ref, name):
        return subprocess.check_output(['git', 'show', ref + ':' + name], cwd=root)
    # Reuse the actual registered reducers only after authenticating their bytes.
    dependencies = ['tools/material_renaissance/benchmark.py'] + [
        'tools/megaflora_performance/' + name + '.py' for name in ('compare', 'delivery_contract', 'review', 'timing', 'atlas')]
    for name in dependencies:
        require((root / name).read_bytes() == git_bytes(args.source, name), 'reader dependency differs from registered source: ' + name)
    publication_bytes = git_bytes(args.source, 'tools/material_convergence/publication.py')
    source_tree = subprocess.check_output(['git', 'rev-parse', args.source + '^{tree}'], cwd=root).decode().strip()
    allocations = []
    for allocation, (archive, artifact_id, digest) in enumerate(zip(args.archives, args.artifact_ids, args.archive_digests), 1):
        require(sha(archive.read_bytes()) == digest, 'download does not match API digest')
        with zipfile.ZipFile(archive) as z:
            names = z.namelist()
            require(len(names) == len(set(names)) and all(not PurePosixPath(n).is_absolute() and '..' not in PurePosixPath(n).parts and '\\' not in n for n in names), 'ambiguous archive members')
            host = json.loads(z.read('host-screen.json'))
            require(host['source_commit'] == args.source and host['source_tree'] == source_tree and host['run_id'] == args.run_id and host['run_attempt'] == 1 and host['allocation'] == allocation, 'cohort identity differs')
            require(host['cohort'] == {'allocations': [1, 2, 3, 4], 'selection': 'All supported hosts execute; retain every outcome.', 'ordinary_repeats': 3, 'mature_abba_blocks': 1, 'unsupported_hosts_are_amd_passes': False}, 'cohort contract changed')
            hardware = host['hardware']
            supported = (hardware['cpu_model'].startswith('AMD ') and hardware['machine'] == 'x86_64' and hardware['logical_cpus'] >= 4 and len(hardware['affinity']) >= 4)
            require(host['supported_host'] is supported and host['original_contracts_changed'] is False, 'host screening differs')
            item = {'allocation': allocation, 'artifact_id': artifact_id, 'archive_sha256': digest, 'archive_bytes': archive.stat().st_size, 'host_screen': host, 'unsupported_host_credited_as_pass': False}
            allocations.append(item)
            if not supported:
                require(names == ['host-screen.json'], 'unsupported allocation unexpectedly executed or hid evidence')
                item['status'] = 'unsupported-host-screen-only'
                continue
            execution = json.loads(z.read('execution.json'))
            require(execution['host_screen_sha256'] == sha(z.read('host-screen.json')) and execution['source_commit'] == args.source and execution['original_contracts_changed'] is False, 'execution custody differs')
            report = json.loads(z.read('ordinary/performance.json'))
            raw = [json.loads(line) for line in z.read('ordinary/performance.runs.jsonl').splitlines()]
            require(report['baseline_source'] == benchmark.BASELINE_SOURCE and report['candidate_source'] == args.source and report['completed'] is True, 'ordinary source or completion differs')
            require(report['configuration'] == {'sizes': [512, 1024, 2048], 'workers': [1, 4], 'repeats': 3, 'ticks': 128, 'sparse_ticks': 4096, 'warmup': 32, 'mature_warmup': 1024, 'seed': 807}, 'ordinary population changed')
            require(report['registration']['minimum_median_throughput_retention'] == .95 and report['registration']['tail_review_ratio'] == 1.10 and report['registered_coverage_complete'] is True, 'ordinary thresholds changed')
            expected = [(scene, side, workers, repeat, role) for scene in benchmark.UNCHANGED + benchmark.NEW
                        for side in (512, 1024, 2048) for workers in (1, 4) for repeat in range(3)
                        for role in ((('baseline', 'candidate') if repeat % 2 == 0 else ('candidate', 'baseline')) if scene in benchmark.UNCHANGED else ('candidate',))]
            require([(r['scene'], r['side'], r['workers'], r['repeat'], r['role']) for r in raw] == expected, 'ordinary paired order changed')
            check_intervals(raw, report)
            groups = [benchmark.reduce_group(scene, side, workers, [r for r in raw if (r['scene'], r['side'], r['workers']) == (scene, side, workers)])
                      for scene in benchmark.UNCHANGED + benchmark.NEW for side in (512, 1024, 2048) for workers in (1, 4)]
            require(groups == report['groups'], 'ordinary raw reduction differs')
            parity = [{'scene': scene, 'side': side, 'pass': len({r['final_tuple_digest'] for r in raw if r['role'] == 'candidate' and r['scene'] == scene and r['side'] == side}) == 1}
                      for scene in benchmark.UNCHANGED + benchmark.NEW for side in (512, 1024, 2048)]
            require(parity == report['candidate_worker_parity'], 'ordinary worker parity differs')
            unchanged = [g for g in groups if g['unchanged_default_workload']]
            hard_pass = (all(g['median_throughput_gate_pass'] and g['tuple_identity_pass'] for g in unchanged)
                         and all(p['pass'] for p in parity) and all(g[role]['deterministic_repeat_digests'] for g in groups for role in ('baseline', 'candidate') if role in g))
            require(report['mandatory_numeric_and_identity_gates_pass'] is hard_pass,
                    'reported original enforced median/identity gate differs')
            passed = hard_pass and not any(g['tail_review_required'] for g in unchanged)
            require(execution['ordinary_thresholds_passed'] is passed, 'reported ordinary admission differs')
            builds = json.loads(z.read('ordinary/native-builds.json'))
            sources = json.loads(z.read('ordinary/source-inputs.json'))
            apparatus = 'native/bench/material_renaissance.cpp'
            require(git_bytes(args.source, apparatus) == (root / apparatus).read_bytes(), 'ordinary registered native apparatus changed')
            for role, ref in (('control', benchmark.BASELINE_SOURCE), ('candidate', args.source)):
                build, source = builds[role], sources[role]
                expected_inputs = custody.committed_inputs(root, ref)
                require(build['source'] == source and source['commit'] == ref and source['dirty'] is False and source['inputs'] == expected_inputs, 'ordinary source inventory differs')
                require(source['tree'] == subprocess.check_output(['git', 'rev-parse', ref + '^{tree}'], cwd=root).decode().strip() and source['native_inputs_sha256'] == sha(json.dumps(expected_inputs, sort_keys=True).encode()), 'ordinary tree identity differs')
                for name, expected_hash in expected_inputs.items():
                    require(sha(z.read('ordinary/sources/' + role + '/' + name)) == expected_hash, 'ordinary source bytes differ')
                require(z.read('ordinary/sources/' + role + '/' + apparatus) == git_bytes(args.source, apparatus), 'ordinary compiled apparatus differs')
                binary_hash = sha(z.read('ordinary/material-' + role))
                require(binary_hash == build['binary_sha256'] == report['executables']['baseline' if role == 'control' else 'candidate']['sha256'], 'ordinary executable differs')
                measured_path = report['executables']['baseline' if role == 'control' else 'candidate']['path']
                ordinary_root = str(PurePosixPath(measured_path).parent)
                stage = ordinary_root + '/sources/' + role
                expected_command = ['/usr/bin/g++-13', '-std=c++20', '-O2', '-pthread', '-I', stage + '/native/include',
                                    *[stage + '/native/src/' + name + '.cpp' for name in compare.CORE], stage + '/' + apparatus, '-o', measured_path]
                require(build['command'] == build['process']['command'] == expected_command and build['process']['returncode'] == 0 and build['process']['timeout_seconds'] == 1800, 'ordinary compile receipt differs')
                require(sha(z.read('ordinary/' + role + '-build.log')) == build['process']['log_sha256'] and sha(z.read('ordinary/compiler-version.log')) == build['compiler_process']['log_sha256'], 'ordinary compiler logs differ')
                require('13.' in build['compiler'].splitlines()[0], 'registered GCC13 compiler changed')
            require(sources['apparatus_sha256'] == sha(git_bytes(args.source, apparatus)) and sources['apparatus_path'] == apparatus, 'apparatus receipt differs')
            for name, local_name, limit in (('ordinary', 'ordinary/execution.log', 3600), ('mature', 'mature.log', 10800)):
                process = execution['processes'][name]
                # The original --enforce driver naturally returns 1 on a
                # complete failed median/identity population. Preserve that
                # failed observation rather than refusing to read its bytes.
                expected_exit = 1 if name == 'ordinary' and not hard_pass else 0
                require(type(process['returncode']) is int and process['returncode'] == expected_exit
                        and not process.get('timed_out') and process['timeout_seconds'] == limit
                        and sha(z.read(local_name)) == process['log_sha256'],
                        'controller process or original watchdog differs')
            item['ordinary'] = {'status': 'passed' if passed else 'failed', 'native_processes': len(raw), 'raw_intervals': sum(len(r['tick_ms']) for r in raw),
                                'report_sha256': sha(z.read('ordinary/performance.json')), 'raw_runs_sha256': sha(z.read('ordinary/performance.runs.jsonl')),
                                'groups': groups, 'candidate_worker_parity': parity, 'minimum_retention': min(g['throughput_retention'] for g in unchanged),
                                'maximum_p95_ratio': max(g['p95_tail_ratio'] for g in unchanged), 'maximum_p99_ratio': max(g['p99_tail_ratio'] for g in unchanged),
                                'original_enforced_median_identity_gate_pass': hard_pass,
                                'original_controller_natural_exit_code': execution['processes']['ordinary']['returncode'],
                                'all_actual_source_binary_compilation_and_execution_bytes_verified': True}
            with tempfile.TemporaryDirectory(prefix='megaflora008-amd-reader-') as td:
                directory = Path(td)
                for name in names:
                    if name.startswith('mature/') and not name.endswith('/'):
                        target = directory / name
                        target.parent.mkdir(parents=True, exist_ok=True)
                        target.write_bytes(z.read(name))
                original = json.loads((directory / 'mature/report.json').read_text())
                require(original['cases'] == ['botanical-rested-cut-recovery-2048x1024'] and original['workers'] == [1, 2, 4, 6] and original['abba_blocks'] == 1 and original['native_budget_seconds'] == 600, 'mature population changed')
                reduced = review.review(directory / 'mature/report.json', root, args.source)
                mature_groups = []
                total_ticks = 0
                for old, group in zip(original['groups'], reduced['groups']):
                    for key in ('qualified_comparison', 'equal_visited_work', 'failures', 'speedups', 'damage_speedups'):
                        require(old[key] == group[key], 'mature raw comparison differs: ' + key)
                    for old_run, run in zip(old['runs'], group['runs']):
                        require({k:v for k,v in old_run['result'].items() if k != 'directory'} == {k:v for k,v in run['result'].items() if k != 'directory'}, 'mature phase reduction differs')
                        total_ticks += run['result']['summary']['completed_ticks']
                        process = run['process']
                        binary = reduced['builds'][run['role']]
                        require(process['command'][0] == binary['processes'][-1]['command'][-1] and sha((directory / 'mature/build' / run['role'] / 'megaflora-scale').read_bytes()) == binary['binary_sha256'], 'mature measured binary differs')
                        expected_output = str(PurePosixPath(process['command'][0]).parents[2] / 'runs' / (group['case'] + '-w' + str(group['workers'])) / (str(run['sequence']) + '-' + run['role']))
                        require(process['command'][1] == expected_output and process['timeout_seconds'] == 1800, 'mature output path or process watchdog differs')
                    mature_groups.append({k:v for k,v in group.items() if k != 'runs'})
                for role, ref in (('control', custody.BASE), ('candidate', args.source)):
                    build = reduced['builds'][role]
                    require(build['flags'] == compare.compiler_flags(False, False, []) and build['static_msvc_runtime'] is False, 'mature compilation flags differ')
                    binary_path = build['processes'][-1]['command'][-1]
                    destination = str(PurePosixPath(binary_path).parent)
                    objects = [destination + '/' + name + '.o' for name in compare.CORE]
                    expected_commands = [['/usr/bin/g++-13', *build['flags'], '-c', 'native/src/' + name + '.cpp', '-o', obj] for name, obj in zip(compare.CORE, objects)]
                    expected_commands.append(['/usr/bin/g++-13', *build['flags'], 'native/bench/megaflora_scale.cpp', *objects, '-o', binary_path])
                    require([p['command'] for p in build['processes']] == expected_commands, 'mature complete compilation arguments differ')
                    for process in build['processes']:
                        require(process['timeout_seconds'] == 1800 and sha((directory / 'mature/build' / role / Path(process['log']).name).read_bytes()) == process['log_sha256'], 'mature original compilation log differs')
                    for name, digest in reduced['source_inputs'][role]['inputs'].items():
                        require(sha((directory / 'mature/sources' / role / name).read_bytes()) == digest, 'mature staged source bytes differ')
                item['mature'] = {'status': original['status'], 'native_processes': sum(len(g['runs']) for g in original['groups']), 'raw_tick_rows': total_ticks,
                                  'report_sha256': sha(z.read('mature/report.json')), 'groups': mature_groups, 'worker_parity': reduced['worker_parity'],
                                  'all_actual_source_binary_compilation_execution_and_raw_ledger_bytes_verified': True,
                                  'original_600_second_native_budget': True, 'registered_95_percent_gate_evaluated': original['registered_95_percent_gate_evaluated']}
                item['mature']['original_additional_rest_gate'] = registered_mature_screen(publication_bytes, reduced, args.source)
            item['status'] = 'passed' if passed and original['status'] == 'passed' and item['mature']['original_additional_rest_gate']['result']['status'] == 'passed' else 'failed'
            require(execution['status'] == ('completed' if passed and original['status'] == 'passed' else 'failed'),
                    'producer completion status differs from actual original predicates')
    status, adverse = cohort_status(allocations)
    result = {'schema': 'cybersand.megaflora008.independent-original-amd-cohort.v2', 'source_commit': args.source, 'source_tree': source_tree,
              'independent_reader_sha256': sha(Path(__file__).read_bytes()),
              'run_id': args.run_id, 'run_attempt': 1, 'allocations': allocations, 'all_four_allocations_accounted': True,
              'supported_allocation_count': sum(a['host_screen']['supported_host'] for a in allocations),
              'status': status, 'original_adverse_7763_four_cpu_configurations_passed': adverse,
              'execution_repeated_by_reader': False, 'other_source_failures_erased': False, 'selected_baseline_causal_failure_erased': False,
              'performance_reusable_for_different_native_implementation': False, 'physical_owner_acceptance': False}
    require(not args.output.exists(), 'choose a fresh immutable output')
    args.output.write_text(json.dumps(result, indent=2) + '\n')
    print(result['status'], result['supported_allocation_count'], 'supported allocations')


if __name__ == '__main__':
    main()
