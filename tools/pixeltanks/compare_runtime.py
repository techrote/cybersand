#!/usr/bin/env python3
"""Source-bound Genesis/Mechanogenesis ordinary-runtime comparison.

The identical external GDScript observes each project without backporting product
changes. Use --development-unqualified explicitly for an unreceipted local build.
"""
from __future__ import annotations
import argparse
import hashlib
import itertools
import json
import math
import os
from pathlib import Path
import platform
import re
import signal
import statistics
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
SCRIPT = Path(__file__).with_suffix('.gd')
GENESIS = '0d33fd5cf9f9712f3e9b56de972a3df4680d7bb8'
VERSION = '4.7.stable.official.5b4e0cb0f'
RAPIER_LINUX = '566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a'
NATIVE_SUFFIXES = {'.c', '.cc', '.cpp', '.cxx', '.h', '.hh', '.hpp', '.hxx', '.inc', '.inl', '.tpp'}
PROJECT_SUFFIXES = {'.gd', '.gdshader', '.tscn', '.tres', '.gdextension', '.godot', '.json'}
RESOURCE_SUFFIXES = {'.png', '.jpg', '.jpeg', '.webp', '.svg', '.wav', '.ogg', '.mp3', '.ttf', '.otf', '.res', '.uid', '.import'}
NATIVE = {'linux': 'godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so',
          'windows': 'godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll'}
RAPIER = {'linux': 'godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so',
          'windows': 'godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll'}
SCENES = {'flat': ('suspension', [1024, 512]), 'proving': ('suspension', [1024, 512]),
          'traverse': ('traverse', [8192, 1024])}
MARKER = 'PIXELTANKS_COMPARISON_RESULT '
DIAGNOSTIC = re.compile(r'^(?:SCRIPT ERROR:|ERROR:|.*(?:Parse Error:|Compile Error:))', re.M)


def sha(path, canonical=False):
    data = Path(path).read_bytes()
    return hashlib.sha256(data.replace(b'\r\n', b'\n') if canonical else data).hexdigest()


def write(path, value):
    Path(path).write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + '\n', encoding='utf-8')


def git(root, *args):
    return subprocess.check_output(['git', '-C', str(root), *args], text=True, timeout=60).strip()


def owned_source(name):
    path = Path(name)
    if any(name.startswith(prefix + '/') for prefix in ('native/include', 'native/src', 'godot/native_extension', 'native/experiments/terramechanics')):
        if path.suffix in NATIVE_SUFFIXES: return True
    return name.startswith('godot/') and '.godot' not in path.parts and path.suffix in PROJECT_SUFFIXES | RESOURCE_SUFFIXES


def snapshot(root, target):
    native, project = {}, {}
    tracked = set(git(root, 'ls-files').splitlines())
    for directory in ('native/include', 'native/src', 'godot/native_extension', 'native/experiments/terramechanics'):
        for path in sorted((root / directory).rglob('*')):
            if path.is_file() and path.suffix in NATIVE_SUFFIXES:
                native[path.relative_to(root).as_posix()] = sha(path, True)
    for path in sorted((root / 'godot').rglob('*')):
        relative = path.relative_to(root)
        if path.is_file() and '.godot' not in relative.parts and path.suffix in PROJECT_SUFFIXES | RESOURCE_SUFFIXES:
            # Godot creates missing sidecars at import. Existing tracked
            # sidecars are source inputs; new generated ones are import output.
            if path.suffix in {'.uid', '.import'} and relative.as_posix() not in tracked: continue
            project[relative.as_posix()] = sha(path, path.suffix in PROJECT_SUFFIXES)
    inputs = {**native, **project}
    changed = set(git(root, 'diff', '--name-only', 'HEAD', '--', 'native', 'godot').splitlines())
    return {'root': str(root), 'commit': git(root, 'rev-parse', 'HEAD'), 'tree': git(root, 'rev-parse', 'HEAD^{tree}'),
            'native_inputs': native, 'project_inputs': project,
            'uncommitted_inputs': sorted(name for name in changed if owned_source(name)), 'untracked_inputs': sorted(set(inputs) - tracked),
            'native_sha256': sha(root / NATIVE[target]), 'rapier_sha256': sha(root / RAPIER[target]),
            'input_inventory_sha256': hashlib.sha256(json.dumps(inputs, sort_keys=True).encode()).hexdigest()}


