"""Complete portable focused evaluator made from authenticated sequence-17 tools.

Only pinned dependencies are reused. The complete candidate source, native DLL,
focused original execution receipts and integrity census are newly bound. The
mainline full-delivery verifier and its admission campaign remain unchanged.
"""
from __future__ import annotations

# Admit source caches before importing any repository helper. -B prevents new
# bytecode but does not prevent Python from executing an existing stale cache.
import os as _bootstrap_os
import sys as _bootstrap_sys
_bootstrap_sys.dont_write_bytecode = True
_bootstrap_sys.pycache_prefix = None
_bootstrap_os.environ.pop('PYTHONPYCACHEPREFIX', None)
_bootstrap_os.environ['PYTHONDONTWRITEBYTECODE'] = '1'
_bootstrap_source = _bootstrap_os.path.abspath(_bootstrap_os.path.join(_bootstrap_os.path.dirname(__file__), '../..'))
for _bootstrap_part in ('tools', 'godot'):
    for _bootstrap_directory, _bootstrap_dirs, _bootstrap_files in _bootstrap_os.walk(
            _bootstrap_os.path.join(_bootstrap_source, _bootstrap_part)):
        if any(_bootstrap_os.path.islink(_bootstrap_os.path.join(_bootstrap_directory, name))
               or getattr(_bootstrap_os.path, 'isjunction', lambda _path: False)(
                   _bootstrap_os.path.join(_bootstrap_directory, name))
               for name in (*_bootstrap_dirs, *_bootstrap_files)):
            raise RuntimeError('Linked source entry before helper imports: ' + _bootstrap_directory)
        if any(name.lower().endswith('.pyc') for name in _bootstrap_files):
            raise RuntimeError('Untracked executable Python cache before helper imports: ' + _bootstrap_directory)

import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import stat
import zipfile
import evaluator_update

from support import (BASE_ARCHIVE_SHA256, BASE_MANIFEST_SHA256, BASE_SOURCE, BASE_TREE,
                     MANIFEST, MISSION, ROOT, SCHEMA, base, common, digest, lab, legacy, require, write_json)
from support import focused_driver
run_focus = focused_driver()

SCENES = ('ordinary', 'tower', 'owner_tower', 'resilience_lava', 'resilience_water', 'mixed', 'editing_yard',
          'structural_cut', 'fragment_garden', 'granular_release', 'repeated_destruction', 'population_12')
COMMANDS = {'Open Workbench.cmd': 'ordinary', 'Open Intact Tower.cmd': 'tower',
            'Open Original Owner Tower.cmd': 'owner_tower', 'Open Lava Fragmentation.cmd': 'resilience_lava',
            'Open Dense Water Collision.cmd': 'resilience_water', 'Open Mixed Materials.cmd': 'mixed',
            'Open Editing Yard.cmd': 'editing_yard'}
CLOSURE_COMMANDS = {'Open Workbench.cmd': 'ordinary',
                    'Open Structural Cut.cmd': 'structural_cut',
                    'Open Fragment Garden.cmd': 'fragment_garden',
                    'Open Water Interaction.cmd': 'resilience_water',
                    'Open Granular Obstruction.cmd': 'granular_release',
                    'Open Repeated Destruction.cmd': 'repeated_destruction',
                    'Open Population and Performance.cmd': 'population_12'}
safe = legacy.safe
CLOSURE_MISSION = 'OBJECTSHARD-M4-ADMISSION-CLOSURE-001'
CLOSURE_SCOPE = 'ObjectShard M4 admission closure inventory; production and owner acceptance remain separate'


def qualification_settings(profile):
    require(profile in ('resilience', 'admission-closure'), 'Unknown evaluator qualification profile')
    if profile == 'admission-closure':
        return CLOSURE_MISSION, CLOSURE_SCOPE, run_focus.CLOSURE_CASES
    return MISSION, 'focused resilience only; full admission deferred', run_focus.CASES


def manifest_profile(record):
    profile = record.get('qualification_profile', 'resilience')
    qualification_settings(profile)
    return profile


