#!/usr/bin/env python3
"""Exercise real post-open receipt-write failures on Linux.

This is apparatus sensitivity, not candidate physics qualification. Run against
an already staged, source-bound laboratory project. The fault is child-local:
RLIMIT_FSIZE limits regular-file writes while SIGXFSZ is ignored, so Godot must
recognize a partial write itself. Original logs, partial files and requests stay.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import shutil
import subprocess
import sys


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def write_json(path, data):
    path.write_text(json.dumps(data, indent=2, sort_keys=True, allow_nan=False) + '\n')


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', type=Path, required=True)
    parser.add_argument('--project', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args(argv)
    if not sys.platform.startswith('linux'):
        parser.error('This kernel write-failure probe requires Linux')
    import resource
    import signal
    godot, project, output = args.godot.resolve(), args.project.resolve(), args.output.resolve()
    if output.exists():
        parser.error('Output exists; preserve it and choose a new directory')
    if not godot.is_file() or not (project / 'project.godot').is_file():
        parser.error('Select an existing verified engine and staged project')
    lab = project / 'qualification/rapier_adversarial'
    inputs = {str(path.relative_to(project)): sha(path) for path in sorted(lab.rglob('*'))
              if path.is_file() and path.suffix in ('.gd', '.json')}
    output.mkdir(parents=True)
    shutil.copy2(__file__, output / Path(__file__).name)
    identity = {'schema': 'cybersand.rapier-adversarial.write-probe.v1',
                'scope': 'Laboratory artifact-write sensitivity only; no physics acceptance claim',
                'godot_sha256': sha(godot), 'project': str(project), 'inputs': inputs,
                'probe_sha256': sha(__file__), 'child_file_limit_bytes': 4096,
                'cases': [], 'completed': False}
    write_json(output / 'probe.json', identity)

    def limit_writes():
        resource.setrlimit(resource.RLIMIT_FSIZE, (4096, 4096))
        signal.signal(signal.SIGXFSZ, signal.SIG_IGN)

    for treatment in ('normal', 'partial_write'):
        case = output / treatment
        case.mkdir()
        request = {'case': 'freefall', 'adapter': 'direct', 'bodies': 1,
                   'capacity': 32, 'seed': 1701, 'steps': 60,
                   'receipt': str(case / 'receipt.json'),
                   'sample_path': str(case / 'samples.jsonl'),
                   'events_path': str(case / 'events.jsonl')}
        write_json(case / 'request.json', request)
        command = [str(godot), '--headless', '--path', str(project), '--script',
                   'res://qualification/rapier_adversarial/run.gd', '--',
                   '--request=' + str(case / 'request.json')]
        process = subprocess.run(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                 text=True, timeout=30,
                                 preexec_fn=limit_writes if treatment == 'partial_write' else None)
        (case / 'process.log').write_text(process.stdout)
        receipt = case / 'receipt.json'
        temporary = case / 'receipt.json.tmp'
        observed = {'treatment': treatment, 'returncode': process.returncode,
                    'receipt_exists': receipt.exists(),
                    'partial_bytes': temporary.stat().st_size if temporary.exists() else None,
                    'sample_bytes': (case / 'samples.jsonl').stat().st_size if (case / 'samples.jsonl').exists() else None}
        if treatment == 'normal':
            data = json.loads(receipt.read_text()) if receipt.exists() else {}
            samples = (case / 'samples.jsonl').read_text().splitlines() if (case / 'samples.jsonl').exists() else []
            passed = (process.returncode == 0 and data.get('completed') is True
                      and data.get('semantic_steps') == 60 and data.get('failures') == 0
                      and data.get('physics_outcome') == 'PASS' and len(samples) == 60
                      and 'SCRIPT ERROR' not in process.stdout and 'ERROR:' not in process.stdout)
        else:
            passed = (process.returncode == 2 and not receipt.exists()
                      and observed['partial_bytes'] == 4096 and observed['sample_bytes'] == 4096
                      and 'Incomplete receipt write:' in process.stdout
                      and '"receipt_written":false' in process.stdout)
        observed['expected_behavior_observed'] = passed
        observed['artifact_hashes'] = {p.name: sha(p) for p in sorted(case.iterdir()) if p.is_file()}
        identity['cases'].append(observed)
        write_json(output / 'probe.json', identity)
    after = {str(path.relative_to(project)): sha(path) for path in sorted(lab.rglob('*'))
             if path.is_file() and path.suffix in ('.gd', '.json')}
    identity['source_drift'] = sorted(k for k in set(inputs) | set(after) if inputs.get(k) != after.get(k))
    identity['completed'] = True
    identity['all_expectations_met'] = not identity['source_drift'] and all(r['expected_behavior_observed'] for r in identity['cases'])
    write_json(output / 'probe.json', identity)
    print(json.dumps({'output': str(output), 'all_expectations_met': identity['all_expectations_met'], 'cases': identity['cases']}))
    return 0 if identity['all_expectations_met'] else 1


if __name__ == '__main__':
    try:
        raise SystemExit(main())
    except (OSError, ValueError, subprocess.SubprocessError) as exc:
        print('ARTIFACT WRITE PROBE FAILED:', exc, file=sys.stderr)
        raise SystemExit(2)
