#!/usr/bin/env python3
"""Replay complete final Windows-consumer receipts with frozen validators."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path, PureWindowsPath
import shutil
import subprocess
import zipfile
import review
import review_owner_archive as owner

PRODUCERS = {
    "windows-build": (143906277372, "Pinned Windows native cross-build", "windows-build"),
    "relocated": (143965664230, "Qualified Windows assembly and relocated offline evaluator", "windows-evidence"),
    "independent": (143965664130, "Independently downloaded Windows archive and shipped commands", "independent-windows"),
}


def validate_registration(value):
    review.require(value.get("schema") == "cybersand.material-convergence.consumer-review-request.v1" and
        value.get("source_commit") == review.SOURCE and value.get("source_tree") == review.TREE and
        value.get("run_id") == review.RUN and value.get("run_attempt") == 1 and
        value.get("runtime_publication") is False and value.get("physical_owner_acceptance") is False,
        "Consumer review registration has another source, attempt or disposition")
    entries = value.get("artifacts", {})
    review.require(set(entries) == set(PRODUCERS) and len({row.get("id") for row in entries.values()}) == len(PRODUCERS),
        "The complete build and both distinct consumer artifacts are mandatory")
    for key, row in entries.items():
        review.require(type(row.get("id")) is int and row["id"] > 0 and type(row.get("bytes")) is int and
            0 < row["bytes"] <= 512 * 1024 ** 2 and review.HEX.fullmatch(str(row.get("sha256"))),
            "Missing complete bounded original artifact identity: " + key)
    review.require(entries["windows-build"] == {"id":15671616836,"bytes":11430645,
        "sha256":"d3953805fd50d014350143474dfdcd91323912579db300cd0d9bc6eae781e5b5"},
        "The original Windows build artifact changed")
    return entries


def validate_producer(key, expected, artifact, job):
    job_id, name, kind = PRODUCERS[key]
    review.require(job.get("id") == job_id and job.get("name") == name and job.get("run_id") == review.RUN and
        job.get("head_sha") == review.SOURCE and job.get("run_attempt") == 1 and
        job.get("status") == "completed" and job.get("conclusion") == "success",
        "Consumer/build producer did not pass for the exact original source and attempt: " + key)
    creator = artifact.get("workflow_run", {})
    review.require(artifact.get("id") == expected["id"] and
        artifact.get("name") == f"megaflora-performance-001-{kind}-{review.SOURCE}-{review.RUN}-1" and
        artifact.get("size_in_bytes") == expected["bytes"] and artifact.get("digest") == "sha256:" + expected["sha256"] and
        artifact.get("expired") is False and creator.get("id") == review.RUN and creator.get("head_sha") == review.SOURCE,
        "Consumer/build artifact differs from the registered original bytes: " + key)


def recorded_canonical_package(independent, applications):
    """Bind this original Windows short/long path pair to six actual Godot commands."""
    package = PureWindowsPath(independent['shipped_launcher']['process']['command'][0]).parent
    required = {'legacy_botanical': 'legacy_execution_sha256',
        'botanical': 'botanical_execution_sha256', 'mature_application': 'mature_application_sha256'}
    review.require(set(applications) == set(required), 'All three authenticated application witnesses are required')
    roots, witnesses = set(), []
    engine_name = 'Godot_v4.7-stable_win64_console.exe'
    for kind, digest_field in required.items():
        item = applications[kind]
        receipt = item['receipt']
        review.require(item['sha256'] == independent[digest_field] and
            receipt['status'] == 'passed' and receipt['source_commit'] == review.SOURCE and
            receipt['native_sha256'] == review.RUNTIMES['windows'] and
            receipt['godot_sha256'] == review.ENGINES['windows'],
            'Canonical path witness differs from its authenticated application receipt')
        if kind != 'mature_application':
            outer = independent['processes'][kind]['command']
            review.require(outer.count('--root') == 1 and outer.count('--godot') == 1 and
                PureWindowsPath(outer[outer.index('--root') + 1]) == package / 'source' and
                PureWindowsPath(outer[outer.index('--godot') + 1]) == package / engine_name,
                'Original application wrapper does not name the same extracted package')
        cases = receipt['cases']
        review.require(len(cases) == 2, 'Both original import and graphical process witnesses are required')
        for case in cases:
            command = case['command']
            root = PureWindowsPath(command[0]).parent
            review.require(case['status'] == 'passed' and case['exit_code'] == 0 and
                PureWindowsPath(command[0]).name == engine_name and command.count('--path') == 1 and
                PureWindowsPath(command[command.index('--path') + 1]) == root / 'source' / 'godot',
                'Recorded canonical engine/project roots disagree')
            roots.add(root)
        witnesses.append({'application': kind, 'execution_sha256': item['sha256'],
            'natural_processes': len(cases)})
    review.require(len(roots) == 1, 'Original application processes disagree on the canonical package root')
    canonical = next(iter(roots))
    relation = 'identical recorded paths'
    if canonical != package:
        review.require(package.parts[:3] == ('C:\\', 'Users', 'RUNNER~1') and
            canonical.parts[:3] == ('C:\\', 'Users', 'runneradmin') and
            package.parts[3:] == canonical.parts[3:] and '..' not in package.parts and
            package.parts[-1] == 'Fresh extraction with spaces' and
            package.parts[-2].startswith('CyberSand Independent Download '),
            'Only the exact observed profile alias with every extraction component unchanged is supported')
        relation = 'original RUNNER~1 wrapper path and runneradmin canonical path corroborated by all six recorded application commands'
    return canonical, {'wrapper_package': str(package), 'canonical_package': str(canonical),
        'relation': relation, 'application_witnesses': witnesses,
        'source_mechanism': 'Frozen owner_tools.py resolves --package strictly; timing.py strictly resolves that package bundle and authenticates both regular binaries before executing them.',
        'scope': 'Receipt-bound normalization of this registered execution only; no generic prefix substitution or new filesystem identity claim.'}


def verify_shipped_native_bindings(independent, native, bundle, applications=None):
    """Supplement frozen raw-row review with both executable and output paths."""
    package = PureWindowsPath(independent['shipped_launcher']['process']['command'][0]).parent
    review.require(PureWindowsPath(independent['processes']['native_comparison']['command'][0]) ==
        package / 'Compare native performance.cmd', 'Native wrapper differs from the original extracted package')
    canonicalization = None
    if applications is not None:
        package, canonicalization = recorded_canonical_package(independent, applications)
    native_out = PureWindowsPath(independent['processes']['native_comparison']['command'][3])
    review.require(native['source_inputs'] == bundle['source_inputs'] and native['builds'] == bundle['builds'],
        "Shipped native comparison changed the exact bundle source/build receipts")
    bindings = []
    for group in native['groups']:
        for run in group['runs']:
            role = run['role']
            review.require(role in ('control', 'candidate'), "Unknown shipped comparison role")
            command = run['process']['command']
            wanted_binary = package / 'native-comparison' / bundle['binaries'][role]['file']
            wanted_output = native_out / 'runs' / f"{group['case']}-w{group['workers']}" / f"{run['sequence']}-{role}"
            review.require(len(command) >= 2 and PureWindowsPath(command[0]) == wanted_binary and
                PureWindowsPath(command[1]) == wanted_output,
                "Native process did not use the shipped role executable and exact isolated output")
            build_raw = json.dumps(bundle['builds'][role], sort_keys=True, separators=(',', ':')).encode()
            bindings.append({'case': group['case'], 'workers': group['workers'], 'role': role,
                'sequence': run['sequence'], 'binary_path': command[0], 'output_path': command[1],
                'binary_sha256': bundle['binaries'][role]['sha256'],
                'source_commit': bundle['source_inputs'][role]['commit'],
                'native_inputs_sha256': bundle['source_inputs'][role]['native_inputs_sha256'],
                'build_receipt_canonical_json_sha256': hashlib.sha256(build_raw).hexdigest()})
    review.require(len(bindings) == 12, "The original complete quick one-worker ABBA needs twelve native processes")
    return {'status': 'passed', 'process_bindings': bindings, 'recorded_path_normalization': canonicalization,
        'scope': 'Additional exact shipped executable/output paths and identical bundle source/build objects; frozen native raw-row validation also remains mandatory.'}


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root",type=Path,required=True)
    parser.add_argument("--owner-evidence",type=Path,required=True)
    parser.add_argument("--registration",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    root, original_owner, output=args.source_root.resolve(strict=True),args.owner_evidence.resolve(strict=True),args.output.resolve()
    review.require(not output.exists(),"Use a fresh immutable consumer review directory")
    output.mkdir(parents=True)
    result={"schema":"cybersand.material-convergence.complete-consumer-byte-review.v1","status":"running",
        "source_commit":review.SOURCE,"source_tree":review.TREE,"original_run_id":review.RUN,"original_run_attempt":1,
        "review_source":os.environ.get("GITHUB_SHA"),"review_run_id":os.environ.get("GITHUB_RUN_ID"),
        "review_attempt":os.environ.get("GITHUB_RUN_ATTEMPT"),"artifacts":{},
        "actual_target_execution_repeated":False,"runtime_publication_performed":False,
        "physical_owner_acceptance":False,"disposition":"Draft/HOLD"}
    try:
        for expression,expected in (("HEAD",review.SOURCE),("HEAD^{tree}",review.TREE)):
            review.require(subprocess.check_output(["git","-C",str(root),"rev-parse",expression],text=True).strip()==expected,
                "Consumer validators are not the frozen source")
        entries=validate_registration(review.read_json(args.registration))
        prior=review.read_json(original_owner/'review.json')
        review.require(prior.get('status')=='passed' and prior.get('source_commit')==review.SOURCE and
            prior.get('artifact_id')==owner.ARTIFACT['id'] and
            prior.get('outer_archive',{}).get('sha256')==owner.ARTIFACT['sha256'],
            "A complete exact-owner archive replay is required")
        review.require(review.sha(original_owner/'original-owner-artifact.zip')==owner.ARTIFACT['sha256'],
            "Original downloaded owner artifact changed")
        archive=original_owner/owner.INNER
        sealed=review.read_json(original_owner/owner.SIDECAR)
        owner.validate_identity(sealed,archive.stat().st_size)
        review.require(review.sha(archive)==sealed['archive_sha256'],"Original inner archive changed")
        result['archive_sha256']=sealed['archive_sha256']
        result['archive_bytes']=sealed['archive_bytes']
        result['package_manifest_sha256']=sealed['package_manifest_sha256']
        downloads,expanded=output/'original-downloads',output/'expanded'
        downloads.mkdir();expanded.mkdir()
        for key,expected in entries.items():
            artifact,job=review.api(f"/actions/artifacts/{expected['id']}"),review.api(f"/actions/jobs/{PRODUCERS[key][0]}")
            validate_producer(key,expected,artifact,job)
            review.write(output/'producer-metadata'/(key+'.json'),{'artifact':artifact,'job':job})
            original=downloads/(key+'.zip')
            authenticated=review.download(expected,original)
            inventory=review.extract_and_inventory(original,expanded/key)
            review.write(output/'payload-inventories'/(key+'.json'),inventory)
            result['artifacts'][key]={'id':expected['id'],**authenticated,'payload_files':len(inventory)}
        publication=review.private_module('frozen_complete_consumer_validation',root/'tools/material_convergence/publication.py')
        candidate_directory=expanded/'windows-build'
        candidate=publication.custody.verify(root,candidate_directory,'windows')
        review.require(candidate['source_commit']==review.SOURCE and candidate['source_tree']==review.TREE and
            candidate['native_sha256']==review.RUNTIMES['windows'] and candidate['run_id']==str(review.RUN) and
            candidate['run_attempt']=='1' and candidate['toolchain_drift'] is False,
            "Complete original Windows candidate custody differs")
        independent_directory=expanded/'independent/evidence/independent-windows'
        relocated_directory=expanded/'relocated/relocated-package'
        retained_sidecar=expanded/'independent/downloaded'/owner.SIDECAR
        review.require(retained_sidecar.read_bytes()==(original_owner/owner.SIDECAR).read_bytes(),
            "Independently executed artifact retained another immutable sidecar")
        independent=publication.verify_independent(independent_directory,archive,candidate)
        relocated=publication.verify_relocated(relocated_directory,archive,candidate,
            review.sha(candidate_directory/publication.custody.MANIFEST))
        with zipfile.ZipFile(archive) as zipped:
            bundle = json.loads(zipped.read('native-comparison/manifest.json'))
        native_path = independent_directory / 'native-comparison/report.json'
        native = review.read_json(native_path)
        applications = {}
        for kind, relative in {'legacy_botanical': 'legacy-botanical/execution.json',
                'botanical': 'botanical/execution.json', 'mature_application': 'mature-application/execution.json'}.items():
            path = independent_directory / relative
            applications[kind] = {'receipt': review.read_json(path), 'sha256': review.sha(path)}
        result['shipped_native_process_bindings'] = verify_shipped_native_bindings(independent, native, bundle, applications)
        # Preserve the independently recomputed measurements, not producer ratios.
        reduced_native = publication.review.review(native_path, root, review.SOURCE)
        native_review_path = output / 'native-comparison-independent-review.json'
        review.write(native_review_path, reduced_native)
        review.emit_file('MATERIAL_NATIVE_COMPARISON_REVIEW_JSON', native_review_path)
        diagnostics_path = independent_directory / 'owner-diagnostics/diagnostics.json'
        diagnostics = review.read_json(diagnostics_path)
        result['shipped_native_performance'] = {
            'independent_review_sha256': review.sha(native_review_path),
            'hardware': reduced_native['hardware'],
            'owner_diagnostics_sha256': review.sha(diagnostics_path),
            'owner_hardware': diagnostics.get('hardware'),
            'owner_hardware_query_error': diagnostics.get('hardware_query_error'),
            'groups': [{**{key: group.get(key) for key in ('case', 'workers', 'qualified_comparison',
                'equal_visited_work', 'all_tick_biological_scheduling_work_equal', 'speedups', 'damage_speedups')},
                'runs': [{'role': run['role'], 'sequence': run['sequence'],
                    'native_summary': run['result']['summary'],
                    'observed_worker_distribution': run['observed_worker_distribution'],
                    'phases': {phase: run['result'][phase] for phase in
                        ('all', 'active', 'rest', 'rest_nonwrap', 'rest_epoch_wraps')}}
                    for run in group['runs']]} for group in reduced_native['groups']],
            'scope': 'Recomputed complete shipped one-worker quick ABBA on this hosted Windows machine only; not physical owner or complete registered performance admission.'}
        for report in (independent,relocated):
            review.require(report['archive_sha256']==sealed['archive_sha256'] and
                report['package_manifest_sha256']==sealed['package_manifest_sha256'],
                "The two consumers did not execute the identical sealed archive")
        result['independent']={'status':'passed','complete_frozen_validator_passed':True,
            'fresh_extraction_path_contains_spaces':independent['fresh_extraction_path_contains_spaces'],
            'unrelated_working_directory':independent['unrelated_working_directory'],
            'shipped_launcher_natural_shutdown':independent['shipped_launcher_natural_shutdown'],
            'processes':{key:{field:row.get(field) for field in ('status','exit_code','elapsed_seconds','timeout_seconds')}
                for key,row in independent['processes'].items()},
            'archive_revalidation':independent['archive_revalidation']}
        result['relocated']={'status':'passed','complete_frozen_validator_passed':True,
            'relocated_zip_executed':relocated['relocated_zip_executed'],
            'sealed_archive_consumed':relocated['sealed_archive_consumed'],
            'archive_revalidation':relocated['archive_revalidation']}
        for name,path in {'independent-execution.json':independent_directory/'independent-execution.json',
                'relocated-package-execution.json':relocated_directory/'package-execution.json'}.items():
            target=output/'retained-receipts'/name;target.parent.mkdir(exist_ok=True);shutil.copyfile(path,target)
        for key,expected in entries.items():
            review.require(review.sha(downloads/(key+'.zip'))==expected['sha256'],'Original consumer archive changed')
        result['status']='passed'
        result['scope']='Independent full-byte replay of both actual original Windows consumers and their shared sealed archive; no new target run, runtime publication or physical owner acceptance.'
    except BaseException as error:
        result.update(status='failed',error_type=type(error).__name__,error=str(error))
        raise
    finally:
        review.write(output/'review.json',result)
        review.emit_file('MATERIAL_CONSUMER_REVIEW_JSON',output/'review.json')


if __name__=='__main__':main()