def verify_native(root, identity, receipt, target, development):
    if receipt is None:
        if not development:
            raise ValueError('Native candidate receipts are mandatory in source-qualified mode')
        return {'verified': False, 'status': 'unqualified-development-binary'}
    receipt = (receipt / 'actor-candidate.json' if receipt.is_dir() else receipt).resolve(strict=True)
    value = json.loads(receipt.read_text(encoding='utf-8'))
    if (value.get('kind') != 'workbench-actor-native-candidate' or value.get('platform') != target
            or value.get('artifact') != NATIVE[target] or value.get('source_inputs') != identity['native_inputs']
            or value.get('sha256') != identity['native_sha256']
            or value.get('size') != (root / NATIVE[target]).stat().st_size):
        raise ValueError('Native binary / complete compiled-input inventory differs from receipt: ' + str(root))
    return {'verified': True, 'status': 'exact-compiled-inputs-and-binary-verified', 'receipt': str(receipt),
            'receipt_sha256': sha(receipt), 'native_build_source_commit': value.get('source_commit'),
            'runtime_project_commit': identity['commit'], 'source_input_count': len(identity['native_inputs']),
            'toolchain': value.get('toolchain'), 'producer_execution_note': value.get('execution'),
            'scope': 'Compiled inputs and bytes verified; GDScript independently inventoried. Prior platform qualification is separate.'}


def verify_rapier(root, identity, target):
    path = root / f'godot/addons/godot-rapier2d/runtime-provenance.{target}.json'
    value = json.loads(path.read_text(encoding='utf-8'))
    build = value.get('build_record', {}).get('build_inputs', {})
    if (value.get('sha256') != identity['rapier_sha256']
            or value.get('status') != 'source-matched-cooperative-bvh-backport'
            or build.get('addon_tag') != 'v0.35.2' or build.get('crate_version') != '0.35.1'
            or (target == 'linux' and identity['rapier_sha256'] != RAPIER_LINUX)):
        raise ValueError('Selected repaired Rapier identity differs: ' + str(root))
    return {'sha256': identity['rapier_sha256'], 'provenance_sha256': sha(path),
            'addon_tag': build['addon_tag'], 'rapier_version': build['crate_version'], 'build_commit': value.get('build_commit')}


def distribution(values):
    if not values:
        return None
    ordered = sorted(values)
    return {'count': len(values), 'median': statistics.median(ordered), 'mean': statistics.fmean(ordered),
            'p95': ordered[max(0, math.ceil(len(ordered) * .95) - 1)],
            'p99': ordered[max(0, math.ceil(len(ordered) * .99) - 1)], 'max': ordered[-1]}


def rss_bytes(process):
    try:
        if sys.platform.startswith('linux'):
            text = Path(f'/proc/{process.pid}/status').read_text()
            value = re.search(r'^VmRSS:\s+(\d+)\s+kB$', text, re.M)
            return int(value.group(1)) * 1024 if value else None
        if os.name == 'nt':
            import ctypes
            from ctypes import wintypes
            class MemoryCounters(ctypes.Structure):
                _fields_ = [('cb', wintypes.DWORD), ('PageFaultCount', wintypes.DWORD)] + [
                    (key, ctypes.c_size_t) for key in ('PeakWorkingSetSize', 'WorkingSetSize', 'QuotaPeakPagedPoolUsage',
                     'QuotaPagedPoolUsage', 'QuotaPeakNonPagedPoolUsage', 'QuotaNonPagedPoolUsage', 'PagefileUsage', 'PeakPagefileUsage')]
            value = MemoryCounters()
            value.cb = ctypes.sizeof(value)
            function = ctypes.windll.psapi.GetProcessMemoryInfo
            function.argtypes = [wintypes.HANDLE, ctypes.POINTER(MemoryCounters), wintypes.DWORD]
            function.restype = wintypes.BOOL
            if function(wintypes.HANDLE(process._handle), ctypes.byref(value), value.cb):
                return int(value.WorkingSetSize)
    except (OSError, ValueError, ProcessLookupError):
        pass
    return None


def stop(process):
    if process.poll() is not None:
        return
    process.terminate() if os.name == 'nt' else os.killpg(process.pid, signal.SIGTERM)
    try:
        process.wait(timeout=5)
    except subprocess.TimeoutExpired:
        process.kill() if os.name == 'nt' else os.killpg(process.pid, signal.SIGKILL)
        process.wait(timeout=10)


