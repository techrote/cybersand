#!/usr/bin/env python3
"""Qualify committed CyberSand consumers against an authenticated candidate backend.

The checkout retains its selected libraries. Only a disposable tracked-source
project receives the candidate. All process failures and original terminal
reports remain evidence; this runner does not promote any runtime.
"""
from __future__ import annotations
import argparse
import io
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import tarfile
import tempfile
import time
import run_candidate_adversarial as admission
import native_runtime
import application_cases
import verify_object_shard_performance
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/rapier_synthesis'))
import qualify

CASES = [
    ('mechanical-workshop-navigation', 'test_mechanical_workshop_navigation.gd', 'MECHANICAL_WORKSHOP_NAVIGATION', True),
    ('mechanical-segment-collision', 'test_mechanical_segment_collision.gd', 'MECHANICAL_SEGMENT_COLLISION', False),
    ('mechanical-dynamic-roster', 'test_mechanical_member_roster.gd', 'MECHANICAL_MEMBER_ROSTER', False),
    ('native-mechanical-interval', 'test_native_mechanical_interval.gd', 'NATIVE_MECHANICAL_INTERVAL', False),
    ('objectshard-owned-continuity', 'test_object_shard_owned_session.gd', 'OBJECT_SHARD_OWNED_SESSION', False),
    ('objectshard-owned-chemistry', 'test_object_shard_owned_chemistry.gd', 'OBJECT_SHARD_OWNED_CHEMISTRY', False),
    ('objectshard-owned-lifecycle', 'test_object_shard_owned_lifecycle.gd', 'OBJECT_SHARD_OWNED_LIFECYCLE', False),
    ('objectshard-native-cancellation', 'test_object_shard_native_cancellation.gd', 'OBJECT_SHARD_NATIVE_CANCELLATION', False),
    ('objectshard-material-populations', 'benchmark_object_shard_owned.gd', 'OBJECT_SHARD_OWNED_PERFORMANCE', False),
    ('mechanical-interval-lifecycle', 'test_mechanical_interval_lifecycle.gd', 'MECHANICAL_INTERVAL_LIFECYCLE', False),
    ('mechanical-consumer-binding', 'test_mechanical_consumer_binding.gd', 'MECHANICAL_CONSUMER_BINDING', False),
    ('mechanical-consumer-segments', 'test_mechanical_consumer_segments.gd', 'MECHANICAL_CONSUMER_SEGMENTS', False),
    ('mechanical-consumer-delivery', 'test_mechanical_consumer_delivery.gd', 'MECHANICAL_CONSUMER_DELIVERY', False),
    ('mechanical-finite-actuators', 'test_mechanical_finite_actuators.gd', 'MECHANICAL_FINITE_ACTUATORS', False),
    ('mechanical-fixed-pivot', 'test_mechanical_fixed_pivot.gd', 'MECHANICAL_FIXED_PIVOT', False),
    ('mechanical-native-boom', 'test_mechanical_native_boom.gd', 'MECHANICAL_NATIVE_BOOM', False),
    ('mechanical-material-flight', 'test_mechanical_material_flight.gd', 'MECHANICAL_MATERIAL_FLIGHT', False),
    ('mechanical-vehicle-forces', 'test_mechanical_vehicle_consumers.gd', 'MECHANICAL_VEHICLE_CONSUMERS', False),
    ('mechanical-consumer-specimens', 'test_mechanical_consumer_specimens.gd', 'MECHANICAL_CONSUMER_SPECIMENS', False),
    ('mechanical-consumer-workshop', 'test_mechanical_consumer_workshop.gd', 'MECHANICAL_CONSUMER_WORKSHOP_SMOKE', False),
    ('objectshard-workshop', 'test_object_shard_workshop.gd', 'OBJECT_SHARD_WORKSHOP_SMOKE', False),
    ('native-host-evidence', 'test_liquid_host_evidence.gd', None, False),
    ('consumer-vehicle-wrenches', 'test_rapier_vehicle_command_plan.gd', 'VEHICLE_PHYSICS_SCOUT', False),
    ('consumer-objectshard-boundary', 'test_rapier_consumer_boundary.gd', 'OBJECTSHARD_RAPIER_SCOUT_PROBE', False),
    ('owned-contract', 'test_rapier_owned_session.gd', 'RAPIER_OWNED_SESSION_TEST', False),
    ('leases', 'test_rapier_production_leases.gd', 'RAPIER_PRODUCTION_LEASE_TEST', False),
    ('compatibility-retirement', 'test_rapier_compatibility_retirement.gd', 'RAPIER_COMPATIBILITY_RETIREMENT', False),
    ('shared-space-retirement', 'test_rapier_shared_space_retirement.gd', 'RAPIER_SHARED_SPACE_RETIREMENT', False),
    ('continuity-controls', 'test_rapier_production_continuity.gd', 'RAPIER_PRODUCTION_CONTINUITY_TEST', False),
    ('reconstruction-frontiers', 'test_rapier_reconstruction_frontiers.gd', 'RAPIER_RECONSTRUCTION_FRONTIERS', False),
    ('structural-transactions', 'test_rapier_structural_transactions.gd', 'RAPIER_STRUCTURAL_TRANSACTIONS', False),
    ('structural-native-continuation', 'test_rapier_structural_native_continuation.gd', 'RAPIER_STRUCTURAL_NATIVE_CONTINUATION', False),
    ('semantic-cleanup', 'test_rapier_semantic_cleanup.gd', 'RAPIER_SEMANTIC_CLEANUP', False),
    ('configuration-capture', 'test_rapier_production_configuration.gd', 'RAPIER_PRODUCTION_CONFIGURATION_TEST', False),
    ('publication-frontier', 'test_rapier_publication_frontier.gd', 'RAPIER_PUBLICATION_FRONTIER', False),
    ('observation-demand', 'test_rapier_observation_demand.gd', 'RAPIER_OBSERVATION_DEMAND', False),
    ('membership', 'test_rapier_production_membership.gd', 'RAPIER_PRODUCTION_MEMBERSHIP', False),
    ('native-property-frontier', 'test_rapier_native_property_frontier.gd', 'RAPIER_NATIVE_PROPERTY_FRONTIER', False),
    ('native-body-roster-bounds', 'test_native_body_roster_bounds.gd', 'NATIVE_BODY_ROSTER_BOUNDS', False),
    ('workbench-roster-bounds', 'test_workbench_pending_roster_bounds.gd', 'WORKBENCH_PENDING_ROSTER_BOUNDS', False),
    ('prepared-roster-frontier', 'test_rapier_prepared_roster_frontier.gd', 'RAPIER_PREPARED_ROSTER_FRONTIER', False),
    ('native-roster-admission', 'test_rapier_native_roster_admission.gd', 'RAPIER_NATIVE_ROSTER_ADMISSION', False),
    ('native-roster-lifetime', 'test_rapier_native_roster_lifetime.gd', 'RAPIER_NATIVE_ROSTER_LIFETIME', False),
    ('native-space-authority', 'test_rapier_native_space_authority.gd', 'RAPIER_NATIVE_SPACE_AUTHORITY', False),
    ('mass-publication', 'test_rapier_mass_publication.gd', 'RAPIER_MASS_PUBLICATION', False),
    ('production-evaluator', 'test_rapier_production_evaluator.gd', 'RAPIER_PRODUCTION_EVALUATOR_TEST', False),
    ('collision-evaluator', 'test_rapier_collision_bench.gd', 'RAPIER_COLLISION_BENCH', False),
    ('collision-entry', 'rapier_collision_bench.tscn', 'RAPIER_COLLISION_BENCH_READY', True),
    ('workshop-response-refusal', 'test_rapier_workshop_response_refusal.gd', 'RAPIER_WORKSHOP_RESPONSE_REFUSAL', False),
    ('evaluator-retirement', 'test_rapier_evaluator_retirement.gd', 'RAPIER_EVALUATOR_RETIREMENT_TEST', False),
    ('native-application-points', 'test_rapier_native_application_points.gd', 'RAPIER_NATIVE_APPLICATION_POINTS', True),
    ('native-geometry-admission', 'test_rapier_native_geometry_admission.gd', 'RAPIER_NATIVE_GEOMETRY_ADMISSION', True),
    ('native-com-response', 'test_rapier_production_native_com.gd', 'RAPIER_PRODUCTION_NATIVE_COM_TEST', True),
    ('native-replacement-legacy', 'test_rapier_native_replacement.gd', 'RAPIER_NATIVE_REPLACEMENT', False),
    ('native-replacement-owned', 'test_rapier_native_replacement.gd', 'RAPIER_NATIVE_REPLACEMENT', True),
    ('native-origin-precision', 'test_rapier_native_origin_precision.gd', 'RAPIER_NATIVE_ORIGIN_PRECISION', True),
    ('consumed-origin-identity', 'test_rapier_production_consumed_origin.gd', 'RAPIER_PRODUCTION_CONSUMED_ORIGIN_TEST', True),
    ('application-retirement-legacy', 'test_rapier_application_retirement.gd', 'RAPIER_APPLICATION_RETIREMENT', False),
    ('application-retirement-owned', 'test_rapier_application_retirement.gd', 'RAPIER_APPLICATION_RETIREMENT', True),
    ('preparation-retirement-legacy', 'test_rapier_preparation_retirement.gd', 'RAPIER_PREPARATION_RETIREMENT', False),
    ('preparation-retirement-owned', 'test_rapier_preparation_retirement.gd', 'RAPIER_PREPARATION_RETIREMENT', True),
    ('reference-trial-retirement', 'test_rapier_reference_retirement.gd', 'RAPIER_REFERENCE_RETIREMENT', False),
    ('reference-body-poses', 'test_liquid_reference_body_poses.gd', 'LIQUID_REFERENCE_BODY_POSES_RESULT', False),
    ('prepared-trial-continuation', 'test_liquid_trial_body.gd', None, False),
    ('ownership', 'test_rapier_production_ownership.gd', 'RAPIER_PRODUCTION_OWNERSHIP_TEST', False),
    ('actual-wrench', 'test_rapier_production_delivery.gd', 'PRODUCTION_DELIVERY', False),
    ('semantic', 'test_rapier_semantic_reconstruction.gd', 'RAPIER_SEMANTIC_RECONSTRUCTION_TEST', False),
    ('capture', 'test_web_rapier.gd', 'WEB_RAPIER_TEST', False),
    ('evaluator', 'test_rapier_synthesis_evaluator.gd', 'RAPIER_SYNTHESIS_EVALUATOR_TEST', False),
    ('workbench-legacy', 'test_rapier_production_workbench.gd', 'RAPIER_PRODUCTION_WORKBENCH_TEST', False),
    ('workbench-owned', 'test_rapier_production_workbench.gd', 'RAPIER_PRODUCTION_WORKBENCH_TEST', True),
    ('response-retirement-legacy', 'test_workbench_response_retirement.gd', 'WB_RESPONSE_RETIREMENT', False),
    ('response-retirement-owned', 'test_workbench_response_retirement.gd', 'WB_RESPONSE_RETIREMENT', True),
    ('composition-legacy', 'test_workbench_actor_composition_session.gd', None, False),
    ('composition-owned', 'test_workbench_actor_composition_session.gd', None, True),
    ('fleet-legacy', 'test_workbench_fleet_session.gd', None, False),
    ('fleet-owned', 'test_workbench_fleet_session.gd', None, True),
    ('actuation-owned', 'test_physical_actor_actuation.gd', None, True),
    ('terrain', 'test_hard_surface_incremental_packet.gd', None, True),
    ('material-delivery-owned', 'test_workbench_material_delivery_timing.gd', None, True),
    ('publication-owned', 'test_workbench_physics_publication.gd', None, True),
    ('mechanical-material-view-isolation', 'test_mechanical_material_view_isolation.gd', 'MECHANICAL_MATERIAL_VIEW_ISOLATION', False),
    ('cumulative-worker-lease', 'test_cumulative_mechanical_worker_lease.gd', 'CUMULATIVE_MECHANICAL_WORKER_LEASE', False),
    ('cumulative-material-continuity', 'test_workbench_mechanical_material.gd', 'WORKBENCH_MECHANICAL_MATERIAL', False),
    ('cumulative-ordinary-workbench', 'test_cumulative_mechanical_workbench.gd', 'CUMULATIVE_MECHANICAL_WORKBENCH', True),
    ('cumulative-material-retirement', 'test_workbench_mechanical_retirement.gd', 'WORKBENCH_MECHANICAL_RETIREMENT', False),
    ('cumulative-material-ecosystem', 'test_workbench_mechanical_material_ecosystem.gd', 'WORKBENCH_MECHANICAL_ECOSYSTEM', False),
    ('cumulative-callback-exit', 'test_cumulative_mechanical_callback_exit.gd', 'CUMULATIVE_MECHANICAL_WORKBENCH', True),
    ('cumulative-ordinary-gallery', 'test_cumulative_mechanical_gallery.gd', 'CUMULATIVE_MECHANICAL_WORKBENCH', True),
    ('cumulative-scene-lifecycle', 'test_cumulative_mechanical_scene_lifecycle.gd', 'CUMULATIVE_MECHANICAL_WORKBENCH', True),
    ('cumulative-navigation-recovery', 'test_cumulative_mechanical_navigation_recovery.gd', 'CUMULATIVE_MECHANICAL_WORKBENCH', True),
    ('cumulative-session-timers', 'test_workbench_engine_lab_sessions.gd', 'ENGINE_LAB_SESSION_RESULT', False),
    ('cumulative-session-preferences', 'test_workbench_session_preferences.gd', 'WORKBENCH_SESSION_PREFERENCES_RESULT', False),
    ('cumulative-session-native', 'test_workbench_engine_lab_session_native.gd', 'ENGINE_LAB_SESSION_NATIVE_RESULT', True),
    ('cumulative-session-navigation', 'test_workbench_session_navigation.gd', 'WORKBENCH_SESSION_NAVIGATION_RESULT', True),
    ('cumulative-navigation-status', 'test_workbench_navigation_status.gd', 'WORKBENCH_NAVIGATION_STATUS_RESULT', True),
    ('cumulative-instance-selection', 'test_workbench_instance_selection.gd', 'WORKBENCH_INSTANCE_SELECTION_RESULT', True),
    ('cumulative-mixed-consumer-frontier', 'test_environmental_vehicle_mixed_segmented.gd', 'ENVIRONMENTAL_VEHICLE_PREFLIGHT', True),
    ('cumulative-material-cache-comparison', 'benchmark_object_shard_native_cache.gd', 'OBJECT_SHARD_CACHE_RESULT', False),
]


