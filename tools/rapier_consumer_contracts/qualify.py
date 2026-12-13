#!/usr/bin/env python3
"""Execute the complete isolated consumer research registry on authenticated runtimes.

Every case is an actual engine process. Expected refusals remain refusals; a
successful apparatus run cannot promote the donor or any missing capability.
"""
from __future__ import annotations

import argparse
import contextlib
import io
import json
import math
import os
from pathlib import Path, PurePosixPath
import platform
import re
import subprocess
import sys
import time

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / 'tools/rapier_production'))
import run_candidate_adversarial as admission
import native_runtime

# Loading the established application runner imports its synthesis helper as
# "qualify". This file deliberately uses a unique module identity when imported
# by tests, rather than replacing that helper or duplicating process custody.
import qualify_application as application
processes = application.qualify

REGISTRY = HERE / 'registry.json'
WORKFLOW = '.github/workflows/rapier-consumer-contracts.yml'
SCHEMA = 'cybersand.rapier-consumer-contracts.registry.v1'
ANSI = re.compile(r'\x1b\[[0-?]*[ -/]*[@-~]')
DIAGNOSTIC = re.compile(r'^\s*(?:SCRIPT ERROR:|ERROR:|FATAL:|WARNING:)')
ID = re.compile(r'[a-z][a-z0-9-]{0,79}')
MARKER = re.compile(r'[A-Z][A-Z0-9_]+')
DONOR_PREFIXES = (
    'godot/qualification/consumer_contracts/',
    'tools/rapier_consumer_contracts/',
    'docs/audits/rapier-production-admission-004/',
)


def write(path: Path, value: object) -> None:
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + '\n', encoding='utf-8')


def strict_loads(text: str) -> object:
    def pairs(values):
        result = {}
        for key, value in values:
            admission.require(key not in result, 'Duplicate terminal key: ' + key)
            result[key] = value
        return result

    def constant(value):
        raise ValueError('Nonfinite terminal value: ' + value)

    value = json.loads(text, object_pairs_hook=pairs, parse_constant=constant)
    json.dumps(value, allow_nan=False)
    return value


def validate_registry(value: object) -> dict:
    admission.require(isinstance(value, dict) and value.get('schema') == SCHEMA, 'Unknown consumer registry')
    admission.require(bool(admission.SHA1.fullmatch(value.get('production_base', ''))), 'Registry requires exact production base')
    admission.require(value.get('disposition') == 'Draft/HOLD' and value.get('physical_owner_acceptance') is False,
                      'Research registry cannot grant production admission')
    cases = value.get('cases')
    admission.require(isinstance(cases, list) and 1 <= len(cases) <= 32, 'Registry must contain a bounded nonempty population')
    ids, markers = set(), set()
    for row in cases:
        admission.require(isinstance(row, dict) and set(row) == {
            'id', 'script', 'marker', 'arguments', 'timeout_seconds', 'expected', 'array_lengths', 'classification'},
            'Malformed consumer row')
        name, marker = row['id'], row['marker']
        admission.require(isinstance(name, str) and ID.fullmatch(name) and name not in ids, 'Invalid or duplicate case identity')
        admission.require(isinstance(marker, str) and MARKER.fullmatch(marker) and marker not in markers,
                          'Invalid or duplicate terminal marker')
        ids.add(name); markers.add(marker)
        relative = row['script']
        admission.require(isinstance(relative, str) and '\\' not in relative and ':' not in relative, 'Invalid script path')
        path = PurePosixPath(relative)
        admission.require(not path.is_absolute() and '..' not in path.parts and path.as_posix() == relative
                          and path.suffix == '.gd' and relative.startswith(('tests/', 'qualification/consumer_contracts/')),
                          'Nonlocal or unselected fixture path')
        admission.require(type(row['timeout_seconds']) is int and 1 <= row['timeout_seconds'] <= 600,
                          'Case timeout must be bounded')
        admission.require(row['arguments'] in ([], ['--rapier-production-owned']), 'Unregistered engine user arguments')
        admission.require(isinstance(row['classification'], str) and bool(row['classification'].strip()), 'Missing capability scope')
        admission.require(isinstance(row['expected'], dict) and bool(row['expected'])
                          and 'ok' not in row['expected'] and 'failures' not in row['expected'], 'Missing mandatory terminal expectations')
        for key, expected in row['expected'].items():
            admission.require(isinstance(key, str) and type(expected) in (int, str, bool), 'Terminal expectations require scalar values')
            if key in ('checks', 'assertions'):
                admission.require(type(expected) is int and expected > 0, 'Assertion population must be a positive integer')
        admission.require(isinstance(row['array_lengths'], dict), 'Array populations must be explicit')
        for key, length in row['array_lengths'].items():
            admission.require(isinstance(key, str) and type(length) is int and length > 0, 'Invalid measured population')
    return value


