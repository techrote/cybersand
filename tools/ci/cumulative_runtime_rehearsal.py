#!/usr/bin/env python3
"""Independent apparatus-only rehearsal. Never a replacement for product qualification."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / 'tools/cumulative_runtime_preflight'),
                 str(ROOT / 'tools/rapier_production'),
                 str(ROOT / 'tools/rapier_synthesis')]
import custody
import fetch_builds
import native_runtime
import package_evaluator as producer
import package_artifact_review as artifact
import package_windows as retained
import package_window_close as window_close
import qualify_application as application
import run_candidate_adversarial as admission

SCHEMA = 'cybersand.cumulative-runtime-delivery-rehearsal.v1'
PRIMARY = 'Open CyberSand Cumulative Workbench.cmd'
RECIPE = (
    '.github/workflows/cumulative-runtime-delivery-001.yml',
    'tools/cumulative_runtime_preflight/custody.py',
    'tools/ci/run_timed_command.py', 'tools/ci/execution_policy.py',
    'tools/ci/execution_telemetry.py', 'tools/ci/godot_timeout_diagnostics.py',
    'godot/tests/support/ci_execution_policy.json',
    'tools/ci/native_candidate_identity.py',
    'tools/rapier_production/native_runtime.py',
    'tools/rapier_production/run_candidate_adversarial.py',
)

def json_write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    custody.write_new(path, value)

def source():
    return admission.git(ROOT, 'rev-parse', 'HEAD')

def select(args):
    # The producer job must have completed successfully, even if its separate
    # application and extraction qualification jobs are still running.
    api = fetch_builds.API
    with fetch_builds.request(f'{api}/actions/runs/{args.run}') as response:
        run = json.load(response)
    custody.require(run.get('path', '').split('@')[0] == RECIPE[0] and
                    run.get('run_attempt') == args.attempt, 'Wrong producer workflow/attempt')
    with fetch_builds.request(f'{api}/actions/runs/{args.run}/attempts/{args.attempt}/jobs?per_page=100') as response:
        jobs = json.load(response)['jobs']
    passed = [j for j in jobs if j['name'] == 'native-build (windows)' and
              j['status'] == 'completed' and j['conclusion'] == 'success']
    custody.require(len(passed) == 1, 'Exact Windows producer has not passed')
    build = run['head_sha']
    custody.require(admission.SHA1.fullmatch(build), 'Malformed producer SHA')
    for path in RECIPE:
        original = admission.blob(ROOT, build, path)
        candidate = admission.blob(ROOT, source(), path)
        custody.require(original == candidate == (ROOT / path).read_bytes(),
                        'Native producer recipe differs: ' + path)
    name = f'cumulative-runtime-native-windows-{args.run}-{args.attempt}'
    with fetch_builds.request(f'{api}/actions/runs/{args.run}/artifacts?per_page=100') as response:
        matches = [a for a in json.load(response)['artifacts'] if a['name'] == name]
    custody.require(len(matches) == 1, 'Missing or ambiguous producer archive')
    a = matches[0]
    digest = a.get('digest', '')
    custody.require(digest.startswith('sha256:') and admission.SHA256.fullmatch(digest[7:]),
                    'Missing producer archive digest')
    row = {'source': build, 'run_id': args.run, 'artifact_id': a['id'],
           'zip_sha256': digest[7:], 'artifact_name': name, 'manifest_member': 'native-candidate.json'}
    fetch_builds.metadata(row, a)
    chosen = admission.strict_json(ROOT / 'tools/cumulative_mechanical/runtime-selection.json')
    chosen['platforms']['windows']['native'] = row
    chosen['scope'] = 'Apparatus only; exact passed native producer and unchanged recipe; no qualification credit'
    json_write(args.output, chosen)

def seal_archive(root, archive, manifest):
    artifact.write_manifest(root, manifest)
    expected = set(manifest['files_sha256']) | artifact.METADATA
    with zipfile.ZipFile(archive, 'x', compression=zipfile.ZIP_DEFLATED, compresslevel=6) as z:
        for name in sorted(expected):
            z.write(root / name, name)
    return {'schema': SCHEMA, 'source': manifest['source_commit'], 'tree': manifest['source_tree'],
            'zip': archive.name, 'sha256': admission.digest(archive), 'bytes': archive.stat().st_size,
            'manifest_sha256': admission.digest(root / artifact.MANIFEST),
            'product_qualification': False, 'owner_physical_acceptance': False, 'disposition': 'Draft/HOLD'}

def assemble(a):
    custody.require(os.name == 'nt', 'Assembly rehearsal must use Windows')
    source_sha = source()
    current = application.source_custody()
    native = native_runtime.verify(ROOT, a.native_build, 'windows')
    custody.verify(ROOT, a.native_custody, a.native_build, 'windows')
    console, engine = retained.prepare_godot(a.godot_archive.resolve())
    gui = console.with_name(console.name.replace('_console.exe', '.exe'))
    selection = admission.strict_json(a.selection)
    backend = admission.verify_build(ROOT, a.rapier_build, selection['platforms']['windows']['backend']['source'], console)
    output, archive = a.output.resolve(), a.zip.resolve()
    custody.require(not output.exists() and not archive.exists(), 'Fresh destinations required')
    output.mkdir(parents=True); archive.parent.mkdir(parents=True, exist_ok=True)
    retained.desktop.verify_vc_runtime(a.vc_runtime)
    names = ['godot', 'native', 'examples/worldgen', 'tools/rapier_production', 'tools/rapier_synthesis',
             'tools/rapier_mechanical_consumers', 'tools/rapier_consumer_contracts',
             'tools/cumulative_mechanical', 'tools/cumulative_runtime_preflight', 'tools/ci',
             'tools/build_native_extension.sh', 'tools/build_native_extension_windows.sh',
             'tools/build_pinned_godot_cpp.sh', 'tools/requirements-build.txt', 'tools/toolchains',
             'docs/architecture/rapier-owned-physics-sessions.md', 'docs/operations/rapier-production-convergence.md',
             'docs/operations/mechanical-consumer-convergence.md', 'docs/architecture/mechanical-consumers.md',
             'docs/architecture/mechanical-consumer-adapters.md', 'docs/architecture/workbench-mechanical-material.md',
             'third_party/godot-runtime.lock.json', 'third_party/native-toolchain.lock.json',
             'third_party/rapier-bvh-build.lock.json', 'third_party/patches',
             'research/rapier-backend-repair-001', 'THIRD_PARTY_NOTICES.md', 'LICENSE_STATUS.md']
    retained.desktop.stage_project_archive(retained.desktop.committed_archive(names, root=ROOT), None, output, root=ROOT)
    omitted = retained.omit_regenerated_imports(output)
    for build in (backend, native):
        target = output / 'godot' / build['runtime_path']
        target.unlink(); shutil.copy2(build['library'], target)
        custody.require(admission.digest(target) == build['runtime_sha256'], 'Runtime staging changed')
    # Historical production declarations are references only. The original
    # verified candidate manifests identify the actual staged binaries.
    for rel in ('godot/addons/cybersand_native/runtime-provenance.json',
                'godot/addons/godot-rapier2d/runtime-provenance.windows.json'):
        path = output / rel
        path.rename(path.with_name(path.stem + '.reference.json'))
    for binary in (console, gui):
        shutil.copy2(binary, output / binary.name)
    for name in ('LICENSE.txt', 'COPYRIGHT.txt'):
        shutil.copy2(a.engine_notices / name, output / ('Godot-' + name))
    vc = retained.desktop.stage_vc_runtime(a.vc_runtime, output)
    for path, name in ((a.rapier_build, 'backend-build.json'), (a.native_build, 'native-candidate.json'),
                       (a.native_custody, 'native-input-custody.json'), (a.selection, 'runtime-selection.json'),
                       (a.acquisition, 'artifact-custody.json')):
        shutil.copy2(path, output / name)
    (output / 'READ-ME.md').write_text(
        '# CyberSand cumulative runtime apparatus rehearsal\n\n'
        '**Experimental / Draft / HOLD. Not product qualified.**\n\n'
        'Exact source: ' + source_sha + '\n\n'
        'Use Open CyberSand Cumulative Workbench.cmd. No compiler or installed Godot required. '
        'This archive is not a production publication or owner acceptance; original application, physical and science obligations remain open.\n',
        encoding='utf-8')
    producer.write_launchers(output, source_sha, console.name, 'cumulative-mechanical')
    # Every launch is writable but isolated from the owner profile by default.
    # The reviewer supplies fresh APPDATA/LOCALAPPDATA through an explicit root.
    script = output / 'Start Physics Workshop.ps1'
    text = script.read_text(encoding='utf-8')
    needle = "    $engine = Join-Path $root "
    custody.require(text.count(needle) == 1, 'Unexpected inherited launcher structure')
    isolation = '''    $profileRoot = $env:CYBERSAND_REHEARSAL_PROFILE_ROOT
    if ([string]::IsNullOrWhiteSpace($profileRoot)) {
        $profileRoot = Join-Path ([IO.Path]::GetTempPath()) ('CyberSand-Rehearsal-' + [Guid]::NewGuid().ToString('N'))
    }
    $profileRoot = [IO.Path]::GetFullPath($profileRoot)
    if ($profileRoot.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase)) { throw 'Profile must be outside the sealed payload' }
    $env:APPDATA = Join-Path $profileRoot 'Roaming'
    $env:LOCALAPPDATA = Join-Path $profileRoot 'Local'
    [IO.Directory]::CreateDirectory($env:APPDATA) | Out-Null
    [IO.Directory]::CreateDirectory($env:LOCALAPPDATA) | Out-Null
    Write-Output ('CYBERSAND_REHEARSAL_PROFILE ' + $profileRoot)
'''
    script.write_text(text.replace(needle, isolation + needle), encoding='utf-8', newline='\r\n')
    manifest = {'schema': artifact.SCHEMA, 'production_schema': SCHEMA, 'source_commit': source_sha,
                'source_tree': admission.git(ROOT, 'rev-parse', 'HEAD^{tree}'), 'disposition': 'Draft/HOLD',
                'owner_physical_acceptance': False, 'product_qualification': False,
                'scene': 'res://rapier_synthesis.tscn', 'primary_launcher': PRIMARY,
                'primary_scene': 'res://main.tscn', 'engine': engine, 'runtime': {'native': native, 'rapier': backend},
                'vc_runtime_sha256': vc, 'omitted_regenerated_imports_sha256': omitted,
                'files_sha256': retained.inventory(output)}
    custody.require(current == application.source_custody(), 'Application source changed during staging')
    receipt = seal_archive(output, archive, manifest)
    json_write(archive.with_suffix('.json'), receipt)

def verify_archive(archive, receipt, source_sha, tree):
    custody.require(receipt['schema'] == SCHEMA and receipt['source'] == source_sha and receipt['tree'] == tree
                    and receipt['zip'] == archive.name and receipt['product_qualification'] is False
                    and receipt['owner_physical_acceptance'] is False and receipt['disposition'] == 'Draft/HOLD',
                    'Rehearsal receipt identity differs')
    custody.require(admission.digest(archive) == receipt['sha256'] and archive.stat().st_size == receipt['bytes'],
                    'Archive digest or length differs')
    with zipfile.ZipFile(archive) as z:
        names = z.namelist()
        custody.require(len(names) == len(set(n.casefold() for n in names)) and z.testzip() is None,
                        'Duplicate archive entry or CRC failure')
        raw = z.read(artifact.MANIFEST)
        custody.require(hashlib.sha256(raw).hexdigest() == receipt['manifest_sha256'] ==
                        z.read(artifact.SEAL).decode().strip(), 'Manifest seal differs')
        # Strict JSON reader refuses duplicate keys and nonfinite values.
        import review_evaluator
        manifest = review_evaluator.strict_payload(raw)
        custody.require(manifest['schema'] == artifact.SCHEMA and manifest['production_schema'] == SCHEMA and
                        manifest['source_commit'] == source_sha and manifest['source_tree'] == tree and
                        manifest['product_qualification'] is False and manifest['owner_physical_acceptance'] is False and
                        manifest['primary_launcher'] == PRIMARY and manifest['primary_scene'] == 'res://main.tscn',
                        'Rehearsal manifest identity differs')
        expected = manifest['files_sha256']
        custody.require(set(names) == set(expected) | artifact.METADATA and PRIMARY in expected,
                        'Missing or extra package members')
        for name, sha in expected.items():
            custody.require(hashlib.sha256(z.read(name)).hexdigest() == sha, 'Payload hash mismatch: ' + name)
    return manifest

def review(a):
    custody.require(os.name == 'nt', 'Independent extracted execution requires Windows')
    receipt = admission.strict_json(a.receipt)
    manifest = verify_archive(a.zip, receipt, source(), admission.git(ROOT, 'rev-parse', 'HEAD^{tree}'))
    evidence = a.output.resolve()
    evidence.mkdir(parents=True)
    cwd = evidence / 'unrelated cwd'; cwd.mkdir()
    result = {'schema': SCHEMA, 'source': source(), 'tree': manifest['source_tree'],
              'product_qualification': False, 'owner_physical_acceptance': False,
              'archive_sha256': receipt['sha256'], 'ok': False, 'paths': []}
    report = evidence / 'rehearsal.json'
    def save():
        report.write_text(json.dumps(result, indent=2, sort_keys=True) + '\n', encoding='utf-8')
    save()
    try:
        for label, folder in [('short', 'cs'), ('spaced', 'Cyber Sand portable rehearsal')]:
            dest = (Path(os.environ['RUNNER_TEMP']) / ('cs-' + os.environ['GITHUB_RUN_ID'] + '-' + folder)).resolve()
            custody.require(not dest.exists(), 'Extraction must be fresh')
            fetch_builds.extract(a.zip, dest)
            expected = manifest['files_sha256']
            custody.require(retained.inventory(dest) == expected, 'Extracted inventory differs')
            profile = evidence / (label + '-profile')
            env = os.environ.copy()
            env.update(CYBERSAND_REHEARSAL_PROFILE_ROOT=str(profile),
                       CYBERSAND_LAUNCH_READY_RECEIPT=str(evidence / (label + '-ready.json')),
                       CYBERSAND_LAUNCH_QUIT_AFTER_READY='0', CYBERSAND_SOURCE_REVISION=source(),
                       CYBERSAND_EVALUATOR_RENDERER='plain')
            run = window_close.run(dest, cwd, 'Godot_v4.7-stable_win64.exe', 'res://main.tscn', evidence,
                                   timeout=90, launcher=PRIMARY, ready_marker='WORKBENCH_LAUNCH_READY',
                                   label=label + '-actual-gui', environment=env,
                                   required_ready={'workbench_installed': True, 'production_owned_requested': True})
            result['paths'].append({'label': label, 'path': str(dest), 'process': run})
            save()
            custody.require(run['ok'] and run['joined'] and run['returncode'] == 0 and not run['timed_out']
                            and run['wm_close'] and all(w['pid'] != run['pid'] for w in run['wm_close']),
                            'Actual GUI natural retirement failed: ' + label)
            custody.require((profile / 'Roaming').is_dir() and (profile / 'Local').is_dir(), 'Isolated profile absent')
            removed = retained.clean_generated_products(dest, expected)
            custody.require(retained.inventory(dest) == expected, 'Post-execution immutable payload differs')
            for name in artifact.METADATA:
                with zipfile.ZipFile(a.zip) as z:
                    custody.require((dest / name).read_bytes() == z.read(name), 'Post-execution seal differs')
            result['paths'][-1].update(post_integrity=True, generated_products=removed)
            save()
        result['ok'] = True
    finally:
        save()

def main():
    p = argparse.ArgumentParser(description=__doc__)
    sub = p.add_subparsers(dest='command', required=True)
    s = sub.add_parser('select')
    s.add_argument('--run', type=int, required=True); s.add_argument('--attempt', type=int, required=True)
    s.add_argument('--output', type=Path, required=True)
    a = sub.add_parser('assemble')
    for name in ('godot-archive', 'native-build', 'native-custody', 'rapier-build', 'selection', 'acquisition',
                 'engine-notices', 'vc-runtime', 'output', 'zip'):
        a.add_argument('--' + name, type=Path, required=True)
    v = sub.add_parser('review')
    for name in ('zip', 'receipt', 'output'):
        v.add_argument('--' + name, type=Path, required=True)
    args = p.parse_args()
    {'select': select, 'assemble': assemble, 'review': review}[args.command](args)

if __name__ == '__main__':
    main()
