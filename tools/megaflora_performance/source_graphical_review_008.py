#!/usr/bin/env python3
"""Independently reduce raw source Living Landscapes lanes, including failures.

The original006 deadline and the008 functional continuation have separate
findings. A complete functional continuation cannot overwrite a failed original
window. Complete build/input custody is required as a separately joined report.
"""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import struct
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parents[2]
SCENES = dict(zip(
    ['megaflora006-' + s for s in (
        'wetland-succession', 'alpine-conifers', 'fungal-underworld', 'mangrove-delta',
        'redwood-valley', 'riparian-woodland', 'redwood-ravine', 'epiphyte-canyon')],
    [[512, 512], [1024, 1024], [2048, 1024], [4096, 1024],
     [8192, 1024], [2048, 1024], [4096, 1024], [2048, 1024]]))


def sha(data):
    return hashlib.sha256(data).hexdigest()


def require(ok, message):
    if not ok:
        raise ValueError(message)


def frozen(source, relative):
    return subprocess.check_output(['git', 'show', source + ':' + relative], cwd=ROOT)


def reduce_lane(z, lane, source, native):
    prefix = 'evidence/' + lane + '/'
    path = prefix + 'megaflora-app-readback.json'
    logpath = 'evidence/' + ('app.log' if lane == 'frames' else 'functional.log')
    result = {'lane': lane, 'status': 'INCOMPLETE', 'original_deadline_failures': []}
    issues = []

    def check(ok, why):
        if not ok:
            issues.append(why)

    if path not in z.namelist():
        result.update(status='FAIL-MISSING-COMPLETION', failures=['No authoritative completion readback'])
        if logpath in z.namelist():
            log = z.read(logpath).decode('utf-8-sig')
            result.update(log_sha256=sha(z.read(logpath)), log_tail=log[-12000:])
        return result
    d = json.loads(z.read(path))
    identity = d['source_identity']
    check(identity['source_sha'] == source and
          identity['native_sha256'] == identity['expected_native_sha256'] == native,
          'Actual source or native identity differs')
    scripts = {key: 'godot/scripts/' + key for key in identity if key.endswith('.gd')}
    scripts.update({
        'test_sha256': 'godot/tests/test_art_undo.gd',
        'megaflora_app_sha256': 'godot/tests/test_megaflora_app.gd',
        'living_landscapes_006_sha256': 'godot/scripts/living_landscapes_006.gd',
        'living_landscapes_006_app_sha256': 'godot/tests/test_living_landscapes_006_app.gd'})
    if lane == 'functional':
        scripts.update({
            'living_landscapes_007_app_sha256': 'godot/tests/test_living_landscapes_007_app.gd',
            'living_landscapes_008_app_sha256': '.github/qualification/megaflora_008_app.gd',
            'living_landscapes_008_witnesses_sha256': '.github/qualification/megaflora_008_witnesses.gd'})
    for key, relative in scripts.items():
        check(identity.get(key) == sha(frozen(source, relative)), 'Actual script differs: ' + relative)
    check(d['display'].lower() != 'headless' and d['native_backend'], 'Displayed native backend is missing')
    check(d['ok'] and not d['failures'], 'Source assertions report failure')
    for field in ('landscapes', 'frames', 'comparison_frames', 'workbench_frame_observations'):
        check(len(d[field]) == 8, 'Incomplete registered population: ' + field)
    scene_rows = {row['scene']: row for row in d['landscapes']}
    times = {row['scene']: row for row in d['workbench_frame_observations']}
    check(set(scene_rows) == set(times) == set(SCENES), 'Actual landscape population differs')
    frames = []
    for frame in d['frames'] + d['comparison_frames']:
        data = z.read(prefix + frame['file'])
        check(sha(data) == frame['sha256'] and data[:8] == b'\x89PNG\r\n\x1a\n',
              'Actual PNG bytes differ: ' + frame['file'])
        size = struct.unpack('>II', data[16:24])
        check(list(size) == [frame['width'], frame['height']], 'Actual PNG dimensions differ')
        witness = frame['publication_witness']
        check(witness['native_revision'] == witness['uploaded_revision'] and
              witness['world_generation'] == witness['uploaded_world_generation'],
              'Actual displayed native publication differs')
        frames.append({'file': frame['file'], 'sha256': sha(data), 'size': list(size)})
    rows = []
    for sid, timing in times.items():
        target = 4096 if sid.endswith(('redwood-valley', 'redwood-ravine')) else 2048
        deadline = 1200 if target == 4096 else 600
        passed = (timing['completed_window'] and timing['target_semantic_ticks'] == target and
                  timing['semantic_ticks'] >= target and timing['elapsed_seconds'] <= deadline)
        check(timing['timeout_seconds'] == (deadline if lane == 'frames' else deadline * 1.5),
              'Actual watchdog differs: ' + sid)
        if lane == 'functional':
            check(timing['historical_deadline_seconds'] == deadline and
                  timing['historical_deadline_passed'] == bool(passed),
                  'Original deadline accounting differs: ' + sid)
        if not passed:
            result['original_deadline_failures'].append(sid)
        check(passed, 'Original graphical deadline failed: ' + sid)
        row = {'scene': sid, 'timing': timing, 'original_deadline_passed': bool(passed)}
        scene = scene_rows.get(sid)
        if scene is not None:
            check(scene['extent'] == SCENES[sid] and scene['ordinary_workbench'] and
                  scene['native_backend'] == 'CyberNativeCellWorld' and
                  scene['last_tick'] - scene['first_tick'] >= target,
                  'Actual native extent or growth window differs: ' + sid)
            check(scene['counts_after']['megaflora_cells'] > scene['counts_before']['megaflora_cells'] > 0,
                  'Biological growth is missing: ' + sid)
            if lane == 'functional':
                transitions = [r for r in d['authored_transitions'] if r['scene'] == sid + '-authored-reopen']
                check(len(transitions) == 1, 'Authored reopen transition is missing/ambiguous: ' + sid)
                cut = scene.get('ordinary_eraser_cut', {})
                post = scene.get('post_reopen_evolution', {})
                check(scene.get('authored_save_reopen') and scene.get('exact_live_state_continuation_claimed') is False,
                      'Authored recipe reopen is missing or falsely claimed as live-state continuation: ' + sid)
                check(cut.get('undo_restored_material') and cut.get('after_material') == 0 and
                      167 <= cut.get('before_material', -1) <= 197,
                      'Meaningful eraser and Undo receipt differs: ' + sid)
                if transitions and post:
                    reopened = transitions[0]
                    check(reopened['request_applied'] and reopened['request_serial'] == reopened['applied_request_serial'] > 0
                          and reopened['world_generation'] > scene['world_generation'] and reopened['native_tick'] == 0,
                          'Fresh authored generation differs: ' + sid)
                    check(post['world_generation'] == reopened['world_generation'] and
                          post['native_backend'] == 'CyberNativeCellWorld' and post['requested_ticks'] == 128 and
                          post['last_tick'] - post['first_tick'] >= 128 and post['elapsed_seconds'] <= 120 and
                          post['watchdog_seconds'] == 120, 'Actual post-reopen evolution window differs: ' + sid)
                    changed = any(post['counts_before']['counts'][i] != post['counts_after']['counts'][i] for i in range(167, 198))
                    check(changed and post['biological_population_changed'] and
                          0 < post['counts_before']['megaflora_cells'] <= scene['seed_edits'] and
                          post['exact_live_state_continuation_claimed'] is False,
                          'Actual post-reopen biological change differs: ' + sid)
                    for census in (post['counts_before'], post['counts_after']):
                        check(len(census['counts']) == 198 and sum(census['counts']) == scene['extent'][0] * scene['extent'][1]
                              and sum(census['counts'][167:198]) == census['megaflora_cells'],
                              'Complete actual census differs: ' + sid)
                    row['authored_reopen'] = reopened
                else:
                    check(False, 'Post-reopen authoritative observation is missing: ' + sid)
                row.update(cut=cut, post_reopen_evolution=post)
        rows.append(row)
    log = z.read(logpath).decode('utf-8-sig')
    assertions = [line for line in log.splitlines() if line.startswith('ART_UNDO_CHECK ')]
    false_assertions = [line for line in assertions if not line.endswith(' true')]
    check(len(assertions) == d['checks'], 'Source assertion count differs from raw log')
    check(not false_assertions, 'Raw source assertion failures are present')
    check(not re.search(r'SCRIPT ERROR:|Parse Error:|Failed to load script|Failed loading resource:', log),
          'Actual graphical log contains script or resource errors')
    result.update(status='PASS-SOURCE-GRAPHICAL-LANE' if not issues else 'FAIL-SOURCE-GRAPHICAL-LANE',
                  failures=issues, source_assertion_failures=d['failures'], failed_log_assertions=false_assertions,
                  checks=d['checks'], source_identity=identity, display=d['display'], native_backend=d['native_backend'],
                  verified_frames=frames, scenes=rows, log_sha256=sha(z.read(logpath)),
                  renderer=next((line for line in log.splitlines() if line.startswith('OpenGL API')), 'missing'))
    return result