def run_process(command, directory, env, timeout, phase=None):
    log, started, peak, samples, phases = directory / 'process.log', time.monotonic(), 0, 0, {}
    timed_out = False
    with log.open('w', encoding='utf-8') as output:
        process = subprocess.Popen(command, cwd=directory, stdout=output, stderr=subprocess.STDOUT,
                                   env=env, start_new_session=os.name != 'nt')
        try:
            while process.poll() is None:
                rss = rss_bytes(process)
                current = phase.read_text(encoding='utf-8').strip() or 'transition' if phase and phase.exists() else 'startup'
                if rss is not None:
                    peak, samples = max(peak, rss), samples + 1
                    row = phases.setdefault(current, {'peak_rss_bytes': 0, 'samples': 0})
                    row['peak_rss_bytes'], row['samples'] = max(row['peak_rss_bytes'], rss), row['samples'] + 1
                if time.monotonic() - started >= timeout:
                    timed_out = True
                    stop(process)
                    break
                time.sleep(.05)
        finally:
            stop(process)
    text = log.read_text(encoding='utf-8', errors='replace')
    return {'command': command, 'returncode': process.returncode, 'timed_out': timed_out,
            'natural_completion': not timed_out and process.returncode == 0, 'process_wall_seconds': time.monotonic() - started,
            'log': str(log), 'log_sha256': sha(log), 'diagnostics': DIAGNOSTIC.findall(text),
            'process_rss_peak_bytes': peak or None, 'rss_samples': samples, 'rss_sample_interval_seconds': .05,
            'rss_phases': phases, 'rss_scope': 'Sampled process resident/working set includes native and Rapier; peaks may fall between samples. Godot allocator separately labelled.'}


def environment(profile):
    profile.mkdir(parents=True, exist_ok=True)
    result = dict(os.environ, GODOT_SILENCE_ROOT_WARNING='1')
    for key in ('APPDATA', 'LOCALAPPDATA', 'XDG_DATA_HOME', 'XDG_CONFIG_HOME', 'XDG_CACHE_HOME'):
        result[key] = str(profile)
    return result


def summarize_case(row, spec):
    errors = []
    output = Path(row['log']).read_text(encoding='utf-8', errors='replace')
    markers = [json.loads(line[len(MARKER):]) for line in output.splitlines() if line.startswith(MARKER)]
    path = Path(spec['output'])
    if not row['natural_completion'] or row['diagnostics']:
        errors.append('Engine failed, timed out, or emitted an error diagnostic')
    if len(markers) != 1 or markers[0].get('completed') is not True or markers[0].get('case_id') != spec['case_id']:
        errors.append('Missing or inconsistent explicit completion marker')
    if not path.exists():
        row.update(status='failed', errors=errors + ['No case receipt'])
        return
    value = json.loads(path.read_text(encoding='utf-8'))
    expected = {owner: spec['steps'] for owner in ('native', 'rapier', 'semantic')}
    if (value.get('schema') != 'cybersand-pixeltanks-comparison-case-v1' or value.get('completed') is not True
            or value.get('status') != 'passed' or value.get('spec') != spec
            or value.get('measured_counts') != expected or value.get('failures') != []):
        errors.append('Incomplete or failed case receipt / independent progress counts')
    if markers and markers[0].get('counts') != value.get('measured_counts', {}):
        errors.append('Log marker and saved progress receipt disagree')
    series = value.get('samples', {})
    if len(series.get('full_call_ms', [])) != spec['steps']:
        errors.append('Timing sample count differs from completed work')
    stages = {key: distribution(values) for key, values in series.items() if key.endswith('_ms')}
    wall = float(value.get('measurement_wall_ms', 0)) / 1000
    row.update(status='failed' if errors else 'passed', errors=errors, report=str(path), report_sha256=sha(path),
               stages_ms=stages, measured_wall_seconds=wall,
               measured_progress_per_second={key: count / wall for key, count in value.get('measured_counts', {}).items()} if wall > 0 else {})
    for key in ('measured_counts', 'cold', 'initial_material_sha256', 'authored_primary_spawn', 'spawn_positions', 'motion', 'warnings',
                'initial_population', 'final_population', 'memory', 'headless'):
        row[key] = value.get(key)