def commands_for_profile(profile):
    qualification_settings(profile)
    return CLOSURE_COMMANDS if profile == 'admission-closure' else COMMANDS


def command(scene=None, *, verify=False, collect=False):
    require(scene is None or scene in SCENES, 'Unknown focused scene')
    action = 'verify' if verify else 'collect' if collect else 'open'
    extra = '' if scene is None else ' --scene ' + scene
    return ('@echo off\r\nsetlocal DisableDelayedExpansion\r\n'
            'set "PYTHONHOME="\r\nset "PYTHONPATH="\r\nset "PYTHONPYCACHEPREFIX="\r\nset "PYTHONNOUSERSITE=1"\r\nset "PYTHONDONTWRITEBYTECODE=1"\r\n'
            '"%~dp0dependencies\\python\\python.exe" -B "%~dp0source\\tools\\objectshard_resilience\\launcher.py" '
            + action + ' --package "%~dp0."' + extra + ' %*\r\n'
            'set "result=%errorlevel%"\r\n'
            'if not "%result%"=="0" if /i not "%~1"=="--hosted-smoke" pause\r\n'
            'exit /b %result%\r\n').encode('ascii')


def file_map(folder):
    result = {}
    for path in folder.rglob('*'):
        require(not path.is_symlink(), 'Evaluator contains a symlink')
        if path.is_file():
            name = path.relative_to(folder).as_posix()
            safe(name)
            if name not in (MANIFEST, MANIFEST + '.sha256'):
                result[name] = digest(path)
    require(0 < len(result) <= legacy.MAX_FILES and len(result) == len({n.casefold() for n in result}),
            'Missing, excessive or case-ambiguous payload')
    return dict(sorted(result.items()))


def read_manifest(folder):
    record = json.loads((folder / MANIFEST).read_bytes())
    mission, scope, _ = qualification_settings(manifest_profile(record))
    require(record.get('schema') == SCHEMA and record.get('mission') == mission
            and record.get('physical_owner_evaluated') is False and record.get('merge_authorized') is False
            and record.get('objectshard_default_enabled') is False
            and record.get('qualification_scope') == scope,
            'Unknown focused evaluator or changed acceptance scope')
    require((folder / (MANIFEST + '.sha256')).read_text(encoding='ascii') == digest(folder / MANIFEST) + '  ' + MANIFEST + '\n',
            'Manifest digest differs')
    require(common.HEX40.fullmatch(record.get('source_commit', '')) and common.HEX40.fullmatch(record.get('source_tree', '')),
            'Missing exact source identity')
    return record


