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
import sys
import zipfile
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
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--archive', type=Path, required=True)
    parser.add_argument('--delivery-receipt', type=Path, required=True)
    parser.add_argument('--expected-source', required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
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
        archive = args.archive.resolve(strict=True)
        delivery = admission.strict_json(args.delivery_receipt)
        record.update(archive_sha256=admission.digest(archive), delivery_sha256=admission.digest(args.delivery_receipt),
                      reviewer_sha256=admission.digest(Path(__file__)))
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
                    (evidence / (process_label + '.log')).read_text(errors='replace'),
                    'RAPIER_PRODUCTION_WORKBENCH_TEST')
            record[label] = result
            save()
            admission.require(result['status'] == 'pass' and result.get('terminal_report', {}).get('owned') is owned,
                'Fresh extracted Workbench did not qualify the requested ownership route: ' + label)
            packaging.clean_generated_products(extracted, manifest['files_sha256'])
            environment = os.environ.copy()
            environment.update(CYBERSAND_LAUNCH_READY_RECEIPT=str(evidence / (label + '-ready.json')),
                               CYBERSAND_LAUNCH_QUIT_AFTER_READY='0', CYBERSAND_SOURCE_REVISION=args.expected_source)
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
        packaging.clean_generated_products(extracted, manifest['files_sha256'])
        admission.require(all(admission.digest(extracted / name) == digest
            for name, digest in review['extracted_file_sha256'].items()), 'Fresh extracted package changed after ordinary Workbench')
        admission.require(admission.digest(archive) == record['archive_sha256'], 'Original downloaded archive changed')
        record.update(ok=True, restored_pristine=True, graphical_scope=review['graphical_scope'])
    except (OSError, ValueError, RuntimeError, KeyError, zipfile.BadZipFile) as error:
        record['error'] = type(error).__name__ + ': ' + str(error)
    finally:
        save()
    print(json.dumps({key: record.get(key) for key in ['ok', 'archive_verified', 'graphical_scope', 'error']}))
    return 0 if record['ok'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
