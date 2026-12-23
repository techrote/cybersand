#!/usr/bin/env python3
"""Cold GUI readback of an already qualified, exact-source cumulative evaluator.

The sealed archive is never repackaged. Each no-argument launcher receives a
fresh extraction, an empty external profile and an unrelated working directory.
The retained 90-second deadline includes first import, startup and natural close.
"""
from __future__ import annotations
import argparse
import json
import os
from pathlib import Path
import sys
import tempfile
import uuid
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / 'tools/rapier_production'), str(ROOT / 'tools/rapier_synthesis'),
               str(ROOT / 'tools/cumulative_runtime_preflight')]
import custody as native_input_custody
import download_godot_custody
import fetch_builds
import godot_attempt_custody
import package_artifact_review as artifact
import package_windows as packaging
import package_window_close as window_close
import performance_history
import qualify
import qualify_application as application
import review_evaluator as review
import run_candidate_adversarial as admission
import runtime_publication

SCHEMA = 'cybersand.foundation.qualified-portable-cold-readback.v1'
PRIMARY = 'Open CyberSand Cumulative Workbench.cmd'
GUI = 'Godot_v4.7-stable_win64.exe'
CONSOLE = 'Godot_v4.7-stable_win64_console.exe'
COLD_DEADLINE_SECONDS = 90
SELECTION_PATH = 'tools/cumulative_mechanical/runtime-selection.json'
POPULATION = (
    ('short-workbench', 's', PRIMARY, 'res://main.tscn', 'WORKBENCH_LAUNCH_READY'),
    ('spaced-workbench', 'Cyber Sand Portable', PRIMARY, 'res://main.tscn', 'WORKBENCH_LAUNCH_READY'),
    ('physics-workshop', 'Physics Workshop', 'Open Physics Workshop.cmd',
     'res://rapier_synthesis.tscn', 'RAPIER_SYNTHESIS_WORKSHOP_READY'),
)


def verify_manifest_profile(manifest, engine_version):
    """Preserve the original ordinary Workbench, engine and launcher contract."""
    inventory = manifest['files_sha256']
    admission.require(manifest.get('delivery_profile') == 'cumulative-mechanical'
        and manifest.get('primary_launcher') == PRIMARY
        and manifest.get('primary_scene') == 'res://main.tscn'
        and 'native-input-custody.json' in inventory, 'Fresh cumulative evaluator profile required')
    engine = manifest['engine']
    admission.require(engine.get('version') == engine_version
        and inventory.get(GUI) == engine.get('runtime_sha256')
        and inventory.get(CONSOLE) == engine.get('console_sha256')
        and GUI in inventory and CONSOLE in inventory, 'Extracted engine identity differs from pinned delivery')
    for _, _, launcher, _, _ in POPULATION:
        admission.require(launcher in inventory, 'Required delivered launcher missing: ' + launcher)


def verify_source_manifest(manifest, expected_source, expected_tree, engine_version):
    """The default fresh route still requires an exact same-source native build."""
    verify_manifest_profile(manifest, engine_version)
    native = manifest['runtime']['native']['manifest']
    admission.require(native.get('source_commit') == expected_source
        and native.get('source_tree') == expected_tree, 'Native build must match the delivered source and tree')


def verify_selected_backend(root, manifest, row, output, client):
    """Join the sealed Rapier runtime to its independently selected archive."""
    admission.require(type(row.get('run_id')) is int and row['run_id'] > 0 and
        type(row.get('artifact_id')) is int and row['artifact_id'] > 0 and
        isinstance(row.get('source'), str) and admission.SHA1.fullmatch(row['source']) and
        isinstance(row.get('zip_sha256'), str) and admission.SHA256.fullmatch(row['zip_sha256']),
        'Exact selected backend artifact is required')
    member = admission.safe_relative(row.get('manifest_member'))
    admission.require(Path(member).name == 'rapier-build.json', 'Selected backend manifest member differs')
    backend = manifest['runtime']['rapier']
    admission.require(backend['manifest'].get('source_sha') == row['source'] and
        backend.get('backend_build_source') == row['source'] and
        backend.get('backend_build_tree') == backend['manifest'].get('source_tree'),
        'Delivered backend build differs from committed selection')
    artifact_row = {'artifact_id': row['artifact_id'], 'name': row['artifact_name'],
                    'api_head_sha': row['source'], 'artifact_digest': 'sha256:' + row['zip_sha256']}
    destination = output / 'selected-backend-original'
    acquisition = download_godot_custody.download_artifacts(client, 'techrote/cybersand', [artifact_row],
        destination, run_id=str(row['run_id']))
    original_manifest = destination / member
    admission.require(admission.digest(original_manifest) == backend['manifest_sha256'] and
        admission.strict_json(original_manifest) == backend['manifest'],
        'Delivered backend record differs from the selected original archive')
    verified_source = runtime_publication.verify_backend_record(root, backend['manifest'],
        backend.get('backend_input_sha256'), 'windows')
    admission.require(verified_source == row['source'], 'Verified backend source differs from selection')
    for name, digest in backend['manifest']['artifacts'].items():
        admission.require(admission.digest(original_manifest.parent / name) == digest,
                          'Selected original backend artifact differs: ' + name)
    relative = runtime_publication.RUNTIMES['backend']['windows'].removeprefix('godot/')
    library = original_manifest.parent / Path(relative).name
    admission.require(backend.get('runtime_path') == relative and
        admission.digest(library) == backend['runtime_sha256'] and
        library.stat().st_size == backend['runtime_size'] and
        backend['manifest']['godot_sha256'] == manifest['engine']['console_sha256'],
        'Selected original backend bytes or engine differ from the delivered runtime')
    return {'ok': True, 'selected_backend': row, 'original_acquisition': acquisition,
        'build_source': verified_source, 'inputs': len(backend['backend_input_sha256']),
        'runtime_sha256': backend['runtime_sha256'], 'runtime_size': backend['runtime_size']}