def verify(folder: Path, *, pristine=True, execute_tools=False):
    folder = folder.resolve(strict=True)
    record = read_manifest(folder)
    expected = record.get('files_sha256', {})
    require(len(expected) == record.get('file_count') and 0 < len(expected) <= legacy.MAX_FILES, 'Missing complete payload census')
    for name, wanted in expected.items():
        path = folder / safe(name)
        require(path.is_file() and not path.is_symlink() and digest(path) == wanted, 'Changed focused payload: ' + name)
    if pristine: require(file_map(folder) == expected, 'Unexpected pristine payload files')
    require(sum((folder / name).stat().st_size for name in expected) == record.get('expanded_bytes') <= legacy.MAX_EXPANDED,
            'Expanded payload identity or bound differs')
    require(record.get('dependency_base') == {'archive_sha256': BASE_ARCHIVE_SHA256, 'manifest_sha256': BASE_MANIFEST_SHA256,
            'source_commit': BASE_SOURCE, 'source_tree': BASE_TREE, 'new_qualification_credit': False},
            'Unknown dependency substrate or transferred acceptance')
    require(digest(folder / 'historical-base/OBJECTSHARD-MAINLINE-EVALUATOR.json') == BASE_MANIFEST_SHA256,
            'Historical dependency substrate manifest changed')
    require(record.get('selectors') == common.SELECTORS and record.get('render_thread') == 'safe', 'Changed architecture selectors')
    engine = record.get('engine', {})
    require(engine.get('version') == base.GODOT_VERSION and engine.get('archive_sha512') == base.GODOT_SHA512,
            'Changed pinned engine')
    for role, name in (('gui', base.GUI), ('console', base.CONSOLE)):
        require(engine.get(role) == {'path': name, 'sha256': base.GODOT_EXECUTABLE_SHA256[name]}
                and digest(folder / name) == engine[role]['sha256'], 'Changed official engine bytes')
        base.pe_x64(folder / name)
    for name, scene in commands_for_profile(manifest_profile(record)).items():
        require((folder / name).read_bytes() == command(scene), 'Changed explicit owner launcher')
    require((folder / 'Verify Evaluator.cmd').read_bytes() == command(verify=True)
            and (folder / 'Collect Results.cmd').read_bytes() == command(collect=True), 'Changed integrity/diagnostic entry point')
    lab.verify_dependencies(folder / 'dependencies', record['offline_authoring'], execute=execute_tools)
    # Exact tracked blobs, complete embedded Git ancestry, native build/input
    # provenance, DLL bytes, pinned Rapier and allowed overlay files are checked
    # by the unchanged readers. Broad feature/M4 gates are not borrowed.
    legacy.verify_source(folder, record)
    _, _, selection = qualification_settings(manifest_profile(record))
    gates = run_focus.verify(folder / 'qualification/focused', folder / 'source', folder / 'provenance/windows', 'windows',
                            selection=selection)
    require(digest(folder / 'qualification/focused' / run_focus.RECORD) == record.get('focused_qualification_sha256')
            and gates.get('rendered') is True, 'Focused Windows graphical execution missing')
    return record


def extract(archive, destination, expected_sha256, *, verify_result=True):
    require(not destination.exists() and digest(archive) == expected_sha256, 'Archive identity differs or output exists')
    with zipfile.ZipFile(archive) as bundle:
        entries = bundle.infolist()
        require(0 < len(entries) <= legacy.MAX_FILES, 'Archive entry bound')
        names, total = set(), 0
        for item in entries:
            name = safe(item.filename).as_posix()
            require(not item.is_dir() and name.casefold() not in names and not item.flag_bits & 1,
                    'Duplicate, directory or encrypted archive member')
            require(((item.external_attr >> 16) & 0o170000) in (0, stat.S_IFREG)
                    and item.file_size <= legacy.MAX_MEMBER, 'Linked or excessive archive member')
            names.add(name.casefold()); total += item.file_size
        require(total <= legacy.MAX_EXPANDED and bundle.testzip() is None, 'Archive size/CRC failure')
        destination.mkdir(parents=True)
        for item in entries:
            target = destination / safe(item.filename)
            target.parent.mkdir(parents=True, exist_ok=True)
            with bundle.open(item) as src, target.open('xb') as dst:
                shutil.copyfileobj(src, dst, 1024 * 1024)
    return verify(destination, execute_tools=os.name == 'nt') if verify_result else None