def pair_results(rows):
    groups, pairs = {}, []
    for row in rows:
        groups.setdefault(row['pair_id'], {})[row['variant']] = row
    for key, members in groups.items():
        errors, changes = [], {}
        if set(members) != {'genesis', 'mechanogenesis'}:
            pairs.append({'pair_id': key, 'comparable': False, 'reasons': ['Missing variant']})
            continue
        baseline, candidate = members['genesis'], members['mechanogenesis']
        for field in ('initial_material_sha256', 'authored_primary_spawn', 'spawn_positions', 'measured_counts'):
            if baseline.get(field) != candidate.get(field): errors.append('Different ' + field)
        if any(row.get('status') != 'passed' for row in members.values()):
            errors.append('A variant did not complete its physical workload')
        if not errors:
            for stage, original in baseline['stages_ms'].items():
                changed = candidate['stages_ms'].get(stage)
                if original is None or changed is None or stage == 'step_ms': continue
                changes[stage] = {metric: {'genesis': original[metric], 'mechanogenesis': changed[metric],
                                          'change_percent': 100 * (changed[metric] / original[metric] - 1) if original[metric] else None}
                                  for metric in ('median', 'p95', 'p99', 'max')}
        pairs.append({'pair_id': key, 'comparable': not errors, 'reasons': errors, 'stage_changes': changes,
                      'traversal_warnings': {name: row.get('warnings') or [] for name, row in members.items()},
                      'motion': {name: row.get('motion') for name, row in members.items()}})
    return pairs