def write(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + '\n', encoding='utf-8')


def inventory(root):
    return {p.relative_to(root).as_posix(): admission.digest(p) for p in sorted(root.rglob('*'))
            if p.is_file() and '.godot' not in p.relative_to(root).parts}


def source_custody():
    result = qualify.source_custody(True)
    scopes = ('tools/cumulative_runtime_preflight', '.github/workflows/cumulative-runtime-delivery-001.yml',
              'tools/rapier_production', 'tools/rapier_production_extracted', 'tools/rapier_mechanical_consumers',
              'tools/rapier_consumer_contracts', 'tools/cumulative_mechanical', 'research/rapier-backend-repair-001',
              '.github/workflows/cumulative-mechanical-001.yml',
              '.github/workflows/mechanical-consumer-candidate.yml',
              '.github/workflows/rapier-production-backend.yml', '.github/workflows/rapier-production-native.yml',
              '.github/workflows/rapier-production-application.yml', '.github/workflows/rapier-production-campaigns.yml')
    admission.require(not admission.git(ROOT, 'diff', '--name-only', 'HEAD', '--', *scopes), 'Uncommitted production qualification source')
    untracked = admission.git(ROOT, 'ls-files', '--others', '--exclude-standard', '--', *scopes).splitlines()
    untracked = [path for path in untracked if '/__pycache__/' not in path and not path.endswith('.pyc')]
    admission.require(not untracked, 'Untracked production qualification source: ' + ', '.join(untracked))
    for relative in admission.git(ROOT, 'ls-files', '--', *scopes).splitlines():
        result['sha256'][relative] = admission.digest(ROOT / relative)
    result['tree'] = admission.git(ROOT, 'rev-parse', 'HEAD^{tree}')
    result['file_count'] = len(result['sha256'])
    return result


