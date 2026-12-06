#!/usr/bin/env python3
"""Join independently executed AMD evidence by source, producer and archive bytes.

This is additional evidence. It never replaces a failed original family, changes
an observation allowance, or grants an acceptance-contract exception.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import stat
import sys
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/ci'))
from performance_history import GitHub, strict_json
import admission
import collect

SCHEMA = 'cybersand.material-closure-004.renewal-join.v1'
MAX_ARCHIVE_BYTES = 256 * 1024 * 1024
MAX_EXPANDED_BYTES = 1024 * 1024 * 1024
MAX_MEMBERS = 8192
PRIOR_COHORT = {
    'source_commit': '4c0d9ef37e4f3581e23f52cfd9abf458a3ad31aa',
    'run_id': 47206857481,
    'allocations': [1, 2, 3, 4],
    'policy': 'retain-all-supported-outcomes',
}
ADDITIONAL_PRIOR_COHORT = {
    'source_commit': '3e9a3928802c29be9bbebff4b7866762908ffebb',
    'run_id': 47217431855,
    'allocations': [1, 2, 3, 4],
    'policy': 'retain-all-supported-outcomes',
}
MEASUREMENT_INPUTS = (
    'tools/material_convergence/amd_renewal.py',
    'tools/material_renaissance/benchmark.py',
    'tools/megaflora_performance/compare.py',
    'tools/megaflora_performance/timing.py',
)
COHORT_WORKFLOW = '.github/workflows/material-performance-closure-004.yml'
COHORT_REGISTRATION = '.github/megaflora-performance-001-run.json'


def require(condition, message):
    if not condition:
        raise ValueError('source-bound renewal: ' + message)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def producer(snapshot, source, allocation, peers=None):
    """A green screen alone is not executed AMD evidence."""
    require(type(allocation) is int and 1 <= allocation <= 4, 'allocation is outside the registered four-host cohort')
    require(not admission.snapshot_errors(snapshot), 'exact-attempt metadata is incomplete')
    run = snapshot['run']
    require(run['head_sha'] == source, 'producer workflow belongs to another frozen source')
    gate = admission.Gate('amd-renewal-' + str(allocation),
        'Source-bound AMD ordinary and mature-rest renewal ' + str(allocation),
        ('Record actual host before native execution', 'Execute both unchanged AMD populations'),
        ('amd-renewal-' + str(allocation),))
    jobs = [job for job in snapshot['jobs']['jobs'] if job.get('name') == gate.job]
    require(len(jobs) == 1, 'missing or ambiguous registered producer job')
    result = admission.observation(snapshot, gate, jobs[0], peers)
    require(result['status'] == 'passed', 'renewal job or actual execution step did not pass: ' + result['reason'])
    require(len(result['artifacts']) == 1, 'renewal must retain one complete producer archive')
    artifact = result['artifacts'][0]
    require(isinstance(artifact.get('digest'), str) and re.fullmatch(r'sha256:[0-9a-f]{64}', artifact['digest']),
            'producer archive digest is absent')
    return result


def unpack(archive, destination, expected):
    """Verify the downloaded archive before materializing its bounded members."""
    require(archive.is_file() and not archive.is_symlink(), 'archive must be a regular file')
    require(archive.stat().st_size == expected['size_in_bytes'] <= MAX_ARCHIVE_BYTES, 'archive byte count differs')
    raw = archive.read_bytes()
    require('sha256:' + sha(raw) == expected['digest'], 'downloaded archive digest differs from the producer')
    require(not destination.exists(), 'use a fresh evidence directory')
    with zipfile.ZipFile(archive) as zipped:
        members = zipped.infolist()
        require(0 < len(members) <= MAX_MEMBERS, 'archive member bound exceeded')
        names = [member.filename for member in members]
        require(len(names) == len(set(names)), 'duplicate archive member')
        require(sum(member.file_size for member in members) <= MAX_EXPANDED_BYTES, 'expanded archive bound exceeded')
        for member in members:
            path = PurePosixPath(member.filename)
            mode = member.external_attr >> 16
            require(member.filename and not path.is_absolute() and '..' not in path.parts and
                    '\\' not in member.filename and ':' not in member.filename and
                    not stat.S_ISLNK(mode), 'nonportable or aliased archive member')
        destination.mkdir(parents=True)
        zipped.extractall(destination)
    require('sha256:' + sha(archive.read_bytes()) == expected['digest'], 'archive changed during verification')
    return {'archive_sha256': sha(raw), 'archive_bytes': len(raw), 'members': len(members)}


def validate_screen(screen, source, run, allocation):
    require(screen.get('schema') == 'cybersand.material-closure-004.amd-host.v1' and
            screen.get('source_commit') == source and screen.get('run_id') == run['id'] and
            screen.get('run_attempt') == run['run_attempt'] and screen.get('allocation') == allocation,
            'host screen differs from source or producer identity')
    hardware = screen.get('hardware', {})
    model, count, affinity = hardware.get('cpu_model'), hardware.get('logical_cpus'), hardware.get('affinity')
    require(isinstance(model, str) and model.startswith('AMD ') and hardware.get('machine') == 'x86_64' and
            type(count) is int and count >= 4 and isinstance(affinity, list) and len(affinity) >= 4 and
            len(set(affinity)) == len(affinity) and all(type(cpu) is int and cpu >= 0 for cpu in affinity),
            'host is not an observed supported AMD population')
    require(screen.get('supported_host') is True and screen.get('original_contracts_changed') is False,
            'host screening did not authorize the registered population')
    return hardware


def registered_executions(snapshots, source, allocation):
    """Four host draws are registered once; a rerun cannot select a new draw.