def verify_selected_manifest(root, manifest, expected_source, expected_tree, engine_version,
                             output, client):
    """Authenticate the committed selection and original bytes before reuse.

    Committing a selection creates a later application source than its producer.
    That explicit route must prove every original native/build input, rather
    than pretend its build commit is the new application commit. It supplies no
    fresh-producer qualification and cannot be selected by the ordinary route.
    """
    verify_manifest_profile(manifest, engine_version)
    admission.require(admission.git(root, 'rev-parse', 'HEAD') == expected_source and
        admission.git(root, 'rev-parse', 'HEAD^{tree}') == expected_tree,
        'Selected-runtime checkout differs from delivered source')
    raw = admission.blob(root, expected_source, SELECTION_PATH)
    admission.require((root / SELECTION_PATH).read_bytes() == raw,
                      'Committed runtime selection has an uncommitted change')
    selected = runtime_publication.source_selection(root, expected_source, SELECTION_PATH, admission.sha(raw))
    platform = selected['platforms']['windows']
    admission.require(set(platform) == {'backend', 'native'}, 'Complete selected runtime pair is required')
    row = platform['native']
    admission.require(type(row.get('run_id')) is int and row['run_id'] > 0 and
        type(row.get('artifact_id')) is int and row['artifact_id'] > 0 and
        isinstance(row.get('source'), str) and admission.SHA1.fullmatch(row['source']) and
        isinstance(row.get('zip_sha256'), str) and admission.SHA256.fullmatch(row['zip_sha256']) and
        row.get('manifest_member') == 'native-candidate.json', 'Exact selected native artifact is required')
    native = manifest['runtime']['native']
    admission.require(native['manifest'].get('source_commit') == row['source'],
                      'Delivered native build differs from committed selection')
    artifact_row = {'artifact_id': row['artifact_id'], 'name': row['artifact_name'],
                    'api_head_sha': row['source'], 'artifact_digest': 'sha256:' + row['zip_sha256']}
    destination = output / 'selected-native-original'
    acquisition = download_godot_custody.download_artifacts(client, 'techrote/cybersand', [artifact_row],
        destination, run_id=str(row['run_id']))
    original_manifest = destination / row['manifest_member']
    original_inputs = destination / 'native-input-custody.json'
    admission.require(admission.digest(original_manifest) == native['manifest_sha256'] and
        admission.strict_json(original_manifest) == native['manifest'] and
        admission.digest(original_inputs) == manifest['files_sha256']['native-input-custody.json'],
        'Delivered native records differ from the selected original archive')
    verified = native_input_custody.verify(root, original_inputs, original_manifest, 'windows')
    admission.require(verified['candidate_source'] == expected_source and verified['candidate_tree'] == expected_tree and
        verified['native_sha256'] == native['runtime_sha256'],
        'Selected original native bytes differ from the delivered runtime')
    backend = verify_selected_backend(root, manifest, platform['backend'], output, client)
    return {'schema': 'cybersand.foundation.selected-native-cold-inputs.v1', 'ok': True,
        'runtime_selection': {'path': SELECTION_PATH, 'sha256': admission.sha(raw)},
        'selected_native': row, 'original_acquisition': acquisition, 'native_input_custody': verified,
        'backend_input_custody': backend,
        'fresh_source_build': False, 'scope': 'Explicit selected-runtime execution with complete unchanged build inputs'}