def terminal_report(text: str, case: dict) -> dict:
    normalized = ANSI.sub('', text)
    prefix = case['marker'] + ' '
    rows = [line[len(prefix):] for line in normalized.splitlines() if line.startswith(prefix)]
    admission.require(len(rows) == 1, 'Expected exactly one terminal receipt for ' + case['id'])
    report = strict_loads(rows[0])
    admission.require(isinstance(report, dict) and report.get('ok') is True and report.get('failures') == [],
                      'Terminal receipt must affirm success with no failures')
    for key, expected in case['expected'].items():
        actual = report.get(key)
        admission.require(type(actual) is type(expected) and actual == expected, 'Changed terminal population or scope: ' + key)
    for key, length in case['array_lengths'].items():
        actual = report.get(key)
        admission.require(isinstance(actual, list) and len(actual) == length, 'Incomplete measured population: ' + key)
    return report


def diagnostics(text: str) -> list[str]:
    return [line for line in ANSI.sub('', text).splitlines() if DIAGNOSTIC.match(line)]


def source_custody() -> dict:
    result = application.source_custody()
    scopes = ('tools/rapier_consumer_contracts', WORKFLOW)
    admission.require(not admission.git(ROOT, 'diff', '--name-only', 'HEAD', '--', *scopes),
                      'Uncommitted consumer qualification source')
    untracked = admission.git(ROOT, 'ls-files', '--others', '--exclude-standard', '--', *scopes).splitlines()
    untracked = [path for path in untracked if '/__pycache__/' not in path and not path.endswith('.pyc')]
    admission.require(not untracked, 'Untracked consumer qualification source: ' + ', '.join(untracked))
    for relative in admission.git(ROOT, 'ls-files', '--', *scopes).splitlines():
        result['sha256'][relative] = admission.digest(ROOT / relative)
    result['file_count'] = len(result['sha256'])
    return result


def check_donor_boundary(registry: dict, head: str) -> dict:
    base = registry['production_base']
    admission.require(subprocess.run(['git', '-C', str(ROOT), 'merge-base', '--is-ancestor', base, head],
                                    capture_output=True).returncode == 0, 'Production freeze is not an ancestor')
    changed = admission.git(ROOT, 'diff', '--name-only', base, head).splitlines()
    admission.require(all(path == WORKFLOW or path.startswith(DONOR_PREFIXES) for path in changed),
                      'Consumer donor changes production files outside its isolated scope')
    return {'production_base': base, 'production_tree': admission.git(ROOT, 'rev-parse', base + '^{tree}'),
            'production_implementation_unchanged': True, 'donor_changed_paths': changed}