Retained #845 job representations with the same immutable execution clocks are
one execution. A genuinely new attempt is refused, including after an adverse
measurement or unsupported Intel allocation. Its original metadata is retained.
"""
    name = 'Source-bound AMD ordinary and mature-rest renewal ' + str(allocation)
    actual = {}
    run_id = snapshots[-1]['run']['id']
    require([item['run']['run_attempt'] for item in snapshots] == list(range(1, len(snapshots) + 1)),
            'all exact-attempt metadata must be retained')
    for item in snapshots:
        require(not admission.snapshot_errors(item) and item['run']['head_sha'] == source and
                item['run']['id'] == run_id, 'cohort attempt belongs to another source or run')
        jobs = [job for job in item['jobs']['jobs'] if job.get('name') == name]
        require(len(jobs) == 1, 'allocation missing or ambiguous in a retained attempt')
        job = jobs[0]
        require(job.get('run_attempt') == item['run']['run_attempt'] and job.get('run_id') == run_id and
                job.get('head_sha') == source, 'represented allocation identity differs')
        key = admission.execution_key(job)
        require(key[0] == 'execution', 'actual allocation completion clocks are absent')
        actual.setdefault(key, {field: job.get(field) for field in
            ('id', 'run_id', 'run_attempt', 'head_sha', 'name', 'started_at', 'completed_at', 'conclusion', 'runner_name')})
    return list(actual.values())


def mature_builds(directory, report, publication):
    """Bind actual invoked executables to retained bytes, sources and link jobs."""
    _, bundle = publication.timing.load_bundle(directory / 'portable-native')
    require(bundle['source_inputs'] == report['source_inputs'] and bundle['builds'] == report['builds'],
            'mature portable bytes belong to another build or source')
    flags = publication.compare.compiler_flags(False, False, [])
    apparatus = publication.timing.APPARATUS.as_posix()
    outputs = {}
    for role in ('control', 'candidate'):
        source, build = report['source_inputs'][role], report['builds'][role]
        stage, built = directory / 'sources' / role, directory / 'build' / role
        require(publication.compare.native_inputs(stage) == source['inputs'] and
                sha((stage / apparatus).read_bytes()) == report['source_inputs']['apparatus_sha256'],
                'retained mature source snapshot or apparatus changed')
        require(strict_json((built / 'build.json').read_bytes()) == build and build['flags'] == flags and
                len(build['processes']) == len(publication.compare.CORE) + 1,
                'mature compiler population or build receipt changed')
        link = build['processes'][-1]
        command = link['command']
        require(len(command) == len(flags) + len(publication.compare.CORE) + 4 and
                Path(command[0]).name == 'g++-13' and command[1:1 + len(flags)] == flags and
                command[1 + len(flags)] == apparatus and command[-2] == '-o',
                'mature linker flags, apparatus or compiler differ')
        output = Path(command[-1])
        recorded_build = output.parent
        require(output.is_absolute() and output.name == 'megaflora-scale' and
                recorded_build.parts[-2:] == ('build', role) and
                command[2 + len(flags):-2] == [str(recorded_build / (name + '.o')) for name in publication.compare.CORE],
                'mature linker did not use all source-bound native objects')
        for name, process in zip((*publication.compare.CORE, 'link'), build['processes']):
            require(process.get('returncode') == 0 and not process.get('timed_out', False) and
                    process.get('timeout_seconds') == 1800 and
                    process.get('log_sha256') == sha((built / (name + '.log')).read_bytes()),
                    'mature original build log or natural completion differs')
            if name != 'link':
                expected = [command[0], *flags, '-c', 'native/src/' + name + '.cpp', '-o', str(recorded_build / (name + '.o'))]
                require(process.get('command') == expected, 'mature native object compiled different inputs')
        require(sha((built / output.name).read_bytes()) == build['binary_sha256'],
                'actual mature linker output differs from the retained portable runtime')
        outputs[role] = str(output)
    for group in report['groups']:
        for run in group['runs']:
            require(run['process']['command'][0] == outputs[run['role']],
                    'mature process invoked another executable')
    return {role: report['builds'][role]['binary_sha256'] for role in outputs}


def review(directory, snapshot, source, allocation, publication, peers=None):
    """Recompute both populations; the ordinary AMD failure cannot be hidden."""
    selected = producer(snapshot, source, allocation, peers)
    screen = strict_json((directory / 'host-screen.json').read_bytes())
    hardware = validate_screen(screen, source,
        {'id': selected['run_id'], 'run_attempt': selected['run_attempt']}, allocation)
    execution = strict_json((directory / 'execution.json').read_bytes())
    require(execution.get('source_commit') == source and execution.get('host_screen_sha256') ==
            sha((directory / 'host-screen.json').read_bytes()) and execution.get('status') == 'completed',
            'execution did not bind the immutable host screen')
    require(set(execution.get('processes', {})) == {'ordinary', 'mature'} and
            all(value.get('returncode') == 0 and not value.get('timed_out', False)
                for value in execution['processes'].values()), 'one original population did not finish naturally')
    ordinary = directory / 'ordinary'
    ordinary_report = strict_json((ordinary / 'performance.json').read_bytes())
    require(all(ordinary_report.get('hardware', {}).get(key) == hardware[key]
                for key in ('cpu_model', 'machine', 'logical_cpus')), 'ordinary population ran on another host')
    sources = strict_json((ordinary / 'source-inputs.json').read_bytes())
    builds = strict_json((ordinary / 'native-builds.json').read_bytes())
    apparatus = 'native/bench/material_renaissance.cpp'
    require(sources.get('apparatus_path') == apparatus and sources.get('apparatus_sha256') ==
            sha(publication.custody.git(publication.ROOT, 'show', source + ':' + apparatus)),
            'ordinary apparatus differs from the executed source')
    for role, reference, measured in (('control', '2e8d81dd9510657e537e52a6e9e493e9576bf89c', 'baseline'),
                                      ('candidate', source, 'candidate')):
        native = sources.get(role, {})
        expected = publication.review.committed_inputs(publication.ROOT, reference)
        build = builds.get(role, {})
        process = build.get('process', {})
        command = build.get('command', [])
        require(native.get('commit') == reference and native.get('dirty') is False and
                native.get('inputs') == expected and build.get('source') == native and
                native.get('tree') == publication.custody.git(publication.ROOT, 'rev-parse', reference + '^{tree}').decode().strip(),
                'ordinary native build belongs to another source: ' + role)
        staged = ordinary / 'sources' / role
        require(publication.compare.native_inputs(staged) == expected and
                sha((staged / apparatus).read_bytes()) == sources['apparatus_sha256'],
                'ordinary retained source snapshot or apparatus differs')
        require(process.get('returncode') == 0 and not process.get('timed_out', False) and
                process.get('log_sha256') == sha((ordinary / (role + '-build.log')).read_bytes()) and
                command == process.get('command') and command[1:4] == ['-std=c++20', '-O2', '-pthread'] and
                len(command) == 13 and Path(command[0]).name == 'g++-13' and
                [Path(item).name for item in command[6:10]] == [name + '.cpp' for name in publication.compare.CORE] and
                Path(command[10]).name == 'material_renaissance.cpp', 'ordinary compiler or complete input command changed')
        recorded_stage = Path(command[5]).parent.parent
        require(recorded_stage.is_absolute() and recorded_stage.parts[-2:] == ('sources', role) and
                command[4:6] == ['-I', str(recorded_stage / 'native/include')] and
                command[6:10] == [str(recorded_stage / 'native/src' / (name + '.cpp')) for name in publication.compare.CORE] and
                command[10:] == [str(recorded_stage / apparatus), '-o', str(recorded_stage.parent.parent / ('material-' + role))],
                'ordinary compiler command used another native snapshot or output')
        compiler_process = build.get('compiler_process', {})
        require(compiler_process.get('command') == [command[0], '--version'] and
                compiler_process.get('returncode') == 0 and not compiler_process.get('timed_out', False) and
                compiler_process.get('log_sha256') == sha((ordinary / 'compiler-version.log').read_bytes()) and
                build.get('compiler') == (ordinary / 'compiler-version.log').read_text() and
                re.fullmatch(r'[0-9a-f]{64}', build.get('compiler_binary_sha256', '')),
                'actual ordinary compiler identity differs')
        require('13.' in build['compiler'].splitlines()[0], 'ordinary compiler is not the registered GCC 13')
        require(build.get('binary_sha256') == ordinary_report.get('executables', {}).get(measured, {}).get('sha256') and
                build.get('binary_sha256') == sha((ordinary / ('material-' + role)).read_bytes()),
                'ordinary executed binary differs from its source-bound build')
    registered = publication.performance_status.evaluate(source, ordinary, 'success')
    require(registered['registered_performance_eligible'] is True,
            'registered AMD ordinary median or latency threshold remains failed')
    matched_path = directory / 'mature/report.json'
    raw_matched = strict_json(matched_path.read_bytes())
    mature_binary_identities = mature_builds(directory / 'mature', raw_matched, publication)
    matched = publication.review.review(matched_path, publication.ROOT, source)
    require(raw_matched.get('cases') == ['botanical-rested-cut-recovery-2048x1024'] and
            raw_matched.get('workers') == [1, 2, 4, 6] and raw_matched.get('abba_blocks') == 1 and
            raw_matched.get('hardware') == hardware and raw_matched.get('status') == 'passed' and
            all(group['qualified_comparison'] for group in matched['groups']),
            'mature population changes original coverage or contains an incomplete comparison')
    screen_result = publication.mature_rest_screen([matched], source)
    require(screen_result['status'] == 'passed', 'AMD mature-rest requirement remains failed')
    return {'schema': SCHEMA, 'source_commit': source, 'status': 'passed', 'allocation': allocation,
            'producer': selected, 'hardware': hardware,
            'original_adverse_cpu_model_observed': bool(re.search(r'\bEPYC\s+7763\b', hardware['cpu_model'])) and
                hardware['logical_cpus'] == 4 and len(hardware['affinity']) == 4,
            'ordinary_status': registered, 'mature_report_sha256': sha(matched_path.read_bytes()),
            'mature_binary_identities': mature_binary_identities,
            'mature_rest_screen': screen_result, 'original_contracts_changed': False,
            'physical_owner_acceptance': False}, matched


def cohort_artifact(snapshot, source, allocation, peers):
    require(not admission.snapshot_errors(snapshot) and snapshot['run']['head_sha'] == source,
            'cohort metadata differs from the full frozen source')
    gate = admission.Gate('amd-renewal-' + str(allocation),
        'Source-bound AMD ordinary and mature-rest renewal ' + str(allocation),
        ('Record actual host before native execution',), ('amd-renewal-' + str(allocation),))
    jobs = [job for job in snapshot['jobs']['jobs'] if job.get('name') == gate.job]
    require(len(jobs) == 1, 'cohort job is absent or ambiguous')
    observation = admission.observation(snapshot, gate, jobs[0], peers)
    name = f"{admission.PREFIX}amd-renewal-{allocation}-{source}-{observation['run_id']}-{observation['run_attempt']}"
    artifacts = [item for item in snapshot['artifacts']['artifacts'] if item.get('name') == name]
    require(len(artifacts) == 1, 'missing or ambiguous actual producer artifact')
    artifact = artifacts[0]
    require(artifact.get('expired') is False and artifact.get('workflow_run', {}).get('id') == observation['run_id'] and
            artifact.get('workflow_run', {}).get('head_sha') == source, 'artifact custody differs')
    return artifact, observation


def cohort(directory, source, publication, client=None):
    """Retain all four allocations, including unsupported hosts and failures."""
    snapshots = [strict_json(path.read_bytes()) for path in sorted((directory / 'metadata').glob('attempt-*.json'),
                                                                  key=lambda path: int(path.stem.split('-')[1]))]
    require(bool(snapshots), 'exact-attempt cohort snapshots absent')
    snapshot = snapshots[-1]
    peers = [job for item in snapshots for job in item['jobs']['jobs']]
    results, matched = [], []
    for allocation in range(1, 5):
        entry = {'allocation': allocation, 'status': 'invalid'}
        try:
            entry['actual_allocation_executions'] = registered_executions(snapshots, source, allocation)
            require(len(entry['actual_allocation_executions']) == 1,
                    'unregistered additional host draw; no rerun can replace an adverse or unsupported allocation')
            artifact, observation = cohort_artifact(snapshot, source, allocation, peers)
            entry['producer'] = observation
            allocation_root = directory / ('allocation-' + str(allocation))
            archive = allocation_root / 'producer.zip'
            if client is not None:
                require(not archive.exists(), 'prior producer download cannot be overwritten')
                raw = client.request('/repos/techrote/cybersand/actions/artifacts/' + str(artifact['id']) + '/zip',
                                     limit=MAX_ARCHIVE_BYTES)
                allocation_root.mkdir(parents=True, exist_ok=True)
                archive.write_bytes(raw)
            with tempfile.TemporaryDirectory(prefix='material-amd-join-') as temporary:
                extracted = Path(temporary) / 'evidence'
                entry['download'] = unpack(archive, extracted, artifact)
                screen = strict_json((extracted / 'host-screen.json').read_bytes())
                require(screen.get('source_commit') == source and screen.get('run_id') == observation['run_id'] and
                        screen.get('run_attempt') == observation['run_attempt'] and screen.get('allocation') == allocation,
                        'screen belongs to another source, producer or allocation')
                entry['hardware'] = screen.get('hardware', {})
                if screen.get('supported_host') is False:
                    model = entry['hardware'].get('cpu_model')
                    require(isinstance(model, str) and bool(model) and not model.startswith('AMD ') and
                            observation['status'] == 'passed', 'a supported or failed host cannot be relabelled unsupported')
                    entry.update(status='unsupported', reason='Actual non-AMD host; no AMD pass is claimed')
                else:
                    result, report = review(extracted, snapshot, source, allocation, publication, peers)
                    entry.update(result)
                    matched.append(report)
        except Exception as error:
            entry.update(status='failed' if entry.get('producer', {}).get('status') == 'failed' else 'invalid',
                         reason=str(error))
        results.append(entry)
    adverse = sum(row.get('original_adverse_cpu_model_observed') is True and row['status'] == 'passed' for row in results)
    bad = [row['allocation'] for row in results if row['status'] not in ('passed', 'unsupported')]
    result = {'schema': 'cybersand.material-closure-004.amd-cohort.v1', 'source_commit': source,
              'status': 'failed' if bad else ('passed' if adverse else 'incomplete'),
              'allocations': results, 'original_adverse_configurations_passed': adverse,
              'blocking_allocations': bad, 'original_contracts_changed': False,
              'scope': 'All four host allocations retained; original AMD configuration required; no selective retry or result substitution.',
              'physical_owner_acceptance': False}
    return result, matched


def prior_input_equivalence(source, publication):
    """Permit one preregistered apparatus repair, never different measured work."""
    return _registered_input_equivalence(source, publication, PRIOR_COHORT, 'prior_amd_cohort')


def additional_prior_input_equivalence(source, publication):
    """A second apparatus repair retains the entire fixed R population too."""
    return _registered_input_equivalence(source, publication, ADDITIONAL_PRIOR_COHORT,
                                         'additional_prior_amd_cohort')


def _registered_input_equivalence(source, publication, cohort_registration, registration_key):
    prior = cohort_registration['source_commit']
    require(source != prior and admission.SHA.fullmatch(source), 'corrected source must be distinct and complete')
    git = lambda *args: publication.custody.git(publication.ROOT, *args)
    git('merge-base', '--is-ancestor', prior, source)
    registration = strict_json(git('show', source + ':' + COHORT_REGISTRATION))
    require(json.dumps(registration.get(registration_key), sort_keys=True) == json.dumps(cohort_registration, sort_keys=True),
            'corrected source did not preregister the complete fixed prior cohort')
    trees = {role: git('rev-parse', ref + ':native').decode().strip()
             for role, ref in (('prior', prior), ('current', source))}
    require(trees['prior'] == trees['current'], 'complete native tree changed across the apparatus repair')
    native = {}
    for item in git('ls-tree', '-r', '-z', prior, '--', 'native').split(b'\0'):
        if not item:
            continue
        header, name = item.split(b'\t', 1)
        mode, kind, blob = header.decode().split()
        path = name.decode()
        require(kind == 'blob' and mode in ('100644', '100755'), 'native input is not an ordinary committed file')
        native[path] = {'mode': mode, 'git_blob': blob, 'sha256': sha(git('show', prior + ':' + path))}
    require(native and any(path.startswith('native/bench/') for path in native), 'native measurement tree is incomplete')
    measured = {}
    for path in MEASUREMENT_INPUTS:
        before, after = (git('show', ref + ':' + path) for ref in (prior, source))
        require(before == after, 'native measurement or execution driver changed: ' + path)
        measured[path] = sha(before)
    # The job block fixes host allocation count, labels, watchdog, screen and
    # execution commands. Other jobs may repair unrelated qualification tools.
    blocks, environments = [], []
    for ref in (prior, source):
        workflow = git('show', ref + ':' + COHORT_WORKFLOW)
        matches = re.findall(rb'^  amd-renewal:\n.*?(?=^  [A-Za-z0-9_-]+:\n|\Z)', workflow, re.M | re.S)
        require(len(matches) == 1, 'AMD execution job is absent or ambiguous')
        blocks.append(matches[0])
        environment = re.findall(rb'^env:\n.*?(?=^[^ \n]|\Z)', workflow, re.M | re.S)
        require(len(environment) == 1, 'shared workflow execution environment is absent or ambiguous')
        environments.append(environment[0])
    require(blocks[0] == blocks[1], 'registered AMD allocation or execution job changed')
    require(environments[0] == environments[1], 'shared native measurement environment changed')
    return {'status': 'passed', 'prior_source_commit': prior, 'source_commit': source,
            'native_tree': trees['prior'], 'native_file_count': len(native), 'native_inputs': native,
            'measurement_inputs_sha256': measured, 'amd_execution_job_sha256': sha(blocks[0]),
            'shared_workflow_environment_sha256': sha(environments[0]),
            'registration': cohort_registration,
            'scope': 'Exact committed native tree (including benchmarks and fixture dependencies), execution drivers and AMD job; no timing result is relabelled as the corrected source.'}


def _prior_metadata(directory, client=None, *, prior=None):
    """Retain the latest observed attempt history of the single fixed prior run."""
    prior = PRIOR_COHORT if prior is None else prior
    require(prior == PRIOR_COHORT or prior == ADDITIONAL_PRIOR_COHORT,
            'only the two fixed prior populations may be replayed')
    endpoint = '/repos/techrote/cybersand/actions/runs/' + str(prior['run_id'])
    if client is not None:
        require(not directory.exists(), 'prior cohort evidence cannot be overwritten')
        directory.mkdir(parents=True)
        live = client.json(endpoint)
        (directory / 'live-run-before.json').write_text(json.dumps(live, indent=2) + '\n')
    else:
        live = strict_json((directory / 'live-run-before.json').read_bytes())
    require(live.get('id') == prior['run_id'] and live.get('head_sha') == prior['source_commit'] and
            admission.positive_int(live.get('run_attempt')), 'fixed prior run identity or attempt is invalid')
    if client is not None:
        collect.collect(client, prior['run_id'], live['run_attempt'],
                        prior['source_commit'], directory / 'metadata')
    snapshots = [strict_json(path.read_bytes()) for path in sorted((directory / 'metadata').glob('attempt-*.json'),
                                                                  key=lambda path: int(path.stem.split('-')[1]))]
    require(len(snapshots) == live['run_attempt'] and
            [item['run']['run_attempt'] for item in snapshots] == list(range(1, live['run_attempt'] + 1)) and
            all(item['run']['id'] == prior['run_id'] and item['run']['head_sha'] == prior['source_commit']
                for item in snapshots), 'complete fixed prior attempt history is absent or ambiguous')
    return live


def _replay_prior(prior_root, source, publication, client, registration, input_verifier):
    prior = {'source_commit': registration['source_commit'], 'status': 'invalid', 'allocations': []}
    equality = {'status': 'invalid'}
    try:
        equality = input_verifier(source, publication)
        live = _prior_metadata(prior_root, client, prior=registration)
        prior, _ = cohort(prior_root, registration['source_commit'], publication, client)
        if client is not None:
            after = client.json('/repos/techrote/cybersand/actions/runs/' + str(registration['run_id']))
            (prior_root / 'live-run-after.json').write_text(json.dumps(after, indent=2) + '\n')
        else:
            after = strict_json((prior_root / 'live-run-after.json').read_bytes())
        require(all(after.get(key) == live.get(key) for key in ('id', 'head_sha', 'run_attempt')),
                'prior run attempt changed while original evidence was replayed')
        require([row.get('allocation') for row in prior['allocations']] == [1, 2, 3, 4],
                'prior decision omitted or duplicated a fixed allocation')
        require(prior.get('source_commit') == registration['source_commit'] and
                prior.get('status') in ('passed', 'incomplete') and not prior.get('blocking_allocations') and
                prior.get('original_contracts_changed') is False,
                'prior cohort decision is adverse or belongs to another source')
        require(all(row.get('status') in ('passed', 'unsupported') for row in prior['allocations']),
                'a supported prior allocation is failed, invalid or incomplete')
        prior_eligible = True
    except Exception as error:
        prior_eligible = False
        prior['joint_refusal'] = str(error)
    return prior, equality, prior_eligible


def joint_cohort(directory, source, publication, client=None):
    """Keep R's Q-only replay; every later repair must also retain fixed R.