def stage_project(destination, build, native_build=None):
    raw = subprocess.check_output(['git', '-C', str(ROOT), 'archive', '--format=tar', 'HEAD', 'godot'])
    with tarfile.open(fileobj=io.BytesIO(raw), mode='r:') as archive:
        for member in archive.getmembers():
            path = Path(member.name)
            admission.require(not path.is_absolute() and '..' not in path.parts and not member.issym() and not member.islnk(), 'Nonlocal tracked project entry')
        archive.extractall(destination, filter='data')
    project = destination / 'godot'
    native = ('addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll' if os.name == 'nt'
              else 'addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so')
    source = admission.git(ROOT, 'rev-parse', 'HEAD')
    retained = admission.committed_runtime(ROOT, ROOT / 'godot', source, native)
    shutil.copy2(native_build['library'] if native_build else ROOT / 'godot' / native, project / native)
    if native_build:
        admission.require(admission.digest(project / native) == native_build['runtime_sha256'], 'Staged native candidate differs')
    selected = admission.committed_runtime(ROOT, ROOT / 'godot', source, build['runtime_path'])
    shutil.copy2(build['library'], project / build['runtime_path'])
    admission.require(admission.digest(project / build['runtime_path']) == build['runtime_sha256'], 'Staged backend differs')
    return project, {'native': native_build if native_build else retained, 'retained_native': retained, 'retained_rapier': selected,
                     'candidate_rapier': {'sha256': build['runtime_sha256'], 'size': build['runtime_size']}}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', type=Path, required=True)
    parser.add_argument('--rapier-build', type=Path, required=True)
    parser.add_argument('--expected-build-source', required=True)
    parser.add_argument('--expected-source', required=True)
    parser.add_argument('--native-build', type=Path, help='Source-exact candidate manifest; never replaces retained provenance')
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--cases', help='Explicit subset; cannot qualify a distributable package')
    parser.add_argument('--graphical', action='store_true', help='Execute actual compatibility-renderer windows on this host')
    parser.add_argument('--wall-budget', type=float, default=3600)
    args = parser.parse_args()
    out = args.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    report = {'schema': 'cybersand.rapier-production.application-qualification.v1', 'ok': False, 'complete': False,
              'scope': 'committed-source', 'host': platform.platform(), 'rows': [], 'owner_physical_acceptance': False,
              'actual_web_execution': False, 'complete_case_registry': args.cases is None,
              'source': args.expected_source, 'disposition': 'Draft/HOLD'}
    report['graphical_requested'] = args.graphical
    deadline = time.monotonic() + args.wall_budget
    def save(): write(out / 'application-qualification.json', report)
    def execute(label, command, marker=None):
        remaining = deadline - time.monotonic()
        admission.require(remaining > 1, 'Application qualification wall budget exhausted')
        row = qualify.execute(label, command, out, min(600, remaining), marker, cwd=ROOT)
        if marker and row['status'] == 'pass':
            try:
                log_text = (out / (label+'.log')).read_text(encoding='utf-8', errors='replace')
                row['terminal_report'] = qualify.terminal_report(log_text, marker)
                if label == 'objectshard-material-populations':
                    row['independent_readback'] = verify_object_shard_performance.verify(log_text, row['returncode'])
                    if not row['independent_readback']['ok']:
                        row.update(status='fail', terminal_error='Independent material population readback failed')
            except ValueError as error: row.update(status='fail', terminal_error=str(error))
            write(out / (label+'.process.json'), row)
        report['rows'].append(row); save()
        return row
    save()
    try:
        admission.require(args.wall_budget > 0, 'Wall budget must be positive')
        admission.require(admission.git(ROOT, 'rev-parse', 'HEAD') == args.expected_source, 'Unexpected application source')
        report['custody'] = source_custody()
        native_build = native_runtime.verify(ROOT, args.native_build, 'windows' if os.name == 'nt' else 'linux') if args.native_build else None
        report['native_source'] = native_build if native_build else qualify.native_sources()
        godot = args.godot.resolve(strict=True)
        report['runtime_admission'] = admission.verify_build(ROOT, args.rapier_build, args.expected_build_source, godot)
        with qualify.isolated_engine_profile() as env:
            report['engine'] = {'sha256': admission.digest(godot), 'version': subprocess.check_output([str(godot), '--version'], env=env, text=True).strip()}
        selected = set(args.cases.split(',')) if args.cases else {row[0] for row in CASES}
        admission.require(selected and selected <= {row[0] for row in CASES}, 'Unknown or empty application case selection')
        plan = [row for row in CASES if row[0] in selected]
        report['plan'] = plan; save()
        with tempfile.TemporaryDirectory(prefix='cybersand-production-app-') as temporary:
            project, report['runtime'] = stage_project(Path(temporary), report['runtime_admission'], native_build)
            initial = inventory(project); report['project_sha256'] = initial; save()
            base = [str(godot), '--audio-driver', 'Dummy', '--path', str(project)]
            base += ['--rendering-method','gl_compatibility','--resolution','1920x1080'] if args.graphical else ['--headless']
            # Import is preparation, matching the portable owner launcher. The
            # requested application cases still use the actual display renderer.
            imported = execute('import', [str(godot), '--headless', '--audio-driver', 'Dummy',
                                         '--path', str(project), '--editor', '--quit'])
            admission.require(imported['status'] == 'pass', 'Tracked application project did not import')
            for label, script, marker, owned in plan:
                command = base + application_cases.arguments(script, owned)
                execute(label, command, marker)
            final = inventory(project)
            report['immutable_project_unchanged'] = all(final.get(path) == digest for path, digest in initial.items())
            admission.require(report['immutable_project_unchanged'], 'Immutable staged project changed during application qualification')
        report['custody_after'] = source_custody()
        admission.require(report['custody_after']['sha256'] == report['custody']['sha256'], 'Source changed during qualification')
        report['complete'] = len(report['rows']) == len(plan) + 1
        report['ok'] = report['complete'] and all(row['status'] == 'pass' for row in report['rows'])
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as error:
        report['error'] = type(error).__name__ + ': ' + str(error)
    finally: save()
    print(json.dumps({'ok': report['ok'], 'complete': report['complete'], 'rows': len(report['rows']), 'error': report.get('error')}))
    return 0 if report['ok'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
