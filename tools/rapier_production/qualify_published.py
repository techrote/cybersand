#!/usr/bin/env python3
"""Execute committed desktop runtimes directly from their ordinary checkout.

This gate performs no candidate overlay and makes no full application or owner
acceptance claim. The separate full registry and portable archive gates remain
required. Each installed library must match both its committed LFS identity and
the original build/application provenance before any engine process starts.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import subprocess
import time
import qualify_application as application
import runtime_publication as publication

ROOT = application.ROOT
admission = application.admission
qualify = application.qualify
LABELS = ('owned-contract', 'consumed-origin-identity', 'workbench-owned',
          'application-retirement-owned', 'collision-entry',
          'native-mechanical-interval', 'mechanical-interval-lifecycle',
          'objectshard-native-cancellation', 'objectshard-workshop',
          'mechanical-consumer-workshop', 'mechanical-workshop-navigation',
          'mechanical-material-flight')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--graphical', action='store_true', help='Exercise actual committed bytes with the Compatibility renderer')
    args = parser.parse_args()
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {'schema': 'cybersand.rapier-production.published-checkout.v1',
              'ok': False, 'complete': False, 'candidate_overlay': False,
              'scope': 'Actual committed checkout; twelve-case subset including predecessor entry points, native intervals, zero-time native effects, both mechanical consumer workshops and native material flight',
              'graphical_requested': args.graphical,
              'owner_physical_acceptance': False, 'disposition': 'Draft/HOLD',
              'rows': [], 'runtimes': {}}
    deadline = time.monotonic() + 1800
    def save():
        application.write(out / 'published-checkout.json', report)
    def execute(label, command, marker=None):
        remaining = deadline - time.monotonic()
        admission.require(remaining > 1, 'Published-checkout execution budget exhausted')
        row = qualify.execute(label, command, out, min(600, remaining), marker, cwd=ROOT)
        if marker and row['status'] == 'pass':
            try:
                row['terminal_report'] = qualify.terminal_report(
                    (out / (label + '.log')).read_text(encoding='utf-8', errors='replace'), marker)
            except ValueError as error:
                row.update(status='fail', terminal_error=str(error))
            application.write(out / (label + '.process.json'), row)
        report['rows'].append(row)
        save()
        return row
    save()
    try:
        report['custody'] = application.source_custody()
        report['source'] = report['custody']['head']
        report['tree'] = report['custody']['tree']
        platform = 'windows' if os.name == 'nt' else 'linux'
        godot = args.godot.resolve(strict=True)
        engine = {'sha256': admission.digest(godot),
                  'version': subprocess.check_output([str(godot), '--version'], text=True).strip()}
        report['engine'] = engine
        for kind in ('backend', 'native'):
            manifest = admission.strict_json(ROOT / publication.PROVENANCE[kind][platform])
            identity = publication.verify_provenance(ROOT, manifest, platform, kind)
            admission.require(identity['materialization'] == 'materialized and hash-verified',
                              'Published library must be materialized before execution')
            relative = manifest['artifact'].removeprefix('godot/')
            committed = admission.committed_runtime(ROOT, ROOT / 'godot', report['source'], relative)
            admission.require(committed['sha256'] == manifest['sha256'], 'Installed and committed runtime differ')
            admission.require(engine == {'sha256': manifest['godot_sha256'], 'version': manifest['godot_version']},
                              'Execution engine differs from published runtime qualification')
            report['runtimes'][kind] = identity
        plan = [row for row in application.CASES if row[0] in LABELS]
        admission.require(len(plan) == len(LABELS), 'Published-checkout case registry incomplete')
        report['plan'] = plan
        base = [str(godot), '--audio-driver', 'Dummy', '--path', str(ROOT / 'godot')]
        base += ['--rendering-method', 'gl_compatibility', '--resolution', '1920x1080'] if args.graphical else ['--headless']
        imported = execute('import', [str(godot), '--headless', '--audio-driver', 'Dummy',
                                     '--path', str(ROOT / 'godot'), '--editor', '--quit'])
        admission.require(imported['status'] == 'pass', 'Published checkout did not import')
        for label, script, marker, owned in plan:
            command = base + application.application_cases.arguments(script, owned)
            execute(label, command, marker)
        report['custody_after'] = application.source_custody()
        admission.require(report['custody_after']['sha256'] == report['custody']['sha256'],
                          'Published checkout changed during execution')
        report['complete'] = len(report['rows']) == len(plan) + 1
        report['ok'] = report['complete'] and all(row['status'] == 'pass' for row in report['rows'])
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        report['error'] = type(error).__name__ + ': ' + str(error)
    finally:
        save()
    print(json.dumps({'ok': report['ok'], 'complete': report['complete'], 'rows': len(report['rows']),
                      'error': report.get('error')}))
    return 0 if report['ok'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