def execute_case(case: dict, command: list[str], output: Path, timeout: float, cwd: Path) -> dict:
    with contextlib.redirect_stdout(io.StringIO()):
        row = processes.execute(case['id'], command, output, timeout, case['marker'], cwd=cwd)
    text = (output / (case['id'] + '.log')).read_text(encoding='utf-8', errors='replace')
    row['diagnostics'] = diagnostics(text)
    row['capability_classification'] = case['classification']
    row['natural_completion'] = row.get('returncode') == 0 and row.get('joined') is True and not row.get('timed_out', False)
    try:
        row['terminal_report'] = terminal_report(text, case)
    except ValueError as error:
        row['terminal_error'] = str(error)
    row['status'] = 'pass' if row['natural_completion'] and not row['diagnostics'] and 'terminal_report' in row else 'fail'
    write(output / (case['id'] + '.process.json'), row)
    print(case['id'], row['status'], flush=True)
    return row


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', type=Path, required=True)
    parser.add_argument('--native-build', type=Path, required=True)
    parser.add_argument('--rapier-build', type=Path, required=True)
    parser.add_argument('--expected-source', required=True)
    parser.add_argument('--expected-build-source', required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--wall-budget', type=float, default=2400)
    args = parser.parse_args()
    if not math.isfinite(args.wall_budget) or args.wall_budget <= 0:
        parser.error('wall budget must be finite and positive')
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {'schema': 'cybersand.rapier-consumer-contracts.qualification.v1', 'ok': False, 'complete': False,
              'source': args.expected_source, 'disposition': 'Draft/HOLD', 'physical_owner_acceptance': False,
              'full_consumer_admission': False, 'actual_graphical_execution': False, 'synthetic_only_rows': 0,
              'actual_engine_registry': True, 'host': platform.platform(), 'rows': [], 'preparation': [],
              'wall_budget_seconds': args.wall_budget}
    path = out / 'consumer-qualification.json'
    deadline = time.monotonic() + args.wall_budget
    project = None
    initial_files = None
    def save(): write(path, report)
    def timeout(limit):
        remaining = deadline - time.monotonic()
        if remaining <= 1: raise TimeoutError('Consumer campaign exhausted its shared wall budget')
        return min(limit, remaining)
    try:
        save()
        admission.require(bool(admission.SHA1.fullmatch(args.expected_source)), 'Application source must be exact')
        admission.require(admission.git(ROOT, 'rev-parse', 'HEAD') == args.expected_source, 'Application source differs from requested commit')
        registry = validate_registry(admission.strict_json(REGISTRY))
        report['registry'] = registry
        report['registry_sha256'] = admission.digest(REGISTRY)
        report['required_cases'] = [case['id'] for case in registry['cases']]
        report['donor_boundary'] = check_donor_boundary(registry, args.expected_source)
        report['custody_before'] = source_custody()
        engine = args.godot.resolve(strict=True)
        version = subprocess.check_output([str(engine), '--version'], text=True, timeout=timeout(30)).strip()
        admission.require(version == '4.7.stable.official.5b4e0cb0f', 'Engine version differs from selected release')
        report['engine'] = {'path': str(engine), 'version': version, 'sha256': admission.digest(engine)}
        report['backend'] = admission.verify_build(ROOT, args.rapier_build.resolve(), args.expected_build_source, engine)
        admission.require(report['backend']['variant'] == 'production-repair', 'Consumer registry requires the selected production backend')
        target = 'windows' if os.name == 'nt' else 'linux'
        report['native'] = native_runtime.verify(ROOT, args.native_build.resolve(), target)
        admission.require(report['native']['manifest']['source_commit'] == args.expected_build_source,
                          'Native and backend build source identities differ')
        project, runtime = application.stage_project(out, report['backend'], report['native'])
        report['staged_runtimes'] = runtime
        initial_files = application.inventory(project)
        report['initial_project_files'] = initial_files
        cwd = out / 'unrelated working directory'
        cwd.mkdir()
        base = [str(engine), '--headless', '--audio-driver', 'Dummy', '--path', str(project)]
        imported = processes.execute('import', base + ['--editor', '--quit'], out, timeout(600), cwd=cwd)
        imported['diagnostics'] = diagnostics((out / 'import.log').read_text(encoding='utf-8', errors='replace'))
        if imported['diagnostics']: imported['status'] = 'fail'
        write(out / 'import.process.json', imported)
        report['preparation'].append(imported)
        save()
        admission.require(imported['status'] == 'pass', 'Ordinary staged project import failed')
        for case in registry['cases']:
            fixture = project / case['script']
            admission.require(fixture.is_file(), 'Missing staged fixture: ' + case['script'])
            command = base + ['--script', 'res://' + case['script']]
            if case['arguments']: command.extend(['--', *case['arguments']])
            row = execute_case(case, command, out, timeout(case['timeout_seconds']), cwd)
            row['fixture_sha256'] = admission.digest(fixture)
            report['rows'].append(row)
            save()
        report['complete'] = [row['label'] for row in report['rows']] == report['required_cases']
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        report['error'] = type(error).__name__ + ': ' + str(error)
    finally:
        try:
            if project is not None and initial_files is not None:
                final_files = application.inventory(project)
                changed = [relative for relative, digest in initial_files.items() if final_files.get(relative) != digest]
                report['immutable_project_changes'] = changed
                report['new_project_files'] = sorted(set(final_files) - set(initial_files))
                admission.require(all(relative.endswith(('.uid', '.import')) for relative in report['new_project_files']),
                                  'Unexpected new non-cache project payload')
                admission.require(not changed, 'Original staged payload changed during execution')
            if 'custody_before' in report:
                report['custody_after'] = source_custody()
                admission.require(report['custody_after']['head'] == report['custody_before']['head']
                                  and report['custody_after']['sha256'] == report['custody_before']['sha256'],
                                  'Application or qualification source changed during execution')
        except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
            report['final_custody_error'] = type(error).__name__ + ': ' + str(error)
        report['ok'] = (report['complete'] and not report.get('error') and not report.get('final_custody_error')
                        and all(row['status'] == 'pass' for row in report['preparation'] + report['rows']))
        save()
    print(json.dumps({'ok': report['ok'], 'complete': report['complete'], 'cases': len(report['rows']),
                      'disposition': report['disposition'], 'error': report.get('error'),
                      'final_custody_error': report.get('final_custody_error')}))
    return 0 if report['ok'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