def closure_owner_guide(identity):
    return f'''# ObjectShard M4 — admission candidate

Application: `{identity['source_commit']}`
Tree: `{identity['source_tree']}`
**Draft/HOLD. Physical Windows acceptance remains pending.**

Extract this complete ZIP into a NEW writable folder and keep its contents
together. No earlier evaluator, installed Python, compiler or SDK is required to
launch it. The package keeps its diagnostics and user data in its own folder;
your earlier evaluators and saved starts are left in place.

Run **Verify Evaluator.cmd** first. Then open one scene at a time. Each structural
demonstration starts paused so that you can inspect it before pressing Play.
Allow the first verification and asset import to complete.

| Launcher | Useful observation |
| --- | --- |
| Open Structural Cut.cmd | Use native Acid at a narrow structural link. Watch released pieces fall, rotate and contact terrain, then corrode a piece again. |
| Open Fragment Garden.cmd | Compare differently sized coherent pieces, contacts and further live edits. |
| Open Water Interaction.cmd | Observe motion, displacement and grounding in Water. Paint and erase Water while running. |
| Open Granular Obstruction.cmd | Remove obstructing terrain with Erase and check that the object resumes responding. |
| Open Repeated Destruction.cmd | Make successive cuts and verify that surviving pieces remain visible and interactive. |
| Open Population and Performance.cmd | Compare the population starts and observe cold, active, settled and post-edit intervals separately. |
| Open Workbench.cmd | Ordinary Workbench control: Preserve Structures starts OFF. |

Pause, single-step and resume during each check. **Restore start** restores the
current authored arrangement, including acknowledged authored edits; selecting
a named demonstration reloads its original recipe. Saved starts are authored
constructions, not exact replay snapshots of moving fragments, velocities,
ongoing reactions or pending transactions.

The Structures diagnostics distinguish native semantic ticks, physical steps,
body/shape population, geometry revisions and recovery activity. Display FPS
alone does not measure simulation progress. The closure shortcuts start with
detailed recording off. Tick **Record performance** in Structures when needed;
for the additional owner gameplay trace launch a shortcut with `--recording on`.
Keep expensive diagnostics optional while judging ordinary play and compare
equivalent starts and native worker settings when assessing performance.

On a hold, disappearing material, ghost collision, repeated sticking or an
unexpected slowdown, export Structures diagnostics before closing, then run
**Collect Results.cmd**. Return that results ZIP with the scene, edits and whether
the issue began during startup, settled play or after a cut. Please judge continued
fragment interaction, usability and feel on your Windows 11 / Ryzen 5 5600X /
TITAN RTX machine; hosted rendering does not establish that physical result.

This source-bound package includes the complete registered ObjectShard closure
inventory and its original execution receipts. Separate current-source production
gates and your explicit physical acceptance remain required for admission.
'''


def owner_guide(identity, profile='resilience'):
    if profile == 'admission-closure':
        return closure_owner_guide(identity)
    return f'''# ObjectShard M4 resilience — five-minute physical check

Application: `{identity['source_commit']}`
Tree: `{identity['source_tree']}`
Draft/HOLD. Focused native/real-Rapier checks only; full admission awaits your retest.

Use the NEW evaluator folder created by **Apply Update.cmd**, or extract the complete
fallback archive to a NEW writable folder. Your original sequence-17 evaluator and
its authored saves remain untouched. All engine/runtime, assets,
Python, Git and Materials Lab compiler dependencies are included. Keep them together.
Close each test window before opening the next named launcher.
Allow the first integrity verification and asset import to finish before the
approximately five-minute physical play pass below.

1. Run **Verify Evaluator.cmd**. It must report passed for the identity above.
2. Open **Open Lava Fragmentation.cmd**. Press Play. Lava and Fire act on thin
   timber links; observe released small fragments and keep eroding for about a
   minute. These are documented adverse approximations, not the missing exact
   owner replay. Progress must continue without NativeControlRefused:motion.
3. Open **Open Dense Water Collision.cmd**. Press Play. Detached Wood falls into
   a deep full-width Water basin. Watch continuing movement and material motion;
   paint more Water and erase while running. Pause/resume should remain usable.
4. Open **Open Intact Tower.cmd**, cut supports, pause, resume and Restore start.
   **Open Original Owner Tower.cmd** is the original already eroded fixture.
   Restore start restores the CURRENT authored arrangement, including acknowledged
   authored edits. Selecting a named demonstration reloads its ORIGINAL recipe.
5. Open **Open Workbench.cmd** for an ordinary control; Structures starts OFF.
   Export Structures diagnostics on any hold or odd behaviour, then run
   **Collect Results.cmd** and return that archive with your observations.

The package stores diagnostics and user data only inside its own folder. For a
saved start use Structures → Save diagnostics, then Open diagnostics folder,
parent, workbench, then
setup-<name>.json. Do not overwrite your earlier saves. Live shard poses, damage,
velocity and combustion state are not a serialized replay checkpoint.

Please report whether both adverse starts and ordinary editing keep progressing,
any repeated motion recovery/sticking, visible material loss or ghost collision,
and your overall creative-play verdict. Only you can grant physical acceptance.
'''


