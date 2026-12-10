"""Replay the late original five-population full-history visual artifact.

This adds a review receipt; all original producers, readers and evidence remain
unchanged. The packed float32 oracle comparison uses its original tolerances.
"""
from pathlib import Path
from copy import deepcopy
import collections
import hashlib
import importlib
import importlib.util
import json
import subprocess
import sys
import zipfile

ROOT = Path('/workspace/scratch/f9fd77497bad')
REPO = ROOT / 'cybersand'
FOLDER = 'water-original-visual-48612375926'
sha = lambda value: hashlib.sha256(value).hexdigest()

def git(*args):
    return subprocess.check_output(['git', '-C', str(REPO), *args])

p = ROOT / '006a-evidence' / FOLDER
custody = json.loads((p / 'ARTIFACT-CUSTODY.json').read_text())
archive = p / 'original-artifact.zip'
assert sha(archive.read_bytes()) == custody['archive_sha256'] == custody['provider']['digest'].split(':')[1]
assert custody['archive_sha256'] == '82939475cc58a5397c19706fe23a818a5289e140711e7ef866ceff52d5205598'
with zipfile.ZipFile(archive) as z:
    members = {item['path']: item for item in custody['members']}
    assert len(z.namelist()) == len(set(z.namelist())) == len(members) == 216
    assert set(z.namelist()) == set(members)
    for name, item in members.items():
        raw = z.read(name)
        assert sha(raw) == item['sha256'] and len(raw) == item['bytes'], name

    control = json.loads(z.read('original/original-full-history.json'))
    source, tree = control['source']['commit'], control['source']['tree']
    assert source == custody['provider']['workflow_run']['head_sha'] == 'c87c4ee2ee09e74bc11da930bcc0a18e73ebf5de'
    assert tree == git('rev-parse', source + '^{tree}').decode().strip()
    assert control['status'] == 'passed' and control['original_exit_code'] == 0 and control['experiment'] == 'visual'
    assert control['application_admission'] is False and control['physical_acceptance'] is False

    batch = subprocess.Popen(['git', '-C', str(REPO), 'cat-file', '--batch'], stdin=subprocess.PIPE,
                             stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    cache = {}
    def blob(ref, path):
        key = ref + ':' + path
        if key not in cache:
            batch.stdin.write((key + '\n').encode()); batch.stdin.flush()
            header = batch.stdout.readline().decode().strip().split()
            assert len(header) == 3 and header[1] == 'blob', (key, header)
            cache[key] = batch.stdout.read(int(header[2]))
            assert batch.stdout.read(1) == b'\n'
        return cache[key]

    for path, digest in control['source']['inputs'].items():
        assert sha(blob(source, path)) == digest, path
    for path, info in control['observer_inputs'].items():
        data = blob(source, path)
        assert sha(data) == info['sha256'] and len(data) == info['bytes'], path
        # Pure replay imports local source. Refuse silently importing a later reader.
        if path.endswith('.py'):
            assert (REPO / path).read_bytes() == data, path
    registration = control['registration']
    baseline = registration['baseline']
    assert baseline == 'cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'
    for path, info in registration['original_inputs'].items():
        assert sha(blob(source, path)) == info['executed_sha256'], path
        assert sha(blob(baseline, path)) == info['baseline_sha256'], path
        if path.endswith('.py'):
            assert (REPO / path).read_bytes() == blob(source, path), path
    for path in ('godot/tests/probe_foundation_palette_full_history.gd',
                 'tools/ci/probe_foundation_full_history_visual.py'):
        assert blob(source, path) == blob(baseline, path), path
    batch.stdin.close()
    assert batch.wait(timeout=30) == 0

    out = ROOT / 'specialist2-parser/visual-original-reader-inputs'
    out.mkdir(exist_ok=True)
    for name in z.namelist():
        if (name.startswith('original/original/standalone-project/')
                or name in ('original/original/experiment.json', 'original/original/frozen-p3-palette.gdshader')
                or (name.startswith('original/original/') and name.endswith('/probe_foundation_palette_full_history.log'))
                or (name.startswith('original/child-observations/') and name.endswith('.json'))):
            target = out / name
            assert target.resolve().is_relative_to(out.resolve())
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(z.read(name))

    module_path = REPO / 'tools/admission_003/shader_compiler_006a/qualification/run_original_full_history.py'
    assert sha(module_path.read_bytes()) == control['observer_inputs'][str(module_path.relative_to(REPO))]['sha256']
    sys.path.insert(0, str(module_path.parent))
    spec = importlib.util.spec_from_file_location('original_visual_006a_review', module_path)
    module = importlib.util.module_from_spec(spec); spec.loader.exec_module(module)
    replay = module.validate_original(out / 'original/original', 'visual', source)
    assert replay == control['readback']
    cache_replay = module.validate_child_custody(out / 'original/child-observations', source, tree, 5)
    assert cache_replay == control['cache_custody']

    experiment = json.loads(z.read('original/original/experiment.json'))
    assert experiment['focused_watchdogs'] == {'smoke': 600, 'full': 1200}
    expected = [('smoke-opaque', 4, 600), ('smoke-transparent', 4, 600),
                ('full-opaque', 48, 1200), ('full-transparent', 48, 1200), ('full1080-row-wrap', 2, 1200)]
    assert [case['name'] for case in experiment['cases']] == [row[0] for row in expected]
    populations = []
    all_rows = []
    for case, (name, count, deadline) in zip(experiment['cases'], expected, strict=True):
        proc, rows, footer = case['process'], case['result']['rows'], case['result']['summary']
        assert proc['natural_completion'] and proc['returncode'] == 0 and proc['timeout_kind'] is None
        assert proc['timeout_seconds'] == deadline and proc['seconds'] < deadline
        assert len(rows) == count and footer['adverse_rows'] == count
        assert all(row['first_matches_steady'] and row['adverse_control_differs'] and row['candidate_natural_draw_delta'] > 0 for row in rows)
        diffs = [row[k] for row in rows for k in ('first_draw', 'steady')]
        populations.append({'name': name, 'rows': count, 'comparisons': len(diffs),
                            'process': {k: proc[k] for k in ('status', 'returncode', 'natural_completion', 'timeout_kind', 'timeout_seconds', 'seconds')},
                            'snapshot_blend_counts': dict(collections.Counter(row['snapshot_blend'] for row in rows)),
                            'raster_rows': sum(row['requested_raster'] for row in rows),
                            'full_history_side_rows': sum(row['cache']['side_active'] for row in rows),
                            'max_relative_rgb': max(item['max_relative_rgb'] for item in diffs),
                            'max_alpha': max(item['max_alpha'] for item in diffs),
                            'max_RGBA8_code_delta': max(item['max_rgba8_code_delta'] for item in diffs),
                            'exact_oracle_comparisons': sum(item['exact'] for item in diffs),
                            'all_first_images_equal_their_steady_images': True,
                            'all_changed_player_adverse_controls_differ': True,
                            'summary': footer})
        all_rows.extend(rows)
    assert len(all_rows) == 106 and sum(item['comparisons'] for item in populations) == replay['visual_comparisons'] == 212
    assert sum(row['snapshot_blend'] == 1.0 for row in all_rows) == 24
    assert sum(row['cache']['side_active'] for row in all_rows) == 82

    # Independently retain the original reader's refusals using the actual new
    # first population, with mutation in memory and no change to provider bytes.
    original = importlib.import_module('probe_foundation_full_history_visual')
    first = experiment['cases'][0]
    first_raw = z.read('original/original/' + first['name'] + '/' + first['process']['log']).decode()
    def change_marker(raw, marker, mutation):
        result = []
        for line in raw.splitlines():
            if line.startswith(marker):
                value = json.loads(line[len(marker):]); mutation(value)
                line = marker + json.dumps(value, separators=(',', ':'))
            result.append(line)
        return '\n'.join(result) + '\n'
    footer_marker, row_marker = 'FOUNDATION_FULL_HISTORY ', 'FOUNDATION_FULL_HISTORY_ROW '
    mutations = {
        'missing_terminal': lambda s: '\n'.join(line for line in s.splitlines() if not line.startswith(footer_marker)),
        'duplicate_terminal': lambda s: s + next(line for line in s.splitlines() if line.startswith(footer_marker)) + '\n',
        'missing_rows': lambda s: '\n'.join(line for line in s.splitlines() if not line.startswith(row_marker)),
        'wrong_variant': lambda s: change_marker(s, footer_marker, lambda r: r.update(candidate_variant_sha256='0' * 64)),
        'wrong_reference': lambda s: change_marker(s, footer_marker, lambda r: r.update(reference_source_sha256='0' * 64)),
        'wrong_backend': lambda s: change_marker(s, footer_marker, lambda r: r.update(driver='opengl3')),
        'relaxed_code_unit': lambda s: change_marker(s, row_marker, lambda r: r['first_draw'].update(max_rgba8_code_delta=2)),
        'relaxed_RGB': lambda s: change_marker(s, row_marker, lambda r: r['first_draw'].update(max_relative_rgb=0.1)),
        'relaxed_alpha': lambda s: change_marker(s, row_marker, lambda r: r['steady'].update(max_alpha=0.1)),
        'lost_first_steady_identity': lambda s: change_marker(s, row_marker, lambda r: r.update(first_matches_steady=False)),
        'lost_adverse_control': lambda s: change_marker(s, row_marker, lambda r: r.update(adverse_control_differs=False)),
        'lost_natural_draw': lambda s: change_marker(s, row_marker, lambda r: r.update(candidate_natural_draw_delta=0)),
        'lost_shared_shader': lambda s: change_marker(s, row_marker, lambda r: r['cache'].update(shader_shared=False)),
        'lost_full_history_side': lambda s: change_marker(s, row_marker, lambda r: r['cache'].update(side_active=False)),
    }
    rejected = []
    for name, mutate in mutations.items():
        try:
            original.validate(mutate(first_raw), experiment['inputs'], True, False, False, experiment['expected_variant_sha256'])
        except RuntimeError as error:
            rejected.append({'name': name, 'reason': str(error)})
        else:
            raise AssertionError('Incorrect visual evidence accepted: ' + name)

    report = {'schema': 'cybersand.006a.specialist2.original-visual-history-review.v1',
              'provider': custody['provider'], 'archive_sha256': custody['archive_sha256'], 'verified_zip_members': len(members),
              'source': source, 'tree': tree, 'source_inputs_verified': len(control['source']['inputs']),
              'observer_inputs_verified': len(control['observer_inputs']), 'original_inputs_verified': len(registration['original_inputs']),
              'original_GDScript_and_Python_readers_exact_B': True, 'local_imported_readers_match_source_seals': True,
              'original_reader_replayed': True, 'child_custody_reader_replayed': True,
              'readback_report_sha256': replay['original_report_sha256'], 'populations': populations,
              'total_rows': 106, 'total_first_and_steady_comparisons': 212, 'changed_player_adverse_controls': 106,
              'reader_adversaries_refused': rejected,
              'original_limits_unchanged': {'max_RGBA8_code_delta': 1, 'max_relative_RGB': 1 / 512, 'max_alpha': 1 / 1024},
              'scope_exceptions': {'settled_endpoints_original_cache_or_direct': 24, 'full_history_side_rows': 82,
                                   'grid_rows': 52, 'physical_side_raster_rows': 54,
                                   'full1080_row_wrap_rows': 2, 'full1080_side_storage': [2048, 2025],
                                   'out_of_range_blend_rows': 8,
                                   'oracle_equality_is_original_tolerance_not_byte_exact': True,
                                   'first_versus_steady_is_exact_for_every_row': True},
              'owned_prelaunch_cache_roots_empty': all(value['configured_roots_empty'] for value in cache_replay['engine_children']),
              'actual_engine_children': len(cache_replay['engine_children']), 'global_driver_GPU_cache_coldness': 'unverified',
              'reference': experiment['reference'], 'scope': experiment['scope'],
              'original_visual_component': 'PASS', 'application_admission': False, 'physical_acceptance': False,
              'not_claimed': ['byte-exact oracle equality', 'Main60 reliability', 'sub45-second startup',
                              'physical GPU gameplay FPS', 'cumulative admission', 'regional/default-domain companions outside this component']}
    target = ROOT / 'specialist2-parser/water-reuse-original-visual-independent-review.json'
    assert not target.exists()
    target.write_text(json.dumps(report, indent=2) + '\n')
    print(json.dumps({'receipt': str(target), 'sha256': sha(target.read_bytes()), 'members': len(members),
                      'rows': 106, 'comparisons': 212, 'adverse_rows': 106, 'reader_adversaries': len(rejected),
                      'source': source, 'result': 'PASS'}, indent=2))
