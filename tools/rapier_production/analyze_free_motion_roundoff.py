#!/usr/bin/env python3
"""Explain retained long-horizon free-motion failures without changing their verdict.

The registered probe uses an absolute 0.02-pixel bound against real arithmetic.
This supplemental calculation models the selected backend's ordinary four
float32 solver substeps. It never admits a failed process as a timing sample.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path
import struct


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def f32(value):
    return struct.unpack('<f', struct.pack('<f', value))[0]


def integrate(start, velocity, ticks, substeps=4):
    position = f32(start)
    increment = f32(f32(velocity) * f32(f32(1.0 / 60.0) / substeps))
    for _ in range(ticks * substeps):
        position = f32(position + increment)
    return position


def analyze(campaign, source):
    paths = {
        'parameters': source / 'rapier2d/src/dynamics/integration_parameters.rs',
        'solver': source / 'rapier2d/src/dynamics/solver/staged_island_solver/init.rs',
        'settings': source / 'addon/src/servers/rapier_project_settings.rs',
    }
    assert 'num_solver_iterations: 4,' in paths['parameters'].read_text()
    assert 'params.dt /= num_solver_iterations as Real;' in paths['solver'].read_text()
    assert 'Variant::from(integration_parameters.num_solver_iterations as i32)' in paths['settings'].read_text()
    rows = []
    for path in sorted(campaign.glob('block-*/w*/population_128-r*/result.json')):
        report = json.loads(path.read_text())
        assert report['config']['scenario'] == 'free' and report['body_count'] == 128
        assert report['completed_ticks'] == report['config']['warmup'] + report['config']['steps']
        assert report['manual_steps'] == report['completed_ticks']
        assert report['max_observed_contacts_per_body'] == 0
        assert report['failures'] == ['known_free_motion_with_native_coupling']
        matches, omitted, wrong_velocity, real_arithmetic = 0, 0, 0, 0
        maximum = 0.0
        bodies = []
        for index, body in enumerate(report['final_bodies']):
            start = 20 + (index % 32) * 28
            assert body[4:7] == [12.0, 0.0, 0.0]
            actual = f32(body[0])
            expected = integrate(start, 12, report['completed_ticks'])
            matches += int(actual == expected)
            omitted += int(actual != integrate(start, 12, report['completed_ticks'] - 1))
            wrong_velocity += int(actual != integrate(start, 11.9, report['completed_ticks']))
            exact = start + 12 * report['completed_ticks'] / 60
            real_arithmetic += int(actual != exact)
            maximum = max(maximum, abs(actual - exact))
            bodies.append({'body': index, 'actual_x': actual, 'float32_x': expected,
                           'real_arithmetic_x': exact})
        rows.append({'result': path.relative_to(campaign).as_posix(), 'result_sha256': sha(path),
                     'bodies': bodies, 'float32_matches': matches,
                     'omitted_step_detected': omitted, 'wrong_velocity_detected': wrong_velocity,
                     'real_arithmetic_differs': real_arithmetic, 'maximum_real_error_pixels': maximum,
                     'original_failure': report['failures'], 'timing_admissible': False})
    assert rows, 'No retained long-horizon free-motion failures found'
    return {'schema': 'cybersand.rapier-production.roundoff-witness.v1',
            'scope': 'Supplemental numerical explanation; original failed receipts and timing exclusions unchanged',
            'campaign': str(campaign), 'campaign_sha256': sha(campaign / 'summary.json'),
            'source_files': {key: {'path': str(path), 'sha256': sha(path)} for key, path in paths.items()},
            'substeps': 4, 'step_seconds': 1.0 / 60.0, 'original_bound_pixels': 0.02,
            'processes': len(rows), 'body_observations': sum(len(row['bodies']) for row in rows),
            'all_float32_matches': all(row['float32_matches'] == len(row['bodies']) for row in rows),
            'all_negative_controls_detected': all(row['omitted_step_detected'] == len(row['bodies'])
                and row['wrong_velocity_detected'] == len(row['bodies']) for row in rows),
            'timing_admissible': False, 'rows': rows}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--campaign', type=Path, required=True)
    parser.add_argument('--backend-source', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    if args.output.exists():
        parser.error('Preserve prior evidence: output must be new')
    report = analyze(args.campaign.resolve(), args.backend_source.resolve())
    args.output.write_text(json.dumps(report, indent=2, allow_nan=False) + '\n')
    print(json.dumps({key: value for key, value in report.items() if key not in {'rows', 'source_files'}}))
    return 0 if report['all_float32_matches'] and report['all_negative_controls_detected'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