def build(args):
    require(os.name == 'nt', 'Complete focused evaluator must be assembled and exercised on Windows')
    source, runtime, focus = args.source.resolve(), args.runtime.resolve(), args.qualification.resolve()
    require(source == ROOT.resolve(), 'Run the packager from the exact candidate checkout')
    identity = common.admit_source(source)
    common.git(source, 'merge-base', '--is-ancestor', BASE_SOURCE, identity['source_commit'])
    profile = 'admission-closure' if getattr(args, 'admission_closure', False) else 'resilience'
    mission, scope, selection = qualification_settings(profile)
    run_focus.verify(focus, source, runtime, 'windows', selection=selection)
    require(not args.output.exists() and not args.archive.exists()
            and not args.output.resolve().is_relative_to(source), 'Fresh external package and archive paths required')
    require(digest(args.base_archive) == BASE_ARCHIVE_SHA256, 'Original sequence-17 archive differs')
    # Authenticate the old complete payload BEFORE reusing any dependency.
    extract(args.base_archive, args.output, BASE_ARCHIVE_SHA256, verify_result=False)
    require(digest(args.output / legacy.MANIFEST) == BASE_MANIFEST_SHA256, 'Original manifest differs')
    old = legacy.verify(args.output, execute_tools=True)
    require(old['source_commit'] == BASE_SOURCE and old['source_tree'] == BASE_TREE, 'Original source identity differs')
    history = args.output / 'historical-base'; history.mkdir()
    shutil.copyfile(args.output / legacy.MANIFEST, history / legacy.MANIFEST)
    dependency_files = {}
    for name in (common.RAPIER['windows'], 'godot/tools/gentek_reciprocal.exe'):
        saved = history / Path(name).name
        shutil.copyfile(args.output / 'source' / name, saved)
        dependency_files[name] = saved
    repository = evaluator_update.stage_reusable_source(source, identity['source_commit'], args.output / 'source', lab)
    shutil.rmtree(args.output / 'provenance')
    shutil.copytree(runtime, args.output / 'provenance/windows')
    common.install_runtime(args.output / 'source', args.output / 'provenance/windows', args.output / 'source/godot', 'windows')
    materialized = {}
    for name, saved in dependency_files.items():
        pointer = lab.LFS_POINTER.fullmatch(common.git(source, 'show', 'HEAD:' + name))
        require(pointer is not None and digest(saved) == pointer[1].decode() and saved.stat().st_size == int(pointer[2]),
                'Candidate dependency pin differs from authenticated substrate')
        shutil.copyfile(saved, args.output / 'source' / name)
        materialized[name] = {'sha256': pointer[1].decode(), 'size': int(pointer[2])}
        saved.unlink()
    shutil.copyfile(args.output / 'vcruntime140.dll', args.output / 'source/godot/addons/cybersand_native/bin/vcruntime140.dll')
    omitted = legacy.omit_regenerated_imports(args.output / 'source')
    shutil.rmtree(args.output / 'qualification')
    shutil.copytree(focus, args.output / 'qualification/focused', ignore=shutil.ignore_patterns('userdata', '*.dmp'))
    for path in args.output.glob('*.cmd'): path.unlink()
    for name, scene in commands_for_profile(profile).items(): (args.output / name).write_bytes(command(scene))
    (args.output / 'Verify Evaluator.cmd').write_bytes(command(verify=True))
    (args.output / 'Collect Results.cmd').write_bytes(command(collect=True))
    (args.output / 'READ-ME.md').write_text(owner_guide(identity, profile), encoding='utf-8')
    for name in (legacy.MANIFEST, legacy.MANIFEST + '.sha256'): (args.output / name).unlink()
    record = {'schema': SCHEMA, 'mission': mission, 'source_commit': identity['source_commit'], 'source_tree': identity['source_tree'],
              'qualification_profile': profile, 'qualification_scope': scope,
              'physical_owner_evaluated': False, 'merge_authorized': False, 'objectshard_default_enabled': False,
              'dependency_base': {'archive_sha256': BASE_ARCHIVE_SHA256, 'manifest_sha256': BASE_MANIFEST_SHA256,
                                  'source_commit': BASE_SOURCE, 'source_tree': BASE_TREE, 'new_qualification_credit': False},
              'engine': old['engine'], 'offline_authoring': old['offline_authoring'], 'source_repository': repository,
              'materialized_dependencies': materialized, 'omitted_regenerated_imports': omitted,
              'selectors': common.SELECTORS, 'render_thread': 'safe',
              'runtime': common.observed_runtime(args.output / 'source', args.output / 'provenance/windows', args.output / 'source/godot', 'windows'),
              'native_publication': legacy.build_identity(args.output / 'source', args.output / 'provenance/windows'),
              'focused_qualification_sha256': digest(args.output / 'qualification/focused' / run_focus.RECORD)}
    record['files_sha256'] = file_map(args.output)
    record['file_count'] = len(record['files_sha256'])
    record['expanded_bytes'] = sum((args.output / name).stat().st_size for name in record['files_sha256'])
    write_json(args.output / MANIFEST, record)
    (args.output / (MANIFEST + '.sha256')).write_text(digest(args.output / MANIFEST) + '  ' + MANIFEST + '\n', encoding='ascii')
    verify(args.output, execute_tools=True)
    args.archive.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(args.archive, 'x', zipfile.ZIP_DEFLATED, compresslevel=6) as bundle:
        for name in sorted([*record['files_sha256'], MANIFEST, MANIFEST + '.sha256']):
            bundle.write(args.output / name, name)
    archived = {**record['files_sha256'], MANIFEST: digest(args.output / MANIFEST),
                MANIFEST + '.sha256': digest(args.output / (MANIFEST + '.sha256'))}
    with zipfile.ZipFile(args.archive) as bundle:
        require(set(evaluator_update.zip_inventory(bundle)) == set(archived), 'Full archive inventory differs')
        for name, expected in archived.items():
            with bundle.open(name) as stream:
                require(hashlib.file_digest(stream, 'sha256').hexdigest() == expected,
                        'Full fallback archive bytes differ: ' + name)
    receipt = {'schema': SCHEMA, 'source_commit': record['source_commit'], 'source_tree': record['source_tree'],
               'qualification_profile': profile,
               'archive_sha256': digest(args.archive), 'archive_bytes': args.archive.stat().st_size,
               'manifest_sha256': digest(args.output / MANIFEST), 'physical_owner_evaluated': False,
               'archive_payload_verified': True,
               'independent_extracted_execution': 'pending',
               'full_integrated_qualification': (run_focus.admission_scope(selection)
                                                if profile == 'admission-closure' else 'deferred')}
    write_json(Path(str(args.archive) + '.json'), receipt)
    Path(str(args.archive) + '.sha256').write_text(receipt['archive_sha256'] + '  ' + args.archive.name + '\n', encoding='ascii')
    if profile == 'resilience':
        update_archive = args.archive.parent.parent / 'update-archive' / (
            'CyberSand-M4-Resilience-Update-' + identity['source_commit'][:12] + '.zip')
        update_receipt = evaluator_update.build(args.output, old, args.output.parent / 'update', update_archive)
        print(json.dumps({'update': update_receipt}), flush=True)
    print(json.dumps(receipt), flush=True)
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest='action', required=True)
    make = sub.add_parser('build')
    for name in ('source', 'runtime', 'qualification', 'base-archive', 'output', 'archive'):
        make.add_argument('--' + name, type=Path, required=True)
    make.add_argument('--admission-closure', action='store_true', help='Build one complete evaluator for the full closure inventory')
    check = sub.add_parser('verify'); check.add_argument('--package', type=Path, required=True)
    args = parser.parse_args()
    if args.action == 'build': return build(args)
    print(json.dumps({'status': 'passed', 'source_commit': verify(args.package, pristine=False, execute_tools=os.name == 'nt')['source_commit']}))
    return 0


if __name__ == '__main__': raise SystemExit(main())