def review(args):
    report = {'schema': 'cybersand.megaflora008.source-graphical-review.v1', 'status': 'INCOMPLETE',
              'source_commit': args.source, 'platform': args.platform, 'workflow_run': args.run,
              'artifact_id': args.artifact_id, 'artifact_sha256': args.sha, 'physical_owner_acceptance': False,
              'runtime_publication_eligible': False, 'extracted_archive_execution_claimed': False}
    try:
        require(sha(args.archive.read_bytes()) == args.sha, 'Outer artifact digest differs')
        with zipfile.ZipFile(args.archive) as z:
            require(len(z.namelist()) == len(set(z.namelist())), 'Duplicate artifact member')
            report['archive_member_sha256'] = {f.filename: sha(z.read(f)) for f in z.infolist() if not f.is_dir()}
            names = [name for name in z.namelist() if name.endswith('/material-audition-candidate.json')]
            require(len(names) == 1, 'Ambiguous source runtime candidate')
            candidate = json.loads(z.read(names[0])); base = str(PurePosixPath(names[0]).parent) + '/'
            require(candidate['source_commit'] == args.source and candidate['platform'] == args.platform,
                    'Source candidate identity differs')
            native = candidate['native_sha256']
            require(sha(z.read(base + PurePosixPath(candidate['artifact']).name)) == native,
                    'Actual runtime bytes differ')
            build = json.loads(args.runtime_review.read_text())
            require(sha(args.runtime_archive.read_bytes()) == build['artifact_sha256'],
                    'Joined independently reviewed runtime archive differs')
            with zipfile.ZipFile(args.runtime_archive) as runtime_archive:
                candidate_names = [name for name in runtime_archive.namelist()
                                   if name.endswith('material-audition-candidate.json')]
                require(len(candidate_names) == 1 and
                        runtime_archive.read(candidate_names[0]) == z.read(names[0]),
                        'Actual complete source/build candidate bytes differ from the reviewed build')
            require(build['status'] == 'PASS-RUNTIME-BYTE-CUSTODY' and build['source_commit'] == args.source and
                    build['native_sha256'] == native and build['source_tree'] == candidate['source_tree'] and
                    len(candidate['execution_inputs']) == build['execution_inputs_verified'] == 2990 and
                    len(candidate['native_inputs']) == build['native_inputs_verified'] == 132,
                    'Independent complete source-input join differs')
            report.update(native_sha256=native, source_tree=candidate['source_tree'],
                          runtime_review_sha256=sha(args.runtime_review.read_bytes()),
                          runtime_artifact_sha256=build['artifact_sha256'],
                          original_workflow_sha256=sha(frozen(args.source, '.github/workflows/megaflora-008-qualification.yml')))
            report['lanes'] = {lane: reduce_lane(z, lane, args.source, native) for lane in ('frames', 'functional')}
            if 'evidence/recipes.log' in z.namelist():
                log = z.read('evidence/recipes.log').decode('utf-8-sig')
                records = [json.loads(line.split(' ', 1)[1]) for line in log.splitlines() if line.startswith('LIVING_LANDSCAPES_006_RESULT ')]
                report['recipe_completion'] = records
                require(len(records) == 1 and records[0]['ok'] and not records[0]['failures'], 'Actual recipe process failed')
            else:
                raise ValueError('Actual recipe process evidence is missing')
            report['status'] = ('PASS-SOURCE-LIVING-GRAPHICAL' if all(lane['status'] == 'PASS-SOURCE-GRAPHICAL-LANE'
                                for lane in report['lanes'].values()) else 'FAIL-SOURCE-LIVING-GRAPHICAL')
    except BaseException as error:
        report.update(status='FAIL-INDEPENDENT-REVIEW', error=str(error))
        raise
    finally:
        args.output.write_text(json.dumps(report, sort_keys=True, indent=2) + '\n')
    print(json.dumps({key: report[key] for key in ('status', 'source_commit', 'platform', 'artifact_id')}, indent=2))
    return report['status'] == 'PASS-SOURCE-LIVING-GRAPHICAL'


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ('archive', 'runtime-review', 'runtime-archive', 'output'):
        parser.add_argument('--' + key, required=True, type=Path)
    for key in ('sha', 'source', 'run', 'artifact-id'):
        parser.add_argument('--' + key, required=True)
    parser.add_argument('--platform', choices=('linux', 'windows'), required=True)
    raise SystemExit(0 if review(parser.parse_args()) else 1)