def cold_environment(profile, ready_path, source):
    admission.require(not profile.exists(), 'Profile must be fresh')
    roots = {'APPDATA': 'Roaming', 'LOCALAPPDATA': 'Local', 'USERPROFILE': 'User', 'HOME': 'Home',
             'XDG_CONFIG_HOME': 'Config', 'XDG_CACHE_HOME': 'Cache', 'XDG_DATA_HOME': 'Data'}
    for folder in roots.values():
        (profile / folder).mkdir(parents=True)
    # Explicit ordinary production configuration: inherited test selectors
    # must not silently qualify an altered presentation or ownership route.
    environment = {key: value for key, value in os.environ.items() if not key.upper().startswith('CYBERSAND_')}
    environment.update({key: str(profile / folder) for key, folder in roots.items()})
    environment.update(CYBERSAND_LAUNCH_READY_RECEIPT=str(ready_path), CYBERSAND_LAUNCH_QUIT_AFTER_READY='0',
        CYBERSAND_SOURCE_REVISION=source,
        # Hosted Windows has no Vulkan driver, and software lighting cannot meet this original deadline.
        # The lit default is covered by material-lighting-vulkan.yml and a physical graphics card.
        CYBERSAND_EVALUATOR_RENDERER='plain')
    return environment


def startup_observations(log):
    marker = 'WORKBENCH_LAUNCH_PROGRESS '
    lines = log.read_text(encoding='utf-8', errors='replace').splitlines()
    phases = [review.strict_payload(line[len(marker):]) for line in lines if line.startswith(marker)]
    return {'phases': phases, 'last_phase': phases[-1].get('phase') if phases else None,
            'first_render_submitted': any(row.get('phase') == 'first_render_submission' for row in phases),
            'first_render_returned': any(row.get('phase') == 'first_render_return' for row in phases)}