Only the current source's mature reports are returned to runtime admission.
The complete prior decisions keep their actual sources and unsupported hosts.
An apparatus correction never starts a favourable replacement population.
"""
    current, matched = cohort(directory, source, publication, client)
    prior, equality, prior_eligible = _replay_prior(directory / 'prior-cohort', source, publication,
        client, PRIOR_COHORT, prior_input_equivalence)
    passed = current['status'] == 'passed' and prior_eligible
    result = {'schema': 'cybersand.material-closure-004.amd-joint-cohort.v1', 'source_commit': source,
              'status': 'passed' if passed else ('incomplete' if prior_eligible and current['status'] == 'incomplete' else 'failed'),
              'current_cohort': current, 'prior_cohort': prior, 'input_equivalence': equality,
              'prior_registration': PRIOR_COHORT, 'prior_all_supported_outcomes_passed': prior_eligible,
              'original_adverse_configurations_passed': current['original_adverse_configurations_passed'],
              'blocking_allocations': {'current': current['blocking_allocations'],
                                      'prior': prior.get('blocking_allocations', [])},
              'original_contracts_changed': False, 'physical_owner_acceptance': False,
              'scope': 'Two separately registered fixed four-allocation cohorts; every supported prior outcome must pass, current source independently requires the original AMD configuration, and no source or run may redraw an allocation.'}
    # R's exact frozen receipt remains replayable with its original shape. Any
    # other successor must prove ancestry/input equality to R and preregister
    # its complete four-slot population; omission cannot restore Q-only mode.
    if source != ADDITIONAL_PRIOR_COHORT['source_commit']:
        additional, additional_equality, additional_eligible = _replay_prior(
            directory / 'additional-prior-cohort', source, publication, client,
            ADDITIONAL_PRIOR_COHORT, additional_prior_input_equivalence)
        all_prior_eligible = prior_eligible and additional_eligible
        result.update(
            status='passed' if current['status'] == 'passed' and all_prior_eligible else
                   ('incomplete' if all_prior_eligible and current['status'] == 'incomplete' else 'failed'),
            additional_prior_cohort=additional, additional_input_equivalence=additional_equality,
            additional_prior_registration=ADDITIONAL_PRIOR_COHORT,
            additional_prior_all_supported_outcomes_passed=additional_eligible,
            all_retained_prior_supported_outcomes_passed=all_prior_eligible,
            scope='Three separately registered fixed four-allocation cohorts; every supported Q and R outcome must pass, current source independently requires the original AMD configuration, and no source or run may redraw an allocation.')
        result['blocking_allocations']['additional_prior'] = additional.get('blocking_allocations', [])
    return result, matched


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-sha', required=True)
    parser.add_argument('--run-id', required=True, type=int)
    parser.add_argument('--attempt', required=True, type=int)
    parser.add_argument('--allocation', type=int, choices=range(1, 5))
    parser.add_argument('--cohort', action='store_true')
    parser.add_argument('--include-prior-cohort', action='store_true')
    parser.add_argument('--output', required=True, type=Path)
    args = parser.parse_args()
    require(not args.include_prior_cohort or args.cohort, 'prior cohort join requires the complete current cohort')
    require(not args.output.exists(), 'output must be fresh')
    client = GitHub(os.environ['GITHUB_TOKEN'], timeout=900)
    snapshots = collect.collect(client, args.run_id, args.attempt, args.source_sha, args.output / 'metadata')
    if args.cohort:
        require(args.allocation is None, 'cohort cannot select one favourable allocation')
        import publication
        result, _ = (joint_cohort if args.include_prior_cohort else cohort)(args.output, args.source_sha, publication, client)
        (args.output / 'cohort.json').write_text(json.dumps(result, indent=2) + '\n')
        print(json.dumps({key: result[key] for key in ('source_commit', 'status', 'original_adverse_configurations_passed', 'blocking_allocations')}))
        if result['status'] != 'passed':
            raise SystemExit(1)
        return
    require(args.allocation is not None, 'allocation or complete cohort required')
    snapshot = snapshots[-1]
    selected = producer(snapshot, args.source_sha, args.allocation)
    artifact = selected['artifacts'][0]
    raw = client.request('/repos/techrote/cybersand/actions/artifacts/' + str(artifact['id']) + '/zip', limit=MAX_ARCHIVE_BYTES)
    archive = args.output / 'producer.zip'
    archive.write_bytes(raw)
    custody = unpack(archive, args.output / 'evidence', artifact)
    import publication
    result, _ = review(args.output / 'evidence', snapshot, args.source_sha, args.allocation, publication)
    result['download'] = custody
    (args.output / 'join.json').write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps({key: result[key] for key in ('schema', 'source_commit', 'status', 'allocation')}))


if __name__ == '__main__':
    main()
