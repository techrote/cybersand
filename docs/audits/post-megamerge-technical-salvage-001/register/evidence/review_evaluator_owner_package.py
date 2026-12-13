"""Read-only verification of the current #1010 ordinary Windows package artifacts."""
import hashlib
import io
import json
from pathlib import Path
import subprocess
import zipfile

ROOT = Path(__file__).resolve().parent
REPO = Path('/tmp/cybersand-salvage-evaluator')
SOURCE = '21ed4298f65e9aeae825dbebc564e91187b49ddd'
TREE = 'bce2535d87a7a93b078f592c2e98e71f505e8d92'
PACKAGE_ID = 16659268526
EVIDENCE_ID = 16659881304
metadata = {a['id']: a for a in json.loads((ROOT/'evaluator-ordinary-art-artifacts.json').read_text())['artifacts']}
digest = lambda data: hashlib.sha256(data).hexdigest()
artifacts = []
for aid in (PACKAGE_ID, EVIDENCE_ID):
    path = ROOT/f'evaluator-ordinary-{aid}.zip'
    actual = hashlib.file_digest(path.open('rb'), 'sha256').hexdigest()
    assert actual == metadata[aid]['digest'].removeprefix('sha256:')
    assert path.stat().st_size == metadata[aid]['size_in_bytes']
    with zipfile.ZipFile(path) as archive:
        assert archive.testzip() is None
        assert len(archive.namelist()) == len(set(archive.namelist()))
        members = len(archive.namelist())
    artifacts.append({'id':aid, 'name':metadata[aid]['name'], 'sha256':actual,
                      'size':path.stat().st_size, 'members':members, 'zip_crc':'passed'})

with zipfile.ZipFile(ROOT/f'evaluator-ordinary-{PACKAGE_ID}.zip') as outer:
    data = outer.read('art-workbench-collaborative-002-windows.zip')
    sidecar = outer.read('art-workbench-collaborative-002-windows.zip.sha256').decode().split()[0]
    assert digest(data) == sidecar
    inner_size = len(data)
    with zipfile.ZipFile(io.BytesIO(data)) as package:
        prefix = 'art-workbench-collaborative-002-windows/'
        manifest_data = package.read(prefix+'candidate-manifest.json')
        manifest = json.loads(manifest_data)
        assert manifest['source_commit'] == SOURCE and manifest['source_tree'] == TREE
        assert manifest['status'] == 'Draft/HOLD' and manifest['automatic_model_requests'] is False
        assert manifest['native_source_unchanged'] is True
        expected_members = {prefix+n for n in manifest['files_sha256']} | {prefix+'candidate-manifest.json'}
        assert set(package.namelist()) == expected_members
        assert len(package.namelist()) == len(expected_members)
        for relative, expected in manifest['files_sha256'].items():
            assert digest(package.read(prefix+relative)) == expected, relative
        paths = ['godot/tests/run_art_owner_evaluator.gd',
                 'godot/tests/test_art_owner_evaluator_early_close.gd',
                 'godot/tests/test_art_owner_evaluator_sessions.gd',
                 'godot/tests/test_art_owner_evaluator_transition_close.gd',
                 'godot/scripts/main.gd', 'godot/scripts/feature_launcher.gd',
                 'godot/scripts/feature_navigation.gd']
        source_checks = []
        for relative in paths:
            committed = subprocess.check_output(['git','show',SOURCE+':'+relative],cwd=REPO)
            actual = package.read(prefix+relative)
            assert actual == committed, relative
            source_checks.append({'path':relative, 'sha256':digest(actual),
                                  'git_blob':subprocess.check_output(
                                      ['git','rev-parse',SOURCE+':'+relative],cwd=REPO,text=True).strip()})
        proof = json.loads(package.read(prefix+'APPLICATION-QUALIFICATION.json'))
        assert proof['candidate_source_commit'] == SOURCE and proof['candidate_source_tree'] == TREE
        assert proof['mode'] == 'full_required' and proof['reuse'] is False
        qualifications = []
        for mode in ('headless','displayed'):
            receipt = json.loads(package.read(prefix+f'qualification/collaborative-{mode}.json'))
            assert receipt['source'] == {'commit':SOURCE,'tree':TREE,'tracked_source_clean':True}
            assert receipt['status'] == 'passed' and receipt['model_calls'] == 0
            assert receipt['graphical'] is (mode == 'displayed')
            admission = receipt['runtime']['source_admission']
            assert admission['status'] == 'passed'
            assert admission['source_commit'] == SOURCE and admission['source_tree'] == TREE
            assert admission['materialized_pair']['native_source_inputs'] == 228
            for relative, expected in receipt['runtime']['payloads'].items():
                assert manifest['files_sha256'][relative] == expected
            assert manifest['files_sha256']['Godot_v4.7-stable_win64_console.exe'] == receipt['runtime']['godot_sha256']
            assert len(receipt['cases']) == 9
            for case in receipt['cases']:
                assert case['status'] == 'passed' and case['exit_code'] == 0
                assert case['timed_out'] is False and not case['error']
            qualifications.append({'mode':mode,'cases':len(receipt['cases']),
                                   'checks':[{'name':c['name'],'checks':c['result'].get('checks')} for c in receipt['cases']],
                                   'source_admission':admission, 'runtime':receipt['runtime']})
        native = json.loads(package.read(prefix+'godot/addons/cybersand_native/runtime-provenance.json'))
        assert len(native['source_inputs']) == 228

