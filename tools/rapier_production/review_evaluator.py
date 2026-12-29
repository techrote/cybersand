#!/usr/bin/env python3
"""Independently verify and execute a downloaded production Windows evaluator.

This runs in a fresh hosted job using the uploaded ZIP and delivery receipt.
It reuses the retained extraction, integrity-refusal, exit-status and WM_CLOSE
controls and additionally exercises the extracted ordinary Workbench launcher.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import struct
import sys
import zipfile
import zlib
import run_candidate_adversarial as admission
import qualify_application as application

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/rapier_synthesis'))
import package_artifact_review as artifact
import package_windows as packaging
import package_window_close as window_close
import qualify


def strict_payload(data):
    def pairs(values):
        result = {}
        for key, value in values:
            admission.require(key not in result, 'Duplicate packaged JSON key: ' + key)
            result[key] = value
        return result
    def nonfinite(value):
        raise ValueError('Nonfinite packaged JSON: ' + value)
    return json.loads(data, object_pairs_hook=pairs, parse_constant=nonfinite)


def png_identity(path):
    """Read actual encoded dimensions, complete chunks, CRCs and content hash."""
    raw = path.read_bytes()
    admission.require(8 < len(raw) <= 32 * 1024**2 and raw[:8] == b'\x89PNG\r\n\x1a\n',
                      'Invalid captured PNG signature or size')
    offset, dimensions, data_chunks, ended = 8, None, 0, False
    while offset < len(raw):
        admission.require(offset + 12 <= len(raw), 'Truncated captured PNG chunk')
        length, kind = struct.unpack_from('>I4s', raw, offset)
        end = offset + 12 + length
        admission.require(end <= len(raw), 'Truncated captured PNG payload')
        chunk = raw[offset + 8:offset + 8 + length]
        checksum = struct.unpack_from('>I', raw, offset + 8 + length)[0]
        admission.require(zlib.crc32(kind + chunk) & 0xffffffff == checksum, 'Captured PNG CRC mismatch')
        if dimensions is None:
            admission.require(kind == b'IHDR' and length == 13, 'Captured PNG missing initial IHDR')
            dimensions = struct.unpack_from('>II', chunk)
        elif kind == b'IHDR':
            admission.require(False, 'Captured PNG has duplicate IHDR')
        if kind == b'IDAT':
            data_chunks += 1
        if kind == b'IEND':
            admission.require(length == 0 and end == len(raw) and data_chunks > 0,
                              'Captured PNG missing data or has trailing payload')
            ended = True
            break
        offset = end
    admission.require(ended and dimensions == (1920, 1080), 'Captured PNG must complete at 1920x1080')
    return {'sha256': hashlib.sha256(raw).hexdigest(), 'bytes': len(raw),
            'width': dimensions[0], 'height': dimensions[1]}


def verify_consumer_captures(terminal, directory, field, prefix, expected):
    """Validate the exact independent graphical specimen set, not a count alone."""
    admission.require(terminal.get('ok') is True and terminal.get('failures') == []
        and terminal.get('platform') == 'Windows' and terminal.get('display') == 'Windows'
        and terminal.get('renderer') == 'gl_compatibility',
        'Consumer graphical execution must affirm Windows Compatibility rendering')
    captures = terminal.get('captures')
    admission.require(isinstance(captures, list) and len(captures) == len(expected)
        and all(isinstance(row, dict) and isinstance(row.get(field), str) for row in captures)
        and sorted(row.get(field, '') for row in captures) == sorted(expected),
        'Extracted consumer omitted, duplicated or replaced graphical specimens')
    directory = directory.resolve(strict=True)
    hashes = {}
    for row in captures:
        admission.require(row.get('saved') is True and row.get('width') == 1920 and row.get('height') == 1080,
                          'Consumer reported incomplete or wrong-size capture')
        declared = Path(row.get('path', ''))
        admission.require(not declared.is_symlink(), 'Consumer capture must be a regular local file')
        path = declared.resolve(strict=True)
        admission.require(path.is_file() and path.parent == directory
            and path.name == prefix + row[field] + '.png', 'Consumer capture is outside its fresh evidence directory')
        hashes[path.name] = dict(png_identity(path), specimen=row[field])
    admission.require({path.name for path in directory.iterdir()} == set(hashes),
                      'Unexpected or stale consumer capture products')
    return hashes


def verify_cumulative_captures(terminal, directory):
    # Main's cumulative fixture emits complete specimen IDs and uses the same
    # IDs as PNG stems. No second filename prefix is added by that fixture.
    return verify_consumer_captures(terminal, directory, 'specimen', '',
        ['cumulative-mechanical-authoring', 'cumulative-mechanical-fragments'])


def validate_archive(archive, delivery, expected_source, expected_tree):
    admission.require(delivery.get('schema') == 'cybersand.rapier-production.evaluator-delivery.v1'
        and delivery.get('ok') is True and delivery.get('source') == expected_source
        and delivery.get('tree') == expected_tree and delivery.get('owner_physical_acceptance') is False
        and delivery.get('disposition') == 'Draft/HOLD', 'Delivery receipt identity or disposition differs')
    admission.require(delivery.get('zip') == archive.name and delivery.get('sha256') == admission.digest(archive)
        and delivery.get('bytes') == archive.stat().st_size, 'Delivered ZIP differs from its original receipt')
    with zipfile.ZipFile(archive) as bundle:
        infos = bundle.infolist()
        names = set()
        for item in infos:
            name = PurePosixPath(item.filename)
            admission.require(not item.is_dir() and not name.is_absolute() and '..' not in name.parts
                and name.as_posix() == item.filename and '\\' not in item.filename and ':' not in item.filename
                and ((item.external_attr >> 16) & 0o170000) != 0o120000, 'Nonlocal or linked evaluator ZIP entry')
            admission.require(item.filename.casefold() not in names, 'Duplicate evaluator ZIP entry')
            names.add(item.filename.casefold())
        admission.require(len(infos) <= 50000 and sum(item.file_size for item in infos) <= 2 * 1024**3
            and bundle.testzip() is None, 'Evaluator ZIP bounds or CRC failure')
        raw = bundle.read(artifact.MANIFEST)
        manifest_sha256 = hashlib.sha256(raw).hexdigest()
        admission.require(manifest_sha256 == delivery.get('manifest_sha256')
            and bundle.read(artifact.SEAL).decode('utf-8').strip() == manifest_sha256, 'Evaluator manifest seal differs')
        manifest = strict_payload(raw)
        admission.require(manifest.get('schema') == artifact.SCHEMA
            and manifest.get('production_schema') == 'cybersand.rapier-production.windows-evaluator.v1'
            and manifest.get('source_commit') == expected_source and manifest.get('source_tree') == expected_tree
            and manifest.get('disposition') == 'Draft/HOLD' and manifest.get('owner_physical_acceptance') is False,
            'Packaged source or production scope differs')
        inventory = manifest.get('files_sha256')
        admission.require(isinstance(inventory, dict) and bool(inventory), 'Evaluator inventory missing')
        profile = manifest.get('delivery_profile', 'production-physics')
        admission.require(profile in {'production-physics', 'cumulative-mechanical'}
            and delivery.get('delivery_profile', 'production-physics') == profile,
            'Delivery profile differs from sealed archive')
        if profile == 'cumulative-mechanical':
            # Preserve historic exact-source deliveries and their original
            # tests. The fresh preflight package must use the new primary
            # launcher and seal its added native custody record.
            primary = ('Open CyberSand Cumulative Workbench.cmd'
                       if 'native-input-custody.json' in inventory
                       else 'Open Cumulative Workbench.cmd')
            admission.require(manifest.get('primary_launcher') == primary
                and manifest.get('primary_scene') == 'res://main.tscn'
                and primary in inventory,
                'Cumulative delivery must open the ordinary Workbench')
        admission.require(isinstance(inventory, dict) and bool(inventory)
            and set(bundle.namelist()) == set(inventory) | artifact.METADATA, 'Evaluator inventory differs')
        for name, digest in inventory.items():
            admission.require(isinstance(digest, str) and admission.SHA256.fullmatch(digest)
                and hashlib.sha256(bundle.read(name)).hexdigest() == digest, 'Evaluator payload changed: ' + name)
        for kind, record_name in [('rapier', 'backend-build.json'), ('native', 'native-candidate.json')]:
            runtime = manifest['runtime'][kind]
            record = bundle.read(record_name)
            admission.require(hashlib.sha256(record).hexdigest() == runtime['manifest_sha256'], 'Packaged build record differs')
            admission.require(strict_payload(record) == runtime['manifest'], 'Runtime admission differs from original build record')
            admission.require(inventory['godot/' + runtime['runtime_path']] == runtime['runtime_sha256'],
                'Delivered runtime differs from qualified runtime')
            admission.require(runtime['candidate_source'] == expected_source and runtime['candidate_tree'] == expected_tree
                and runtime['accepted_runtime_publication'] is False, 'Runtime candidate scope differs')
        if 'native-input-custody.json' in inventory:
            custody = strict_payload(bundle.read('native-input-custody.json'))
            native = manifest['runtime']['native']
            original = native['manifest']
            admission.require(custody.get('schema') == 'cybersand.cumulative-native-input-custody.v1'
                and custody.get('source_commit') == original.get('source_commit')
                and custody.get('source_tree') == original.get('source_tree')
                and custody.get('platform') == 'windows'
                and custody.get('native_manifest_sha256') == native['manifest_sha256']
                and custody.get('native_sha256') == native['runtime_sha256']
                and custody.get('accepted_runtime_publication') is False
                and isinstance(custody.get('inputs'), dict) and bool(custody['inputs']),
                'Packaged native input custody differs from admitted runtime')
        qualification_raw = bundle.read('hosted-qualification.json')
        admission.require(hashlib.sha256(qualification_raw).hexdigest() == manifest['qualification_sha256'],
            'Packaged qualification receipt differs')
        qualification = strict_payload(qualification_raw)
        expected_labels = ['import'] + [row[0] for row in application.CASES]
        admission.require(qualification.get('source') == expected_source and qualification.get('ok') is True
            and qualification.get('complete') is True and qualification.get('complete_case_registry') is True
            and qualification.get('immutable_project_unchanged') is True
            and qualification.get('host', '').startswith('Windows'), 'Incomplete Windows qualification')
        rows = qualification.get('rows', [])
        admission.require([row.get('label') for row in rows] == expected_labels
            and all(row.get('status') == 'pass' for row in rows), 'Missing, reordered or failed application qualification rows')
    return manifest


def main():
    global ROOT
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--archive', type=Path, required=True)
    parser.add_argument('--delivery-receipt', type=Path, required=True)
    parser.add_argument('--expected-source', required=True)
    parser.add_argument('--source-root', type=Path, default=ROOT,
                        help='Exact delivered-source checkout, separate from a retained reviewer correction')
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    ROOT = args.source_root.resolve(strict=True)
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    record = {'schema': 'cybersand.rapier-production.independent-evaluator-review.v1', 'ok': False,
              'expected_source': args.expected_source, 'owner_physical_acceptance': False, 'disposition': 'Draft/HOLD'}
    def save():
        (output / 'independent-review.json').write_text(json.dumps(record, indent=2, sort_keys=True) + '\n', encoding='utf-8')
    try:
        admission.require(os.name == 'nt', 'Extracted evaluator execution requires actual Windows')
        admission.require(admission.SHA1.fullmatch(args.expected_source)
            and admission.git(ROOT, 'rev-parse', 'HEAD') == args.expected_source, 'Review checkout differs from expected source')
        reviewer_root = Path(__file__).resolve().parents[2]
        support = {}
        for module in (admission, application, artifact, packaging, window_close, qualify):
            path = Path(module.__file__).resolve()
            relative = path.relative_to(reviewer_root).as_posix()
            admission.require(path.read_bytes() == admission.blob(ROOT, args.expected_source, relative),
                              'Reviewer support differs from delivered source: ' + relative)
            support[relative] = admission.digest(path)
        archive = args.archive.resolve(strict=True)
        delivery = admission.strict_json(args.delivery_receipt)
        record.update(archive_sha256=admission.digest(archive), delivery_sha256=admission.digest(args.delivery_receipt),
                      reviewer_sha256=admission.digest(Path(__file__)),
                      reviewer_source=admission.git(reviewer_root, 'rev-parse', 'HEAD'),
                      reviewer_support_sha256=support,
                      delivered_source_checkout=str(ROOT))
        tree = admission.git(ROOT, 'rev-parse', 'HEAD^{tree}')
        manifest = validate_archive(archive, delivery, args.expected_source, tree)
        record.update(source_tree=tree, inventory_files=len(manifest['files_sha256']), archive_verified=True)
        save()
        evidence = output / 'execution'
        evidence.mkdir()
        review = artifact.review(archive, output / 'assembly-reference', manifest,
                                 'Godot_v4.7-stable_win64.exe', evidence, packaging.clean_generated_products)
        record['retained_review'] = review
        extracted = Path(review['extracted_root'])
        for label, launcher, owned in [
                ('ordinary_workbench', 'Open Ordinary Workbench.cmd', True),
                ('compatibility_workbench', 'Open Compatibility Workbench.cmd', False)]:
            command = [os.environ.get('COMSPEC', 'cmd.exe'), '/d', '/c', str(extracted / launcher), '-Smoke']
            process_label = 'fresh-zip-' + label.replace('_', '-')
            result = qualify.execute(process_label, command, evidence, 600,
                                     'RAPIER_PRODUCTION_WORKBENCH_TEST', cwd=Path(review['unrelated_cwd']))
            if result['status'] == 'pass':
                result['terminal_report'] = qualify.terminal_report(
                    (evidence / (process_label + '.log')).read_text(encoding='utf-8', errors='replace'),
                    'RAPIER_PRODUCTION_WORKBENCH_TEST')
            record[label] = result
            save()
            admission.require(result['status'] == 'pass' and result.get('terminal_report', {}).get('owned') is owned,
                'Fresh extracted Workbench did not qualify the requested ownership route: ' + label)
            packaging.clean_generated_products(extracted, manifest['files_sha256'])
            environment = os.environ.copy()
            environment.update(CYBERSAND_LAUNCH_READY_RECEIPT=str(evidence / (label + '-ready.json')),
                               CYBERSAND_LAUNCH_QUIT_AFTER_READY='0', CYBERSAND_SOURCE_REVISION=args.expected_source,
                               # Hosted Windows has no Vulkan driver. The lit default is gated by material-lighting-vulkan.yml.
                               CYBERSAND_EVALUATOR_RENDERER='plain')
            record['window_review_renderer'] = 'plain, explicit hosted override'
            graphical = window_close.run(extracted, Path(review['unrelated_cwd']),
                'Godot_v4.7-stable_win64.exe', 'res://main.tscn', evidence,
                launcher=launcher, ready_marker='WORKBENCH_LAUNCH_READY',
                label=process_label + '-graphical', environment=environment,
                required_ready={'workbench_installed': True, 'production_owned_requested': owned})
            record[label + '_graphical'] = {'qualified': graphical['ok'], 'process': graphical,
                'unsupported_renderer_reported': graphical['unsupported_renderer_reported']}
            save()
            admission.require(graphical['ok'] or (graphical['unsupported_renderer_reported'] and graphical['joined']),
                'Fresh no-argument Workbench launcher failed READY/window-close: ' + label)
        if manifest.get('delivery_profile') == 'cumulative-mechanical':
            # Qualify the primary shipped launcher itself, including genuine
            # ordinary authoring and mechanical controls in the main scene.
            images = evidence / 'cumulative-workbench-images'
            images.mkdir(exist_ok=False)
            profile = evidence / 'cumulative-workbench-user'
            (profile / 'Roaming').mkdir(parents=True, exist_ok=False)
            (profile / 'Local').mkdir()
            settings = {'CYBERSAND_CUMULATIVE_CAPTURE': str(images),
                        'APPDATA': str(profile / 'Roaming'), 'LOCALAPPDATA': str(profile / 'Local'),
                        'CYBERSAND_LAUNCH_READY_RECEIPT': '',
                        'CYBERSAND_LAUNCH_QUIT_AFTER_READY': '0'}
            previous = {key: os.environ.get(key) for key in settings}
            try:
                os.environ.update(settings)
                for graphical_mode in (False, True):
                    label = 'fresh-zip-cumulative-' + ('graphical' if graphical_mode else 'headless')
                    # Use Main's existing phase observer without changing the
                    # scene, startup contract or fixture's 60-second deadline.
                    ready_path = evidence / (label + '-ready.json')
                    os.environ['CYBERSAND_LAUNCH_READY_RECEIPT'] = str(ready_path)
                    command = [os.environ.get('COMSPEC', 'cmd.exe'), '/d', '/c',
                               str(extracted / manifest['primary_launcher']), '-Smoke']
                    if graphical_mode:
                        command.append('-GraphicalSmoke')
                    result = qualify.execute(label, command, evidence, 600, 'CUMULATIVE_MECHANICAL_WORKBENCH',
                                             cwd=Path(review['unrelated_cwd']))
                    record[label] = {'process': result, 'qualified': False,
                                     'startup_receipt': str(ready_path),
                                     'startup_receipt_present': ready_path.is_file()}
                    save()
                    admission.require(result['status'] == 'pass' and result.get('joined') is True
                        and result.get('returncode') == 0 and not result.get('timed_out'),
                        'Extracted cumulative Workbench failed its application witness: ' + label)
                    terminal = qualify.terminal_report((evidence / (label + '.log')).read_text(encoding='utf-8', errors='replace'),
                                                       'CUMULATIVE_MECHANICAL_WORKBENCH')
                    admission.require(terminal.get('ok') is True and terminal.get('failures') == [],
                                      'Cumulative Workbench reported functional failures')
                    record[label]['terminal_report'] = terminal
                    if graphical_mode:
                        record[label]['captures'] = verify_cumulative_captures(terminal, images)
                    record[label]['qualified'] = True
                    save()
                    packaging.clean_generated_products(extracted, manifest['files_sha256'])
            finally:
                for key, value in previous.items():
                    if value is None:
                        os.environ.pop(key, None)
                    else:
                        os.environ[key] = value
            environment = os.environ.copy()
            environment.update(CYBERSAND_LAUNCH_READY_RECEIPT=str(evidence / 'cumulative-ready.json'),
                               CYBERSAND_LAUNCH_QUIT_AFTER_READY='0', CYBERSAND_SOURCE_REVISION=args.expected_source,
                               CYBERSAND_EVALUATOR_RENDERER='plain')
            graphical = window_close.run(extracted, Path(review['unrelated_cwd']),
                'Godot_v4.7-stable_win64.exe', 'res://main.tscn', evidence,
                launcher=manifest['primary_launcher'], ready_marker='WORKBENCH_LAUNCH_READY',
                label='fresh-zip-cumulative-default', environment=environment,
                required_ready={'workbench_installed': True, 'production_owned_requested': True})
            record['cumulative_default'] = {'qualified': graphical['ok'], 'process': graphical}
            save()
            admission.require(graphical['ok'], 'Primary cumulative launcher failed ordinary startup or natural window-close')
            packaging.clean_generated_products(extracted, manifest['files_sha256'])
        # Exercise the actual new entry point and its complete four-specimen
        # functional script in this separately downloaded extraction.
        capture_key = 'CYBERSAND_PRODUCTION_CAPTURE'
        previous_capture = os.environ.get(capture_key)
        collision_images = evidence / 'collision-images'
        os.environ[capture_key] = str(collision_images)
        try:
            for graphical_mode in (False, True):
                label = 'fresh-zip-collision-' + ('graphical' if graphical_mode else 'headless')
                command = [os.environ.get('COMSPEC', 'cmd.exe'), '/d', '/c',
                           str(extracted / 'Open Collision Bench.cmd'), '-Smoke']
                if graphical_mode:
                    command.append('-GraphicalSmoke')
                result = qualify.execute(label, command, evidence, 180, 'RAPIER_COLLISION_BENCH',
                                         cwd=Path(review['unrelated_cwd']))
                log = (evidence / (label + '.log')).read_text(encoding='utf-8', errors='replace')
                unsupported = (graphical_mode and window_close.unsupported_renderer(log)
                    and result.get('joined') and not result.get('timed_out')
                    and 'RAPIER_PACKAGE_ENGINE_START' in log and 'SCRIPT ERROR:' not in log)
                record[label] = {'process': result, 'qualified': result['status'] == 'pass',
                                 'unsupported_renderer_reported': bool(unsupported)}
                if result['status'] == 'pass':
                    terminal = qualify.terminal_report(log, 'RAPIER_COLLISION_BENCH')
                    record[label]['terminal_report'] = terminal
                    if graphical_mode:
                        admission.require(terminal.get('display') != 'headless'
                            and len(terminal.get('captures', [])) == 4, 'Extracted collision bench omitted graphical specimens')
                        record[label]['captures_sha256'] = {
                            path.name: admission.digest(path) for path in sorted(collision_images.glob('*.png'))}
                        admission.require(len(record[label]['captures_sha256']) == 4, 'Missing actual collision images')
                save()
                admission.require(result['status'] == 'pass' or unsupported,
                    'Extracted collision bench command failed: ' + label)
                packaging.clean_generated_products(extracted, manifest['files_sha256'])
        finally:
            if previous_capture is None:
                os.environ.pop(capture_key, None)
            else:
                os.environ[capture_key] = previous_capture
        collision_owner = window_close.run(extracted, Path(review['unrelated_cwd']),
            'Godot_v4.7-stable_win64.exe', 'res://rapier_collision_bench.tscn', evidence,
            launcher='Open Collision Bench.cmd', ready_marker='RAPIER_COLLISION_BENCH_READY',
            label='fresh-zip-collision-default')
        record['collision_default'] = {'qualified': collision_owner['ok'], 'process': collision_owner,
            'unsupported_renderer_reported': collision_owner['unsupported_renderer_reported']}
        save()
        admission.require(collision_owner['ok'] or (collision_owner['unsupported_renderer_reported'] and collision_owner['joined']),
            'Fresh no-argument collision bench failed READY/window-close')
        packaging.clean_generated_products(extracted, manifest['files_sha256'])
        # Run the shipped scripts with the extracted engine, actual renderer,
        # fresh user data and unrelated CWD. Their scene witnesses verify
        # retirement after launcher return and terminate naturally.
        consumer_cases = [
            ('fresh-zip-mechanical-consumers', 'test_mechanical_consumer_workshop.gd',
             'MECHANICAL_CONSUMER_WORKSHOP_SMOKE', 'family', 'mechanical-consumer-',
             ['water', 'traction', 'flight', 'rotary', 'sand_boom', 'material_glider']),
            ('fresh-zip-objectshard', 'test_object_shard_workshop.gd',
             'OBJECT_SHARD_WORKSHOP_SMOKE', 'case', 'object-shard-',
             ['fall-contact-fragments', 'actual-acid-fragments', 'actual-lava-ignition']),
        ]
        for label, script, marker, field, prefix, specimens in consumer_cases:
            images = evidence / (label + '-images')
            images.mkdir(exist_ok=False)
            profile = evidence / (label + '-user')
            (profile / 'Roaming').mkdir(parents=True, exist_ok=False)
            (profile / 'Local').mkdir()
            settings = {'CYBERSAND_PRODUCTION_CAPTURE': str(images),
                        'APPDATA': str(profile / 'Roaming'), 'LOCALAPPDATA': str(profile / 'Local')}
            previous = {key: os.environ.get(key) for key in settings}
            try:
                os.environ.update(settings)
                engine = str(extracted / 'Godot_v4.7-stable_win64_console.exe')
                project = str(extracted / 'godot')
                # clean_generated_products deliberately removes the class and
                # extension caches. Match the shipped launcher's cold import
                # before executing a script directly from this pristine ZIP.
                imported = qualify.execute(label + '-import',
                    [engine, '--headless', '--audio-driver', 'Dummy', '--path', project, '--editor', '--quit'],
                    evidence, 600, cwd=Path(review['unrelated_cwd']))
                record[label + '_import'] = imported
                save()
                admission.require(imported['status'] == 'pass' and imported.get('joined') is True
                    and imported.get('returncode') == 0 and not imported.get('timed_out'),
                    'Extracted consumer cold import failed: ' + label)
                command = [engine, '--audio-driver', 'Dummy',
                           '--path', project, '--rendering-method', 'gl_compatibility',
                           '--resolution', '1920x1080', '--script', 'res://tests/' + script]
                result = qualify.execute(label, command, evidence, 600, marker,
                                         cwd=Path(review['unrelated_cwd']))
                record[label] = {'process': result, 'qualified': False, 'fresh_user_data': str(profile),
                                 'scope': 'Extracted actual graphical scene, controls, retirement and natural process completion'}
                save()
                admission.require(result['status'] == 'pass' and result.get('joined') is True
                    and result.get('returncode') == 0 and not result.get('timed_out'),
                    'Extracted consumer did not complete naturally: ' + label)
                log = (evidence / (label + '.log')).read_text(encoding='utf-8', errors='replace')
                terminal = qualify.terminal_report(log, marker)
                record[label]['terminal_report'] = terminal
                record[label]['captures'] = verify_consumer_captures(terminal, images, field, prefix, specimens)
                record[label]['qualified'] = True
                save()
            finally:
                for key, value in previous.items():
                    if value is None:
                        os.environ.pop(key, None)
                    else:
                        os.environ[key] = value
            packaging.clean_generated_products(extracted, manifest['files_sha256'])
            admission.require(all(admission.digest(extracted / name) == digest
                for name, digest in review['extracted_file_sha256'].items()),
                'Sealed payload changed during extracted consumer execution: ' + label)
        admission.require(all(admission.digest(extracted / name) == digest
            for name, digest in review['extracted_file_sha256'].items()), 'Fresh extracted package changed after ordinary Workbench')
        admission.require(admission.digest(archive) == record['archive_sha256'], 'Original downloaded archive changed')
        graphical_routes = {'workshop_smoke': review['graphical']['qualified'],
            'workshop_default': review['default_owner']['qualified'],
            'ordinary_workbench': record['ordinary_workbench_graphical']['qualified'],
            'compatibility_workbench': record['compatibility_workbench_graphical']['qualified'],
            'collision_smoke': record['fresh-zip-collision-graphical']['qualified'],
            'collision_default': record['collision_default']['qualified'],
            'mechanical_consumers': record['fresh-zip-mechanical-consumers']['qualified'],
            'destructible_material': record['fresh-zip-objectshard']['qualified']}
        if manifest.get('delivery_profile') == 'cumulative-mechanical':
            graphical_routes.update(cumulative_workbench=record['fresh-zip-cumulative-graphical']['qualified'],
                                    cumulative_default=record['cumulative_default']['qualified'])
        record.update(ok=True, restored_pristine=True, graphical_routes=graphical_routes,
            all_graphical_routes_qualified=all(graphical_routes.values()),
            graphical_scope='All hosted graphical entry points qualified; physical owner acceptance pending'
                if all(graphical_routes.values()) else 'See individual qualified and unsupported graphical routes; physical owner acceptance pending')
    except (OSError, ValueError, RuntimeError, KeyError, zipfile.BadZipFile) as error:
        record['error'] = type(error).__name__ + ': ' + str(error)
    finally:
        save()
    print(json.dumps({key: record.get(key) for key in ['ok', 'archive_verified', 'graphical_scope', 'error']}))
    return 0 if record['ok'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