def execute_paths(archive, manifest, output, extraction_root, source, result, save):
    admission.require(not extraction_root.exists(), 'Extraction parent must be new')
    admission.require(' ' not in str(extraction_root / 's'), 'Short extraction path must not contain spaces')
    extraction_root.mkdir(parents=True)
    cwd = output / 'unrelated cwd'
    cwd.mkdir()
    execution = output / 'execution'
    execution.mkdir()
    expected = manifest['files_sha256']
    with zipfile.ZipFile(archive) as bundle:
        seals = {name: bundle.read(name) for name in artifact.METADATA}
    for label, folder, launcher, scene, marker in POPULATION:
        row = {'label': label, 'launcher': launcher, 'scene': scene, 'ok': False,
               'timeout_seconds': COLD_DEADLINE_SECONDS, 'errors': []}
        result['paths'].append(row)
        save()
        destination = extraction_root / folder
        try:
            admission.require(not destination.exists(), 'Extraction must be fresh')
            fetch_builds.extract(archive, destination)
            admission.require(packaging.inventory(destination) == expected, 'Fresh extracted inventory differs')
            admission.require(not (destination / 'godot/.godot').exists(), 'Cold extraction contains an import cache')
            profile = output / (label + '-profile')
            ready_path = execution / (label + '-ready.json')
            environment = cold_environment(profile, ready_path, source)
            row.update(extracted_root=str(destination), profile=str(profile), cwd=str(cwd),
                extracted_engine_sha256=admission.digest(destination / GUI),
                extracted_console_sha256=admission.digest(destination / CONSOLE),
                extracted_native_sha256=admission.digest(destination / 'godot' / manifest['runtime']['native']['runtime_path']),
                extracted_rapier_sha256=admission.digest(destination / 'godot' / manifest['runtime']['rapier']['runtime_path']))
            required = ({'workbench_installed': True, 'production_owned_requested': True, 'source': source}
                        if scene == 'res://main.tscn' else
                        {'platform': 'Windows', 'display': 'Windows', 'renderer': 'gl_compatibility'})
            process = window_close.run(destination, cwd, GUI, scene, execution,
                timeout=COLD_DEADLINE_SECONDS, launcher=launcher, ready_marker=marker,
                label=label, environment=environment, required_ready=required)
            row['process'] = process
            save()
            row['startup'] = startup_observations(execution / (label + '.log'))
            if scene == 'res://main.tscn' and not (row['startup']['first_render_submitted']
                    and row['startup']['first_render_returned']):
                row['errors'].append('Workbench did not retain its first submitted and returned draw')
            if not (process.get('ok') is True and process.get('joined') is True
                    and process.get('returncode') == 0 and not process.get('timed_out')
                    and not process.get('forced_cleanup') and process.get('ready_report', {}).get('ok') is True
                    and process.get('timeout_seconds') == COLD_DEADLINE_SECONDS
                    and process.get('wm_close') and all(window['pid'] != process['pid'] for window in process['wm_close'])):
                row['errors'].append('Cold GUI readiness or natural child-window retirement failed')
            # Retain startup evidence and immutable-byte custody even after a
            # timeout; another path succeeding cannot replace this failure.
            row['generated_products'] = packaging.clean_generated_products(destination, expected)
            admission.require(packaging.inventory(destination) == expected, 'Post-launch immutable payload differs')
            for name, raw in seals.items():
                admission.require((destination / name).read_bytes() == raw, 'Post-launch manifest seal differs')
            row['post_integrity'] = True
            row['ok'] = not row['errors']
        except Exception as error:
            row['errors'].append(type(error).__name__ + ': ' + str(error))
        finally:
            save()
    result['complete'] = len(result['paths']) == len(POPULATION)
    result['ok'] = result['complete'] and all(row['ok'] for row in result['paths'])
    save()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--archive', type=Path, required=True)
    parser.add_argument('--delivery-receipt', type=Path, required=True)
    parser.add_argument('--expected-source', required=True)
    parser.add_argument('--use-committed-selection', action='store_true',
                        help='Verify the original source-selected native archive and complete input custody; never fresh-build credit')
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--extraction-root', type=Path, help='New parent without spaces; defaults to a fresh runner temporary path')
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    result = {'schema': SCHEMA, 'ok': False, 'complete': False, 'paths': [],
        'expected_source': args.expected_source, 'owner_physical_acceptance': False,
        'disposition': 'Draft/HOLD', 'cold_deadline_seconds': COLD_DEADLINE_SECONDS,
        'runtime_mode': 'committed-selection' if args.use_committed_selection else 'fresh-same-source',
        'scope': 'Independent cold launch and natural GUI close of the already qualified portable archive; no owner hardware acceptance'}
    def save():
        (output / 'portable-readback.json').write_text(json.dumps(result, indent=2, sort_keys=True) + '\n', encoding='utf-8')
    save()
    try:
        admission.require(os.name == 'nt', 'Actual Windows GUI host required')
        admission.require(admission.SHA1.fullmatch(args.expected_source)
            and admission.git(ROOT, 'rev-parse', 'HEAD') == args.expected_source, 'Source checkout differs')
        tree = admission.git(ROOT, 'rev-parse', 'HEAD^{tree}')
        support = {}
        for path in [Path(__file__).resolve()] + [Path(module.__file__).resolve() for module in
                (review, admission, application, artifact, packaging, window_close, fetch_builds, qualify,
                 runtime_publication, native_input_custody, native_input_custody.native_runtime,
                 native_input_custody.native_runtime.native_candidate_identity, download_godot_custody,
                 performance_history, godot_attempt_custody)]:
            relative = path.relative_to(ROOT).as_posix()
            admission.require(path.read_bytes() == admission.blob(ROOT, args.expected_source, relative),
                              'Portable reviewer input differs from source: ' + relative)
            support[relative] = admission.digest(path)
        archive = args.archive.resolve(strict=True)
        delivery = admission.strict_json(args.delivery_receipt)
        manifest = review.validate_archive(archive, delivery, args.expected_source, tree)
        engine_version = admission.strict_json(ROOT / 'third_party/godot-runtime.lock.json')['godot_version']
        if args.use_committed_selection:
            result['selected_native_inputs'] = verify_selected_manifest(ROOT, manifest, args.expected_source, tree,
                engine_version, output, performance_history.GitHub(os.environ['GITHUB_TOKEN']))
        else:
            verify_source_manifest(manifest, args.expected_source, tree, engine_version)
        result.update(source_tree=tree, archive_verified=True, archive_sha256=admission.digest(archive),
            delivery_receipt_sha256=admission.digest(args.delivery_receipt),
            manifest_sha256=delivery['manifest_sha256'], reviewer_support_sha256=support,
            inventory_files=len(manifest['files_sha256']))
        save()
        extraction_root = (args.extraction_root or Path(os.environ.get('RUNNER_TEMP', tempfile.gettempdir()))
                           / ('cf-' + uuid.uuid4().hex[:12])).resolve()
        execute_paths(archive, manifest, output, extraction_root, args.expected_source, result, save)
        return 0 if result['ok'] else 1
    except Exception as error:
        result['error'] = type(error).__name__ + ': ' + str(error)
        return 1
    finally:
        save()


if __name__ == '__main__':
    raise SystemExit(main())