with zipfile.ZipFile(ROOT/f'evaluator-ordinary-{EVIDENCE_ID}.zip') as evidence:
    selected = {}
    raw_hashes = {}
    for name in evidence.namelist():
        if name.startswith('installed-evaluator/'):
            raw = evidence.read(name)
            raw_hashes[name] = digest(raw)
            if name.endswith('.json'):
                selected[name.rsplit('/',1)[1]] = json.loads(raw)
    execution = selected['installed-execution.json']
    result = selected['installed-result.json']
    timing = selected['art-responsiveness.json']
    modules = selected['runtime-modules.json']
    assert execution['source_commit'] == SOURCE and execution['timed_out'] is False
    assert type(execution['exit_code']) is int and execution['exit_code'] == 0
    assert execution['watchdog_seconds'] == 240
    assert execution['launcher_working_directory_outside_package'] is True
    assert ' ' in execution['package_directory']
    assert result['status'] == 'passed' and result['actual_launcher'] is True
    assert result['source_commit'] == SOURCE and result['display'] == 'Windows'
    assert result['automatic_model_requests'] is False
    assert timing['source_commit'] == SOURCE and timing['display'] == 'Windows'
    assert timing['teardown_completed'] is True and timing['automatic_requests'] is False
    ready = [e for e in timing['events'] if e['event'] == 'workbench_ready']
    assert len(ready) == 1 and timing['events'][-1]['event'] == 'teardown_completed'
    assert modules['status'] == 'passed' and modules['source_commit'] == SOURCE and modules['source_tree'] == TREE
    assert modules['error'] is None and modules['enumeration_error_count'] == 0
    for row in [modules['executable'],*modules['modules']]:
        assert row['status'] == 'verified'
        assert row['packaged_sha256'] == row['expected_sha256'] == row['observed_sha256']
        assert row['packaged_sha256'] == manifest['files_sha256'][row['relative_path']]
        assert row['observed_path'].casefold() == row['expected_path'].casefold()
    imports = selected['installed-import-descriptors.json']
    assert imports['source_commit'] == SOURCE and imports['before'] == imports['after']
    assert selected['installed-examples.json']['actual_installer'] is True
    assert selected['installed-examples.json']['package_local_only'] is True
    warnings = {}
    for name in ('installed-evaluator/import.log','installed-evaluator/workbench.log'):
        text = evidence.read(name).decode('utf8',errors='replace')
        assert 'SCRIPT ERROR:' not in text and 'Parse Error:' not in text
        warnings[name] = [line for line in text.splitlines() if 'ERROR:' in line or 'WARNING:' in line]
    receipts_path = ROOT/'evaluator-installed-owner-receipts.json'
    receipts_path.write_text(json.dumps(selected,indent=2)+'\n')

review = {'scope':'Current #1010 source only; ordinary Art delivered Windows package and installed-launcher smoke',
          'source':SOURCE,'tree':TREE,'run':49073173217,'windows_job':150952244739,'status':'passed',
          'artifacts':artifacts,'inner_package_sha256':sidecar,'inner_package_bytes':inner_size,
          'inner_package_filename':'art-workbench-collaborative-002-windows.zip',
          'startup_command':'art-workbench-collaborative-002-windows/Open Workbench.cmd',
          'download_url':'https://github.com/techrote/cybersand/actions/runs/49073173217/artifacts/16659268526',
          'manifest_sha256':digest(manifest_data),'manifest_files_verified':len(manifest['files_sha256']),
          'selected_product_files_compared_to_git':source_checks,
          'qualification_mode':proof['mode'],'fresh_qualification_receipts':qualifications,
          'native_source_inputs':228,'source_bound_runtime':manifest['native_sha256'],
          'installed_launcher':execution,'installed_result':result,
          'installed_readiness_usec':ready[0]['elapsed_usec'],'installed_teardown_completed':True,
          'installed_raw_sha256':raw_hashes,'installed_receipts_file':receipts_path.name,
          'import_descriptors_unchanged':True,'host_audio_fallback_messages':warnings,
          'module_paths':'Godot, local VC runtime, native and Rapier observed at exact package paths and hashes',
          'module_probe_cleanup':modules['cleanup'],
          'limits':['Actual installed launcher exited naturally with code 0; separate module-inspection process was intentionally terminated after observation.',
                    'Runner WASAPI audio device was unavailable and Godot fell back to dummy audio; this is not audio hardware qualification.',
                    'No physical owner acceptance, live provider service, full #939 session-package programme, #1002 or #1007 cumulative-package credit.',
                    'All 2374 package file hashes were checked; seven selected product files were additionally compared to exact committed Git objects.']}
(ROOT/'evaluator-owner-package-review.json').write_text(json.dumps(review,indent=2)+'\n')
print(json.dumps({k:review[k] for k in ('status','source','tree','inner_package_sha256','inner_package_bytes','manifest_files_verified','installed_readiness_usec','installed_teardown_completed')}))
