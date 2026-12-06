#!/usr/bin/env python3
"""Reread original engineering consumer receipts without claiming a local full ZIP.

The separate hosted byte inspection authenticates the complete 2.96 GB sealed
archive. This local reader authenticates its bounded original manifest/runtime
export and every original consumer log, PNG, readback and native ledger using
the frozen R2 predicate modules. No process is executed and no archive or
qualification receipt is rewritten.
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import tempfile
import zipfile

import desktop_review_008 as original

ROOT = Path(__file__).resolve().parents[2]
SOURCE = original.S
MANIFEST = 'material-audition-evaluator.json'
CONSOLE = 'Godot_v4.7-stable_win64_console.exe'
PRODUCER_RUN = 47638485900
PRODUCER_COMMIT = '5310e6d6827f3960442592ae814aa1bd55d6b507'
INNER_SHA = 'e9aa5b56a6299bbe7af126a70c870302c80fde558db3b3b1557c6bb20cc5651c'
INNER_BYTES = 2965315985
MANIFEST_SHA = '6049f1387caf2ed28b0c9332ae202bd40da9b2324e718823ad56d4db8bbc857f'
need = original.need
sha = original.sha


def read(path):
    return json.loads(path.read_text(encoding='utf-8'))


def file_sha(path):
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def one(directory, name):
    found = list(directory.rglob(name))
    need(len(found) == 1, 'Missing or ambiguous original receipt: ' + name)
    return found[0]


def extract_receipts(archive, expected_sha, destination):
    need(file_sha(archive) == expected_sha, 'Consumer outer artifact digest differs')
    inventory = {}
    with zipfile.ZipFile(archive) as zipped:
        need(len(zipped.namelist()) == len(set(zipped.namelist())), 'Duplicate consumer artifact member')
        for info in zipped.infolist():
            path = PurePosixPath(info.filename)
            need(not path.is_absolute() and '..' not in path.parts and '\\' not in info.filename,
                 'Unsafe consumer artifact member')
            if info.is_dir():
                continue
            destination_path = destination / info.filename
            retain = not any('userdata' in part for part in path.parts)
            if retain:
                destination_path.parent.mkdir(parents=True, exist_ok=True)
            digest = hashlib.sha256()
            with zipped.open(info) as source:
                output = destination_path.open('wb') if retain else None
                try:
                    while block := source.read(1024 * 1024):
                        digest.update(block)
                        if output is not None:
                            output.write(block)
                finally:
                    if output is not None:
                        output.close()
            inventory[info.filename] = digest.hexdigest()
    return inventory


def archive_fields(receipt):
    need(receipt.get('source_commit') == SOURCE and receipt.get('archive_sha256') == INNER_SHA and
         receipt.get('archive_bytes') == INNER_BYTES and receipt.get('package_manifest_sha256') == MANIFEST_SHA,
         'Original execution names another source/archive/manifest')


def graph_summary(value):
    completion = value.get('completion', {})
    if not completion:
        displayed = [case['completion'] for case in value.get('cases', [])
                     if isinstance(case.get('completion'), dict) and case['completion'].get('frames')]
        if len(displayed) == 1:
            completion = displayed[0]
    performance = completion.get('performance', {})
    return {**{key: value[key] for key in ('schema', 'status', 'source_commit', 'native_sha256', 'godot_sha256') if key in value},
            **{key: completion[key] for key in ('checks', 'failures', 'workbench_frame_observations', 'play_windows') if key in completion},
            'landscapes': len(completion.get('landscapes', [])),
            'frames': len(completion.get('frames', [])) + len(completion.get('comparison_frames', [])),
            'performance': {key: performance[key] for key in ('natural_shutdown', 'cut_tick', 'response_steps',
                'cut_cells', 'regrown_cut_cells', 'local_wake_observed', 'live_edit_tick') if key in performance},
            'observed_phase_rows': {phase: sum(row.get('phase') == phase for row in completion.get('samples', []))
                for phase in ('mature-before-cut', 'damage-response', 'mature-after-cut')}
            if performance else {}}


def independent(directory, publication_path, candidate, identity, engine, candidate_digest, bundle_digest, full_payload):
    pub = original.pub
    receipt = read(directory / 'independent-execution.json')
    archive_fields(receipt)
    need(receipt.get('schema') == 'cybersand.megaflora-performance.independent-package.v1' and
         receipt.get('status') == 'passed' and receipt.get('native_sha256') == candidate['native_sha256'] and
         receipt.get('disposition') == 'Draft/HOLD' and receipt.get('physical_owner_acceptance') is False and
         all(receipt.get(key) is True for key in ('fresh_extraction_path_contains_spaces',
             'unrelated_working_directory', 'shipped_launcher_natural_shutdown')) and
         receipt.get('archive_revalidation') == full_payload,
         'Original independent execution did not finish every custody predicate')
    expected = {'verify': ('verify', 1200), 'diagnostics': ('diagnostics', 1200),
                'legacy_botanical': ('legacy-botanical', 3000), 'botanical': ('botanical', 7800),
                'native_comparison': ('native-comparison', 7800), 'mature_application': ('mature-application', 4500)}
    need(set(receipt.get('processes', {})) == set(expected), 'Original six-process population differs')
    processes = {}
    for name, (stem, timeout) in expected.items():
        processes[name] = pub.verify_process(directory, stem, receipt['processes'][name], timeout)
    launcher = receipt.get('shipped_launcher', {})
    processes['shipped_launcher'] = pub.verify_process(directory, 'shipped-launcher', launcher.get('process', {}), 300)
    pub.verify_shipped_commands(receipt)
    launcher_readback = pub.evaluator.audition.verified_launcher(directory, identity, launcher)
    diagnostics = read(directory / 'owner-diagnostics/diagnostics.json')
    need(diagnostics.get('schema') == 'cybersand.megaflora-performance.owner-diagnostics.v1' and
         diagnostics.get('source_commit') == SOURCE and diagnostics.get('native_sha256') == candidate['native_sha256'] and
         diagnostics.get('manifest_sha256') == MANIFEST_SHA and diagnostics.get('physical_owner_acceptance') is False and
         str(diagnostics.get('platform', '')).startswith('Windows'), 'Actual extracted diagnostics differ')
    botanical = pub.botanical.verify_execution(directory / 'botanical', candidate, engine)
    legacy = pub.evaluator.legacy_app.verify_execution(directory / 'legacy-botanical', candidate, engine)
    mature = pub.app.verify_execution(original.R, directory / 'mature-application', candidate, engine)
    native_path = directory / 'native-comparison/report.json'
    native = read(native_path)
    need(native.get('bundle_manifest_sha256') == bundle_digest and native.get('status') == 'passed' and
         native.get('cases') == list(pub.timing.QUICK) and native.get('workers') == [1],
         'Original extracted native QUICK population or bundle differs')
    reduced = pub.review.review(native_path, original.R, SOURCE)
    need(all(group['qualified_comparison'] for group in reduced['groups']), 'Extracted native windows are incomplete')
    for key, path in (('botanical_execution_sha256', 'botanical/execution.json'),
                      ('legacy_execution_sha256', 'legacy-botanical/execution.json'),
                      ('native_comparison_sha256', 'native-comparison/report.json'),
                      ('mature_application_sha256', 'mature-application/execution.json')):
        need(receipt.get(key) == file_sha(directory / path), 'Original independent receipt hash differs: ' + key)
    hosted = read(publication_path)
    archive_fields(hosted)
    need(hosted.get('schema') == 'cybersand.material-closure.complete-consumer-review.v1' and
         hosted.get('status') == 'passed' and hosted.get('complete_verify_independent_executed') is True and
         hosted.get('independent_execution_sha256') == file_sha(directory / 'independent-execution.json') and
         hosted.get('native_sha256') == candidate['native_sha256'] and hosted.get('source_tree') == candidate['source_tree'] and
         hosted.get('candidate_manifest_sha256') == candidate_digest and hosted.get('disposition') == 'Draft/HOLD' and
         hosted.get('execution_inputs') == 2990 and hosted.get('native_inputs') == 132 and
         hosted.get('publication_validator_sha256') == file_sha(original.R / 'tools/material_convergence/publication.py') and
         hosted.get('reviewer_sha256') == file_sha(original.R / 'tools/material_convergence/delivery_review.py') and
         hosted.get('runtime_publication_performed') is False and hosted.get('new_application_execution') is False and
         hosted.get('physical_owner_acceptance') is False,
         'Actual hosted complete unchanged publication-consumer review is missing or inconsistent')
    return {'original_six_processes': processes, 'source_bound_command_routes_verified': True,
            'actual_spaced_extraction_and_unrelated_output_verified': True,
            'botanical13': graph_summary(botanical), 'legacy10': graph_summary(legacy),
            'mature_application': graph_summary(mature), 'shipped_launcher': launcher_readback,
            'native_quick_review': reduced, 'hosted_complete_publication_review': hosted,
            'hosted_complete_publication_review_sha256': file_sha(publication_path),
            'independent_execution_sha256': file_sha(directory / 'independent-execution.json')}


def relocated(directory, candidate, identity, engine, candidate_digest, full_payload):
    pub = original.pub
    receipt = read(directory / 'package-execution.json')
    archive_fields(receipt)
    need(receipt.get('schema') == 'cybersand.megaflora002.package-execution.v1' and receipt.get('status') == 'passed' and
         receipt.get('relocated_zip_executed') is True and receipt.get('owner_acceptance') == 'PENDING' and
         receipt.get('sealed_archive_consumed') is True and receipt.get('archive_revalidation') == full_payload and
         receipt.get('inherited_execution_sha256') == file_sha(directory / 'inherited/package-execution.json') and
         receipt.get('botanical_execution_sha256') == file_sha(directory / 'botanical/execution.json'),
         'Original relocated cumulative archive receipt is incomplete')
    process = pub.verify_process(directory, 'botanical-extraction', read(directory / 'botanical-extraction.receipt.json'), 7800)
    botanical = pub.botanical.verify_execution(directory / 'botanical', candidate, engine)
    inherited = directory / 'inherited'
    inherited_receipt = read(inherited / 'package-execution.json')
    archive_fields(inherited_receipt)
    need(inherited_receipt.get('schema') == 'cybersand.material-renaissance.package-execution' and
         inherited_receipt.get('status') == 'passed' and inherited_receipt.get('relocated_zip_executed') is True and
         inherited_receipt.get('audition_sha256') == file_sha(inherited / 'audition/package-execution.json') and
         inherited_receipt.get('renaissance_sha256') == file_sha(inherited / 'renaissance/execution.json') and
         identity.get('material_renaissance', {}).get('owner_acceptance') == 'PENDING',
         'Original inherited material archive receipt differs')
    audition = inherited / 'audition'
    result = read(audition / 'package-execution.json')
    need(result.get('status') == 'passed' and result.get('relocated_zip_executed') is True and
         result.get('relocated_with_bundled_tools') is True and
         result.get('delivered_archive', {}).get('sha256') == INNER_SHA and
         result.get('delivered_archive', {}).get('bytes') == INNER_BYTES and
         result.get('package_manifest_sha256') == MANIFEST_SHA, 'Original extracted audition archive identity differs')
    base = pub.evaluator.audition
    audition_result = base.verified_execution(audition, candidate, graphical=True,
        candidate_digest=candidate_digest, godot_digest=engine, additional_frames=pub.captures.AUDITION_SCENES)
    for path, digest in result.get('files_sha256', {}).items():
        relative = Path(path)
        need(not relative.is_absolute() and '..' not in relative.parts and file_sha(audition / relative) == digest,
             'Original extracted audition evidence changed: ' + path)
    required = {'shipped-launcher.log', 'shipped-launcher.receipt.json', 'shipped-launcher-native.json',
                'shipped-launcher-native.png', 'shipped-launcher-engine.log'}
    need(required <= set(result.get('files_sha256', {})), 'Shipped extracted launcher evidence is incomplete')
    launcher = base.verified_launcher(audition, candidate, result.get('shipped_launcher', {}))
    isolated = {}
    for name, marker in (('test_material_lab_ui', 'MATERIAL_LAB_UI:'), ('test_material_lab_world', 'Materials Lab World UI:')):
        stem = 'isolated-' + name
        need({stem + '.log', stem + '.receipt.json'} <= set(result.get('files_sha256', {})),
             'Original isolated bundled authoring population is incomplete')
        row = read(audition / (stem + '.receipt.json'))
        text = (audition / (stem + '.log')).read_text(encoding='utf-8', errors='replace')
        need(row == result.get('isolated_authoring', {}).get(name) and row.get('status') == 'passed' and
             type(row.get('exit_code')) is int and row['exit_code'] == 0 and
             row.get('log_sha256') == file_sha(audition / (stem + '.log')) and not pub.custody.ERRORS.search(text) and
             row.get('completion') == pub.custody.completion(text, marker),
             'Original isolated authoring execution failed or changed')
        isolated[name] = row
    renaissance = pub.renaissance.verify_execution(inherited / 'renaissance', candidate, True, engine)
    return {'botanical13': graph_summary(botanical), 'botanical_process': process,
            'exact48_original_audition': graph_summary(audition_result), 'renaissance': graph_summary(renaissance),
            'isolated_authoring': isolated, 'shipped_launcher': launcher,
            'all_original_extracted_receipt_predicates_reread_locally': True,
            'package_execution_sha256': file_sha(directory / 'package-execution.json')}


def review(args):
    original.initialize(args.checkout)
    report = {'schema': 'cybersand.megaflora008.engineering-consumer-byte-review.v1', 'status': 'INCOMPLETE',
              'source_commit': SOURCE, 'kind': args.kind, 'workflow_run': PRODUCER_RUN,
              'apparatus_commit': PRODUCER_COMMIT, 'artifact_id': args.artifact_id,
              'artifact_sha256': args.sha, 'complete_original_archive_downloaded_locally': False,
              'new_application_execution': False, 'runtime_publication_performed': False,
              'physical_owner_acceptance': False, 'reviewer_sha256': file_sha(Path(__file__))}
    try:
        byte_review = read(args.byte_review)
        need(byte_review.get('status') == 'PASS-BOUNDED-LOCAL-AND-COMPLETE-HOSTED-ARCHIVE-CUSTODY' and
             byte_review.get('source_commit') == SOURCE and byte_review.get('archive_identity', {}).get('archive_sha256') == INNER_SHA,
             'Complete hosted/bounded-local archive custody is not authenticated')
        need(file_sha(args.proof) == byte_review['artifact_sha256'], 'Authenticated bounded proof archive differs')
        with zipfile.ZipFile(args.proof) as outer:
            subset = outer.read(byte_review['bounded_raw_proof']['file'])
        need(sha(subset) == byte_review['bounded_raw_proof']['sha256'], 'Authenticated original byte subset differs')
        with tempfile.TemporaryDirectory(prefix='megaflora008-engineering-consumer-', dir=args.temporary) as temp:
            temp = Path(temp)
            with zipfile.ZipFile(io.BytesIO(subset)) as z:
                raw_manifest = z.read(MANIFEST)
                need(sha(raw_manifest) == MANIFEST_SHA, 'Sealed original manifest bytes differ')
                identity = json.loads(raw_manifest)
                def raw(path):
                    data = z.read(path)
                    need(sha(data) == identity['files_sha256'][path], 'Sealed original member differs: ' + path)
                    return data
                candidate_bytes = raw('qualification/candidate/material-audition-candidate.json')
                candidate = json.loads(candidate_bytes)
                need(candidate['source_commit'] == SOURCE and candidate['native_sha256'] == byte_review['native_sha256'] and
                     len(candidate['execution_inputs']) == 2990 and len(candidate['native_inputs']) == 132,
                     'Bundled candidate differs from complete source-input review')
                engine = sha(raw(CONSOLE))
                bundle_digest = sha(raw('native-comparison/manifest.json'))
                original.pub.delivery_contract.validate_exact_report(json.loads(raw('qualification/performance-exact-msvc.json')),
                                                                     original.R, SOURCE)
                bundle = temp / 'bundle'
                bundle.mkdir()
                for name in ('manifest.json', 'control-megaflora-scale.exe', 'candidate-megaflora-scale.exe'):
                    (bundle / name).write_bytes(raw('native-comparison/' + name))
                original.pub.evaluator.verify_bundle(bundle, SOURCE, original.R)
            evidence = temp / 'consumer'
            evidence.mkdir()
            report['consumer_original_member_sha256'] = extract_receipts(args.artifact, args.sha, evidence)
            full_payload = byte_review['complete_payload_review']
            if args.kind == 'independent':
                location = one(evidence, 'independent-execution.json').parent
                results = independent(location, one(evidence, 'publication-consumer-review.json'), candidate,
                                      identity, engine, sha(candidate_bytes), bundle_digest, full_payload)
            else:
                matches = [p for p in evidence.rglob('package-execution.json')
                           if read(p).get('schema') == 'cybersand.megaflora002.package-execution.v1']
                need(len(matches) == 1, 'Original cumulative relocated execution is missing or ambiguous')
                results = relocated(matches[0].parent, candidate, identity, engine, sha(candidate_bytes), full_payload)
            report.update(status='PASS-ORIGINAL-ENGINEERING-' + args.kind.upper(), source_tree=candidate['source_tree'],
                          native_sha256=candidate['native_sha256'], godot_sha256=engine,
                          archive_sha256=INNER_SHA, archive_bytes=INNER_BYTES, package_manifest_sha256=MANIFEST_SHA,
                          byte_review_sha256=file_sha(args.byte_review), proof_artifact_sha256=file_sha(args.proof),
                          unchanged_validator_source_sha256=original.original_modules(), scope_results=results,
                          scope='The actual Windows job ran unchanged frozen consumer processes against the full archive. '
                                'The complete raw archive was separately inspected on a pinned hosted reader. '
                                'This local review reread all exported original consumer receipts using frozen predicates; '
                                'it does not claim a local download of the complete engineering archive.')
    except BaseException as error:
        report.update(status='FAIL-ORIGINAL-ENGINEERING-' + args.kind.upper(), error=str(error))
        raise
    finally:
        temporary_output = args.output.with_suffix(args.output.suffix + '.writing')
        temporary_output.write_text(json.dumps(report, sort_keys=True, indent=2) + '\n')
        temporary_output.replace(args.output)
    print(json.dumps({key: report[key] for key in ('status', 'source_commit', 'kind', 'native_sha256')}, indent=2))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--kind', choices=('relocated', 'independent'), required=True)
    for key in ('artifact', 'proof', 'byte-review', 'checkout', 'temporary', 'output'):
        parser.add_argument('--' + key, type=Path, required=True)
    parser.add_argument('--artifact-id', type=int, required=True)
    parser.add_argument('--sha', required=True)
    review(parser.parse_args())