def markdown(report):
    qualified = 'Source-bound runtime comparison.' if report['source_qualified'] else 'Unqualified development observation.'
    lines = ['# PixelTanks generation comparison', '', f"Status: **{report['status']}**. {qualified}", '',
             'The same neutral observer calls each ordinary runtime. Genesis uses original sampled traction; '
             'Mechanogenesis uses selected raycast traction and native regional soil. This compares complete generations, '
             'including changed work and mechanics. One machine is controlled; the remaining fleet is unattended.', '',
             'Times include the entire synchronous `runtime.step` call. Measured wall progress also includes scheduled '
             '512 × 288 crop updates, observer bookkeeping and periodic event-loop service. Renderer FPS and owner GPU '
             'performance are unmeasured. The old internal `step_ms` stops earlier and is not the matched full-call metric.', '',
             '| Case | Comparable | Genesis full call median / p95 / p99 ms | Mechanogenesis full call median / p95 / p99 ms | Median change |',
             '| --- | --- | ---: | ---: | ---: |']
    for pair in report.get('pairs', []):
        stage = pair.get('stage_changes', {}).get('full_call_ms')
        if stage and pair['comparable']:
            old = ' / '.join(f"{stage[k]['genesis']:.3f}" for k in ('median', 'p95', 'p99'))
            new = ' / '.join(f"{stage[k]['mechanogenesis']:.3f}" for k in ('median', 'p95', 'p99'))
            change = stage['median']['change_percent']
            lines.append(f"| {pair['pair_id']} | yes | {old} | {new} | {change:+.1f}% |")
        else:
            lines.append(f"| {pair['pair_id']} | no: {', '.join(pair['reasons'])} | — | — | — |")
    warnings = [(p['pair_id'], name, warning) for p in report.get('pairs', [])
                for name, values in p.get('traversal_warnings', {}).items() for warning in values]
    if warnings:
        lines += ['', '## Retained traversal limits', '']
        lines += [f'- {case}, {name}: {warning}' for case, name, warning in warnings]
    lines += ['', 'Stage distributions, independent native/Rapier/semantic counts, material fingerprints, actual body '
              'masses and poses, cold activation/spawn cost, sampled process RSS by phase, source manifests, logs '
              'and failed cases are retained beside this report. No physical owner acceptance is implied.', '']
    return '\n'.join(lines)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', type=Path, required=True)
    parser.add_argument('--baseline', type=Path, required=True)
    parser.add_argument('--candidate', type=Path, default=ROOT)
    parser.add_argument('--baseline-receipt', type=Path)
    parser.add_argument('--candidate-receipt', type=Path)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--scene', action='append', choices=tuple(SCENES))
    parser.add_argument('--machines', type=int, action='append', choices=(1, 2, 4))
    parser.add_argument('--mode', action='append', choices=('idle', 'drive', 'loaded_drive'))
    parser.add_argument('--steps', type=int, default=600)
    parser.add_argument('--settle-steps', type=int, default=180)
    parser.add_argument('--warmup-steps', type=int, default=30)
    parser.add_argument('--workers', type=int, default=1, choices=range(1, 9))
    parser.add_argument('--drive', type=float, default=.65)
    parser.add_argument('--crop-every', type=int, default=4)
    parser.add_argument('--repeat', type=int, default=1)
    parser.add_argument('--timeout', type=int, default=900)
    parser.add_argument('--skip-import', action='store_true')
    parser.add_argument('--development-unqualified', action='store_true')
    args = parser.parse_args()
    if min(args.steps, args.settle_steps, args.repeat, args.timeout) < 1 or min(args.warmup_steps, args.crop_every) < 0:
        parser.error('Positive steps/settle/repeat/timeout and nonnegative warmup/crop interval required')
    if not math.isfinite(args.drive) or not 0 < args.drive <= 1:
        parser.error('Drive demand must be finite and in (0, 1]')
    for values in (args.scene, args.machines, args.mode):
        if values and len(values) != len(set(values)): parser.error('Duplicate workload selector')
    target = 'windows' if os.name == 'nt' else 'linux'
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    report = {'schema': 'cybersand-pixeltanks-runtime-comparison-v1', 'status': 'running', 'completed': False,
              'source_qualified': False, 'qualification_mode': 'development' if args.development_unqualified else 'source-qualified', 'physical_owner_acceptance': False,
              'host': {'platform': platform.platform(), 'machine': platform.machine(), 'processor': platform.processor(),
                       'logical_cpu_count': os.cpu_count(), 'load_average_at_start': os.getloadavg() if hasattr(os, 'getloadavg') else None},
              'limitations': ['Shared hosted CPU; no owner GPU or rendering FPS evidence.',
                              'Changed traction architecture and native soil work are intentional generation differences.',
                              'Loaded cases use actual authored ballast, not an excavation cargo lifecycle.',
                              'Initial material IDs are fingerprinted; state/temperature remain authored defaults and are not separately compared.',
                              'Old internal step_ms excludes observation/history; external full_call_ms is the matched metric.'],
              'variants': {}, 'imports': [], 'results': [], 'pairs': [], 'errors': []}
    summary = output / 'comparison.json'
    write(summary, report)
    try:
        engine = args.godot.resolve(strict=True)
        version = subprocess.check_output([str(engine), '--version'], text=True, timeout=30).strip()
        if version != VERSION: raise ValueError('Pinned Godot version differs: ' + version)
        report['engine'] = {'path': str(engine), 'version': version, 'sha256': sha(engine)}
        report['observer'] = {'python_sha256': sha(__file__), 'gdscript_sha256': sha(SCRIPT), 'path': str(SCRIPT)}
        roots = {'genesis': args.baseline.resolve(strict=True), 'mechanogenesis': args.candidate.resolve(strict=True)}
        receipts = {'genesis': args.baseline_receipt, 'mechanogenesis': args.candidate_receipt}
        before = {}
        for name, root in roots.items():
            identity = snapshot(root, target)
            if name == 'genesis' and identity['commit'] != GENESIS: raise ValueError('Original Genesis checkpoint differs')
            if not args.development_unqualified and (identity['uncommitted_inputs'] or identity['untracked_inputs']):
                raise ValueError('Uncommitted product inputs in source-qualified mode: ' + name)
            before[name] = identity
            write(output / f'{name}-source-before.json', identity)
            report['variants'][name] = {'commit': identity['commit'], 'input_inventory_sha256': identity['input_inventory_sha256'],
                                       'native': verify_native(root, identity, receipts[name], target, args.development_unqualified),
                                       'rapier': verify_rapier(root, identity, target)}
            if receipts[name] is not None:
                original = receipts[name] / 'actor-candidate.json' if receipts[name].is_dir() else receipts[name]
                retained = output / f'{name}-native-producer-receipt.json'
                retained.write_bytes(original.read_bytes())
                if sha(retained) != report['variants'][name]['native']['receipt_sha256']:
                    raise ValueError('Native producer receipt changed while retaining evidence: ' + name)
                report['variants'][name]['native']['retained_receipt'] = retained.name
        if before['genesis']['rapier_sha256'] != before['mechanogenesis']['rapier_sha256']:
            raise ValueError('Projects do not use identical repaired Rapier bytes')
        report['source_qualified'] = not args.development_unqualified
        write(summary, report)
        if not args.skip_import:
            for name, root in roots.items():
                directory = output / f'import-{name}'
                directory.mkdir()
                command = [str(engine), '--headless', '--path', str(root / 'godot'), '--editor', '--quit']
                row = run_process(command, directory, environment(directory / 'profile'), args.timeout)
                row['variant'] = name
                report['imports'].append(row)
                write(summary, report)
                if not row['natural_completion'] or row['diagnostics']: raise ValueError('Project import failed: ' + name)
        combinations = list(itertools.product(args.scene or SCENES, args.machines or [1, 2, 4],
                                              args.mode or ['idle', 'drive', 'loaded_drive'], range(args.repeat)))
        for sequence, (scene, machines, mode, repeat) in enumerate(combinations):
            pair_id = f'{scene}-{machines}-{mode}-r{repeat + 1}'
            order = ['genesis', 'mechanogenesis'] if sequence % 2 == 0 else ['mechanogenesis', 'genesis']
            for name in order:
                case_id = pair_id + '-' + name
                directory = output / case_id
                directory.mkdir()
                env_id, extent = SCENES[scene]
                spec = {'case_id': case_id, 'variant': name, 'scene': scene, 'environment': env_id, 'extent': extent,
                        'machines': machines, 'mode': mode, 'steps': args.steps, 'settle_steps': args.settle_steps,
                        'warmup_steps': args.warmup_steps, 'workers': args.workers, 'drive': args.drive, 'crop_every': args.crop_every,
                        'architecture': 'sampled' if name == 'genesis' else 'raycast_virtual',
                        'phase_file': str(directory / 'phase.txt'), 'output': str(directory / 'case.json')}
                config = directory / 'configuration.json'
                write(config, spec)
                env = environment(directory / 'profile')
                env.update(CYBERSAND_COMPARISON_CONFIG=str(config), CYBERSAND_COMPARISON_REPORT=spec['output'])
                command = [str(engine), '--headless', '--path', str(roots[name] / 'godot'), '--script', str(SCRIPT)]
                row = run_process(command, directory, env, args.timeout, Path(spec['phase_file']))
                row.update(case_id=case_id, pair_id=pair_id, variant=name)
                try:
                    summarize_case(row, spec)
                except (OSError, ValueError, KeyError, TypeError) as error:
                    row.update(status='failed', errors=[str(error)])
                report['results'].append(row)
                report['pairs'] = pair_results(report['results'])
                write(summary, report)
                print(case_id, row['status'], row.get('measured_counts', {}), flush=True)
        for name, root in roots.items():
            after = snapshot(root, target)
            write(output / f'{name}-source-after.json', after)
            if any(after[key] != before[name][key] for key in ('input_inventory_sha256', 'native_sha256', 'rapier_sha256')):
                report['errors'].append('Source or runtime changed during comparison: ' + name)
                report['source_qualified'] = False
        if sha(SCRIPT) != report['observer']['gdscript_sha256'] or sha(__file__) != report['observer']['python_sha256']:
            report['errors'].append('Observer changed during comparison')
            report['source_qualified'] = False
        if sha(engine) != report['engine']['sha256']:
            report['errors'].append('Pinned engine changed during comparison')
            report['source_qualified'] = False
        if any('changed during comparison' in error for error in report['errors']):
            for pair in report['pairs']:
                pair['comparable'] = False
                pair['reasons'].append('Source or observer changed during campaign; raw timing retained without a source-bound comparison claim')
        if any(row.get('status') != 'passed' for row in report['results']) or any(not row['comparable'] for row in report['pairs']):
            report['errors'].append('At least one workload pair failed or was not comparable')
    except (OSError, ValueError, KeyError, subprocess.SubprocessError) as error:
        report['errors'].append(str(error))
    report['completed'] = True
    report['status'] = 'failed' if report['errors'] else 'passed'
    write(summary, report)
    (output / 'comparison.md').write_text(markdown(report), encoding='utf-8')
    print(str(summary), report['status'], flush=True)
    return 0 if report['status'] == 'passed' else 1


if __name__ == '__main__':
    raise SystemExit(main())
