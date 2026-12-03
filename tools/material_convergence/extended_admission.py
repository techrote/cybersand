#!/usr/bin/env python3
"""Explicit largest-forest composite; all original failed/censored records survive.

Only the predecessor observation is extended. Every original and supplementary
candidate retains its 600-native-second feasibility requirement. Other gates,
including the unapproved maturity replacement, remain independently mandatory.
"""
from __future__ import annotations
import argparse
import copy
import csv
import functools
import hashlib
import json
import os
from pathlib import Path
import re
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'tools/ci'))
from performance_history import GitHub, strict_json
import admission
import collect
import renewal

CASE = 'botanical-forest-8192x1024'
IDENTITY = 'matched-' + CASE
WORKFLOW = '.github/workflows/material-performance-closure-004.yml'
REGISTRATION = '.github/megaflora-performance-001-run.json'
PRIOR_COHORT = {
    'source_commit': '4c0d9ef37e4f3581e23f52cfd9abf458a3ad31aa',
    'run_id': 47206857481, 'workers': [1, 2, 4, 6], 'extended_workers': [1, 2],
    'policy': 'retain-all-candidate-outcomes',
}
ADDITIONAL_PRIOR_COHORT = {
    'source_commit': '3e9a3928802c29be9bbebff4b7866762908ffebb',
    'run_id': 47217431855, 'workers': [1, 2, 4, 6], 'extended_workers': [1, 2],
    'policy': 'retain-all-candidate-outcomes',
}
MEASUREMENT_INPUTS = tuple('tools/megaflora_performance/' + name for name in (
    'compare.py', 'timing.py', 'atlas.py', 'review.py', 'delivery_contract.py',
    'extended_controls.py', 'extended_controls_review.py', 'extended_window.py',
    'recovery_protocols.py', 'recovery_protocols_review.py', 'maturity_witness.py', 'science_review.py'))
JOBS = {
    'original': ('Matched ABBA ' + CASE,
                 'Compare complete unchanged workloads on the same host',
                 'Retain all original measurements including incomplete windows',
                 admission.PREFIX + IDENTITY),
    **{'extended-' + str(w): (
        'Separately registered extended largest-forest control ' + str(w) + ' workers',
        'Execute unchanged low-worker workloads with separate extended allowance',
        'Retain original censoring identity and complete supplementary execution',
        'material-closure-004-extended-' + str(w)) for w in (1, 2)},
}


def require(condition, message):
    if not condition:
        raise ValueError('largest-forest composite: ' + message)


class FeasibilityError(ValueError):
    """An observed candidate budget failure, distinct from invalid apparatus."""


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def write(path, value):
    path.write_bytes((json.dumps(value, indent=2, sort_keys=True) + '\n').encode())


def prior_populations(source):
    """Q and R remain standalone-replayable; a later repair must retain both."""
    if source == PRIOR_COHORT['source_commit']:
        return []
    rows = [('prior', PRIOR_COHORT)]
    if source != ADDITIONAL_PRIOR_COHORT['source_commit']:
        rows.append(('additional_prior', ADDITIONAL_PRIOR_COHORT))
    return rows


def _source_equivalence(source, publication, cohort, registration_key):
    """An explicitly registered repair with every measured input fixed."""
    prior = cohort['source_commit']
    git = lambda *args: publication.custody.git(publication.ROOT, *args)
    require(source != prior and admission.SHA.fullmatch(source), 'successor source must be complete and distinct')
    git('merge-base', '--is-ancestor', prior, source)
    registration = strict_json(git('show', source + ':' + REGISTRATION))
    require(json.dumps(registration.get(registration_key), sort_keys=True) == json.dumps(cohort, sort_keys=True),
            'complete fixed prior forest cohort was not registered in the successor: ' + registration_key)
    before, after = (git('rev-parse', ref + ':native').decode().strip() for ref in (prior, source))
    require(before == after, 'complete native/benchmark tree changed across source repair')
    measured = {}
    for path in MEASUREMENT_INPUTS:
        left, right = (git('show', ref + ':' + path) for ref in (prior, source))
        require(left == right, 'measurement or raw-reader input changed: ' + path)
        measured[path] = sha(left)
    jobs, environments = {}, []
    for ref in (prior, source):
        workflow = git('show', ref + ':' + WORKFLOW)
        environment = re.findall(rb'^env:\n.*?(?=^[^ \n]|\Z)', workflow, re.M | re.S)
        require(len(environment) == 1, 'shared native execution environment absent or ambiguous')
        environments.append(environment[0])
        for key in ('matched-timing', 'extended-controls'):
            blocks = re.findall(rb'^  ' + key.encode() + rb':\n.*?(?=^  [A-Za-z0-9_-]+:\n|\Z)', workflow, re.M | re.S)
            require(len(blocks) == 1, 'registered execution job absent or ambiguous: ' + key)
            jobs.setdefault(key, []).append(blocks[0])
    require(environments[0] == environments[1], 'shared native execution environment changed')
    require(all(blocks[0] == blocks[1] for blocks in jobs.values()), 'original or extended execution job changed')
    return {'status': 'passed', 'prior_source_commit': prior, 'source_commit': source,
            'native_tree': before, 'measurement_inputs_sha256': measured,
            'execution_job_sha256': {key: sha(blocks[0]) for key, blocks in jobs.items()},
            'shared_workflow_environment_sha256': sha(environments[0]), 'registration': cohort,
            'scope': 'Exact complete native tree, measurement/readers, job allocations and environment; each prior source retains its actual identity.'}


def source_equivalence(source, publication):
    """The fixed Q source bridge, retained for existing Q/R evidence readers."""
    result = _source_equivalence(source, publication, PRIOR_COHORT, 'prior_forest_cohort')
    result['scope'] = 'Exact complete native tree, measurement/readers, job allocations and environment; Q is not relabelled as R.'
    return result


def additional_source_equivalence(source, publication):
    """A subsequent apparatus repair cannot omit the independently executed R."""
    return _source_equivalence(source, publication, ADDITIONAL_PRIOR_COHORT,
                               'additional_prior_forest_cohort')


def snapshots(directory, source):
    paths = sorted((directory / 'metadata').glob('attempt-*.json'), key=lambda p: int(p.stem.split('-')[1]))
    values = [strict_json(path.read_bytes()) for path in paths]
    require(values and [v['run']['run_attempt'] for v in values] == list(range(1, len(values) + 1)),
            'all exact-attempt snapshots must be retained')
    run_id = values[0]['run']['id']
    require(all(not admission.snapshot_errors(v) and v['run']['head_sha'] == source and
                v['run']['id'] == run_id and v['run'].get('path') == WORKFLOW for v in values),
            'producer run/source/workflow or complete inventory differs')
    return values


def producer(values, source, key):
    """Authenticate failed original metadata without requiring its job to pass."""
    name, execution, upload, prefix = JOBS[key]
    peers = [job for value in values for job in value['jobs']['jobs']]
    executions = {}
    for value in values:
        jobs = [job for job in value['jobs']['jobs'] if job.get('name') == name]
        require(len(jobs) == 1, 'registered producer absent or ambiguous: ' + key)
        job = jobs[0]
        require(job.get('head_sha') == source and job.get('run_id') == value['run']['id'] and
                job.get('run_attempt') == value['run']['run_attempt'], 'producer source/attempt differs')
        clock = admission.execution_key(job)
        require(clock[0] == 'execution', 'producer completion clocks are absent')
        executions.setdefault(clock, (value, job))
    require(len(executions) == 1, 'additional host execution cannot replace a prior result: ' + key)
    value, job = next(iter(executions.values()))
    gate = admission.Gate(IDENTITY if key == 'original' else key, name, (execution,),
                          (IDENTITY,) if key == 'original' else ())
    observation = admission.observation(value, gate, job, peers)
    # Extended artifacts have another namespace; their actual step and artifact
    # are joined below rather than trusting this legacy observation's artifact list.
    require(job.get('status') == 'completed' and job.get('conclusion') in ('success', 'failure'),
            'producer did not finish naturally: ' + key)
    expected_execution = ('success', 'failure')
    for step_name, permitted in ((execution, expected_execution), (upload, ('success',))):
        steps = [step for step in job.get('steps', []) if step.get('name') == step_name]
        require(len(steps) == 1 and steps[0].get('status') == 'completed' and steps[0].get('conclusion') in permitted,
                'required original execution/upload step incomplete: ' + step_name)
    require(all(step.get('status') == 'completed' and step.get('conclusion') == 'success'
                for step in job.get('steps', []) if step.get('name') != execution),
            'a non-native producer step failed or did not complete')
    require(next(step for step in job['steps'] if step['name'] == execution)['conclusion'] == job['conclusion'],
            'job conclusion does not belong solely to the native execution step')
    name = f"{prefix}-{source}-{job['run_id']}-{job['run_attempt']}"
    artifacts = [a for a in values[-1]['artifacts']['artifacts'] if a.get('name') == name]
    require(len(artifacts) == 1, 'exact original producer artifact absent or ambiguous: ' + name)
    artifact = artifacts[0]
    require(artifact.get('expired') is False and admission.positive_int(artifact.get('size_in_bytes')) and
            re.fullmatch(r'sha256:[0-9a-f]{64}', artifact.get('digest', '')) and
            artifact.get('workflow_run', {}).get('id') == job['run_id'] and
            artifact.get('workflow_run', {}).get('head_sha') == source, 'artifact source/run/digest differs')
    return {'observation': observation, 'artifact': artifact,
            'job': {k: job.get(k) for k in ('id', 'name', 'run_id', 'run_attempt', 'head_sha', 'started_at',
                                           'completed_at', 'status', 'conclusion', 'runner_name', 'labels')}}


def original_builds(directory, report, publication):
    """Retain the original receipt contract; unavailable binary bytes stay absent."""
    compare = publication.compare
    flags = compare.compiler_flags(False, False, [])
    outputs = {}
    for role in ('control', 'candidate'):
        build = report['builds'][role]
        require(build['flags'] == flags and '13.3.0' in build['compiler'], 'original pinned compiler configuration differs')
        require(strict_json((directory / 'build' / role / 'build.json').read_bytes()) == build,
                'original build receipt differs from the report')
        link = build['processes'][-1]['command']
        require(link[-2] == '-o' and Path(link[0]).name == 'g++-13', 'original linker/compiler identity differs')
        output = Path(link[-1])
        require(output.is_absolute() and output.name == 'megaflora-scale' and output.parent.parts[-2:] == ('build', role),
                'original output identity differs')
        expected_link = [link[0], *flags, 'native/bench/megaflora_scale.cpp',
                         *[str(output.parent / (name + '.o')) for name in compare.CORE], '-o', str(output)]
        require(link == expected_link, 'original linker omitted or substituted native objects')
        require(re.fullmatch(r'[0-9a-f]{64}', build.get('binary_sha256', '')), 'original recorded binary identity absent')
        for name, process in zip((*compare.CORE, 'link'), build['processes']):
            log = directory / 'build' / role / (name + '.log')
            require(publication.delivery_contract.successful(process) and process['timeout_seconds'] == 1800 and
                    sha(log.read_bytes()) == process['log_sha256'], 'original compile/link process/log differs')
            if name != 'link':
                expected = [link[0], *flags, '-c', 'native/src/' + name + '.cpp', '-o', str(output.parent / (name + '.o'))]
                require(process['command'] == expected, 'original compile command differs')
        outputs[role] = str(output)
    return outputs


def rows(directory, publication, workers):
    reader = csv.DictReader(publication.timing.text(directory / 'ticks.csv').splitlines())
    fields = reader.fieldnames
    require(fields and len(fields) == len(set(fields)), 'native work header missing or duplicated')
    require({'tick', 'native_ns', 'observed_workers'}.issubset(fields), 'native work fields absent')
    result = list(reader)
    require(result and all(set(row) == set(fields) and all(isinstance(v, str) and v.isascii() and v.isdecimal()
                for v in row.values()) for row in result), 'native work ledger malformed')
    require([int(row['tick']) for row in result] == list(range(1, len(result) + 1)) and
            all(0 <= int(row['observed_workers']) <= workers for row in result), 'native ticks or worker bounds differ')
    return result


def semantic(rows_):
    return [{key: value for key, value in row.items() if key not in ('native_ns', 'observed_workers')} for row in rows_]


def native_outcome(run, ledger, workers, source, original=True):
    result, process = run['result'], run['process']
    summary = result.get('summary', {})
    require(summary.get('case') == CASE and summary.get('source_label') == source and
            summary.get('width') == 8192 and summary.get('height') == 1024 and
            summary.get('planned_ticks') == 32768 and summary.get('completed_ticks') == len(ledger) and
            summary.get('configured_workers') == workers and summary.get('native_budget_seconds') == (600 if original else 3600),
            'native workload/source/extent/window differs')
    require(not process.get('timed_out', False) and process['timeout_seconds'] == (1800 if original else 4200),
            'orchestration timeout cannot be predecessor native censoring')
    durations = [int(row['native_ns']) for row in ledger]
    total = sum(durations)
    completed = result.get('complete') is True and summary.get('completed_window') is True and len(ledger) == 32768
    if completed:
        require(process.get('returncode') == 0, 'completed native window did not exit successfully')
        if total > (600 if original or run['role'] == 'candidate' else 3600) * 10**9:
            raise FeasibilityError('candidate or complete original observation exceeds its unchanged native budget')
        return {'status': 'passed', 'completed_ticks': len(ledger), 'native_nanoseconds': total,
                'native_seconds': total / 1e9,
                'candidate_600_second_feasibility': run['role'] != 'candidate' or total <= 600 * 10**9}
    if (original and run['role'] == 'candidate' and summary.get('completed_window') is False and
            process.get('returncode') == 2 and 0 < len(ledger) < 32768 and
            sum(durations[:-1]) < 600 * 10**9 <= total):
        raise FeasibilityError('original candidate reached its unchanged 600-second budget before completion')
    require(original and run['role'] == 'control' and workers in (1, 2) and
            summary.get('completed_window') is False and process.get('returncode') == 2 and
            0 < len(ledger) < 32768 and sum(durations[:-1]) < 600 * 10**9 <= total,
            'original failure is not solely the unchanged predecessor native-budget censoring')
    return {'status': 'censored', 'completed_ticks': len(ledger), 'observed_native_nanoseconds': total,
            'completed_runtime_seconds': None,
            'reason': 'Natural native-budget refusal at the first 600-second boundary; no completed runtime is imputed.'}


def compact_group(group):
    return {key: copy.deepcopy(value) for key, value in group.items() if key != 'runs'}


def portable_original_review(reduced):
    """Normalize only extraction paths in a copy; retain all original groups."""
    result = copy.deepcopy(reduced)
    result['input'] = 'original/report.json'
    for group in result['groups']:
        for run in group['runs']:
            run['result']['directory'] = f"original/runs/{CASE}-w{group['workers']}/{run['sequence']}-{run['role']}/{CASE}"
    result['review_extraction_paths_normalized'] = True
    return result


def hardware(report):
    value = report.get('hardware', {})
    model, affinity = value.get('cpu_model'), value.get('affinity')
    require(isinstance(model, str) and model.strip().lower() not in ('', 'unknown', 'unavailable', 'none') and
            value.get('machine') == 'x86_64' and str(value.get('platform', '')).startswith('Linux-') and
            type(value.get('logical_cpus')) is int and value['logical_cpus'] > 0 and
            isinstance(affinity, list) and affinity and len(affinity) == len(set(affinity)) and
            all(type(cpu) is int and cpu >= 0 for cpu in affinity), 'actual Linux host identity is absent or invalid')
    return value


@functools.lru_cache(maxsize=2)
def extended_reader(publication):
    """Bind the actual retained readers despite their colliding module names."""
    aliases = {'compare': publication.compare, 'timing': publication.timing,
               'delivery_contract': publication.delivery_contract, 'review': publication.review}
    for name in ('maturity_witness', 'science_review', 'recovery_protocols',
                 'recovery_protocols_review', 'extended_window', 'extended_controls', 'extended_controls_review'):
        module = publication.private_module('forest_' + name, 'tools/megaflora_performance/' + name + '.py', aliases)
        aliases[name] = module
    return aliases['extended_controls_review']


def validate(original_path, extended_paths, source, publication):
    """Raw replay only. Both original and supplementary input populations count."""
    extended_review = extended_reader(publication)
    require(set(extended_paths) == {1, 2}, 'both one/two-worker extended populations are required')
    original = strict_json(original_path.read_bytes())
    hardware(original)
    require(original.get('cases') == [CASE] and original.get('workers') == [1, 2, 4, 6] and
            original.get('abba_blocks') == 1 and original.get('native_budget_seconds') == 600,
            'original registered case, eight candidates, worker population or allowance changed')
    reduced = publication.review.review(original_path, publication.ROOT, source)
    outputs = original_builds(original_path.parent, original, publication)
    observed, reference, originals = [], {}, {}
    for group in reduced['groups']:
        workers = group['workers']
        if workers in (4, 6):
            require(group['qualified_comparison'], 'original four/six-worker ABBA is incomplete')
        for run in group['runs']:
            require(run['process']['command'][0] == outputs[run['role']], 'original process invoked another executable')
            directory = original_path.parent / 'runs' / f'{CASE}-w{workers}' / f"{run['sequence']}-{run['role']}" / CASE
            ledger = rows(directory, publication, workers)
            outcome = native_outcome(run, ledger, workers, original['source_inputs'][run['role']]['commit'])
            observed.append({'workers': workers, 'role': run['role'], 'sequence': run['sequence'], **outcome})
            originals[workers, run['sequence']] = (ledger, run['result'])
            if run['role'] == 'candidate':
                reference.setdefault(workers, (ledger, run['result']))
        for run in group['runs']:
            ledger, _ = originals[workers, run['sequence']]
            require(semantic(ledger) == semantic(reference[workers][0][:len(ledger)]),
                    'censored original prefix or complete work differs from its same-worker candidate')
    require(sum(r['role'] == 'candidate' for r in observed) == 8, 'original eight candidate observations not complete')
    groups = {g['workers']: dict(compact_group(g), hardware=original['hardware'], evidence='original')
              for g in reduced['groups'] if g['workers'] in (4, 6)}
    mature_reports = [{'source_inputs': copy.deepcopy(original['source_inputs']),
                       'hardware': original['hardware'], 'report_sha256': sha(original_path.read_bytes()),
                       'groups': [compact_group(g) for g in reduced['groups'] if g['workers'] in (4, 6)],
                       'scope': 'Restricted complete four/six-worker view; full original failed/censored review is separately retained.'}]
    extended_results = []
    for workers in (1, 2):
        path = extended_paths[workers]
        report = strict_json(path.read_bytes())
        hardware(report)
        require(report.get('candidate') == source and report.get('apparatus_ref') == source and
                report.get('registration', {}).get('workers') == [workers] and
                report.get('registration', {}).get('blocks') == 1, 'extended source/observer/population differs')
        result = extended_review.inspect(path, publication.ROOT, source)
        require(result['all_extended_groups_complete'] is True, 'extended population incomplete')
        if result['candidate_absolute_600_second_feasibility'] is not True:
            raise FeasibilityError('extended candidate exceeds the unchanged 600-second requirement')
        for role in ('control', 'candidate'):
            require(all(report['builds'][role][key] == original['builds'][role][key]
                        for key in ('compiler', 'flags', 'sanitizers', 'static_msvc_runtime')),
                    'original and extended compiler configuration differs')
        group = report['groups'][0]
        for run in group['runs']:
            directory = path.parent / run['directory']
            ledger = rows(directory, publication, workers)
            native_outcome(run, ledger, workers, report['source_inputs'][run['role']]['commit'], original=False)
            require(semantic(ledger) == semantic(reference[workers][0]), 'extended complete work differs from original candidate')
            require(all(run['result'][key] == reference[workers][1][key]
                        for key in ('recipe_sha256', 'semantic_census', 'events')),
                    'extended unchanged workload/censuses differ from original candidate')
        selected = result['groups'][0]
        require(selected['complete_semantic_work_equal'] is True, 'extended complete native work is not exact')
        groups[workers] = dict(compact_group(selected['comparison']), case=CASE, workers=workers,
                               hardware=report['hardware'], evidence='extended', complete_semantic_work_equal=True)
        mature_reports.append({'source_inputs': copy.deepcopy(report['source_inputs']),
                               'hardware': report['hardware'], 'report_sha256': sha(path.read_bytes()),
                               'groups': [copy.deepcopy(groups[workers])],
                               'scope': 'Complete same-host extended ABBA at its actual source; candidate allowance stays 600 seconds.'})
        extended_results.append({'workers': workers, 'report_sha256': sha(path.read_bytes()),
                                 'summary_status': result['status'],
                                 'original_owner_adjudication_required': result['owner_adjudication_required'],
                                 'candidate_absolute_600_second_feasibility': True,
                                 'runs': selected['runs'], 'hardware': report['hardware'],
                                 'actual_binary_source_bytes_rehashed': True})
    return {'status': 'passed', 'source_commit': source, 'original_report_sha256': sha(original_path.read_bytes()),
            'original_report_status': original['status'], 'original_observations': observed,
            'original_censored_controls': [r for r in observed if r['status'] == 'censored'],
            'original_candidate_observations_passed': 8, 'extended': extended_results,
            'original_review': portable_original_review(reduced), 'mature_reports': mature_reports,
            'groups': [groups[w] for w in (1, 2, 4, 6)], 'original_timing_binary_bytes_retained': False,
            'original_build_receipts_logs_invocations_verified': True,
            'original_requirement_outcome_rewritten': False, 'candidate_budget_seconds': 600,
            'cross_host_ratio_computed': False, 'full_literal_equality_from_timing_claimed': False,
            'owner_scientific_adjudication_required': False,
            'scope': 'User-authorized extended predecessor observation only; original timeouts remain censored and all candidate observations count.'}


def cohort(directory, source, publication, client=None):
    values = snapshots(directory, source)
    selected = {key: producer(values, source, key) for key in JOBS}
    result = {'status': 'invalid', 'source_commit': source,
              'original_artifact': selected['original']['artifact'],
              'original_observation': selected['original']['observation'], 'producers': selected}
    try:
        with tempfile.TemporaryDirectory(prefix='material-forest-composite-') as temp:
            base = Path(temp)
            for key, item in selected.items():
                archive = directory / (key + '.zip')
                if client is not None:
                    require(not archive.exists(), 'original downloaded evidence cannot be overwritten')
                    raw = client.request('/repos/techrote/cybersand/actions/artifacts/' + str(item['artifact']['id']) + '/zip',
                                         limit=renewal.MAX_ARCHIVE_BYTES)
                    archive.write_bytes(raw)
                item['download'] = renewal.unpack(archive, base / key, item['artifact'])
            reviewed = validate(base / 'original/report.json',
                {w: base / ('extended-' + str(w)) / 'report.json' for w in (1, 2)}, source, publication)
            expected_job = 'success' if reviewed['original_report_status'] == 'passed' else 'failure'
            require(selected['original']['job']['conclusion'] == expected_job,
                    'original raw result and native job conclusion differ')
            require(all(selected['extended-' + str(w)]['job']['conclusion'] == 'success' for w in (1, 2)),
                    'complete extended population differs from job conclusion')
            result.update(reviewed)
    except FeasibilityError as error:
        result.update(status='failed', reason=str(error))
    except Exception as error:
        result.update(status='invalid', reason=str(error))
    return result


def capture(directory, source, run_id, attempt, client):
    require(not directory.exists(), 'prior evidence directory cannot be overwritten')
    directory.mkdir(parents=True)
    endpoint = '/repos/techrote/cybersand/actions/runs/' + str(run_id)
    before = client.json(endpoint)
    require(before.get('id') == run_id and before.get('head_sha') == source and before.get('run_attempt') == attempt,
            'live run differs from requested source or exact attempt')
    write(directory / 'live-run-before.json', before)
    collect.collect(client, run_id, attempt, source, directory / 'metadata')


def stable_run(directory, source, client=None):
    before = strict_json((directory / 'live-run-before.json').read_bytes())
    if client is not None:
        after = client.json('/repos/techrote/cybersand/actions/runs/' + str(before['id']))
        write(directory / 'live-run-after.json', after)
    after = strict_json((directory / 'live-run-after.json').read_bytes())
    values = snapshots(directory, source)
    require(before.get('head_sha') == after.get('head_sha') == source and
            before.get('id') == after.get('id') == values[-1]['run']['id'] and
            before.get('run_attempt') == after.get('run_attempt') == len(values),
            'producer source or attempt changed during evidence collection')
    return values


def replay(directory, source, publication):
    """Offline verification from authenticated archived bytes; never summary-only."""
    request = strict_json((directory / 'request.json').read_bytes())
    require(request.get('source_commit') == source and request.get('schema') == 'cybersand.material-closure-004.forest-join-request.v1',
            'composite requested source differs')
    result = {'schema': 'cybersand.material-closure-004.extended-admission.v1', 'source_commit': source,
              'original_requirement_identity': IDENTITY, 'status': 'invalid',
              'physical_owner_acceptance': False, 'original_gate_outcomes_retained': True}
    priors = prior_populations(source)
    populations = [('current', source)] + [(key, cohort['source_commit']) for key, cohort in priors]
    equivalence_keys = []
    for key, _ in priors:
        field = 'input_equivalence' if key == 'prior' else 'additional_input_equivalence'
        equivalence_keys.append(field)
        try:
            result[field] = (source_equivalence if key == 'prior' else additional_source_equivalence)(source, publication)
        except Exception as error:
            result[field] = {'status': 'invalid', 'reason': str(error)}
    expected_runs = {'current': request['run_id'], **{key: cohort['run_id'] for key, cohort in priors}}
    for key, executed in populations:
        try:
            values = stable_run(directory / key, executed)
            require(values[-1]['run']['id'] == expected_runs[key], 'registered current/prior run substituted')
            if key == 'current':
                require(len(values) == request['run_attempt'], 'current requested attempt differs')
            result[key] = cohort(directory / key, executed, publication)
        except Exception as error:
            result[key] = {'status': 'invalid', 'source_commit': executed, 'reason': str(error)}
    if source == PRIOR_COHORT['source_commit']:
        require(request['run_id'] == PRIOR_COHORT['run_id'], 'Q may only use its fixed original cohort')
        result['prior'] = {'status': 'same-registered-execution', **PRIOR_COHORT}
    statuses = [result[key]['status'] for key, _ in populations]
    statuses.extend(result[field]['status'] for field in equivalence_keys)
    result['status'] = 'passed' if all(s == 'passed' for s in statuses) else ('failed' if 'failed' in statuses else 'invalid')
    # The original raw reader counts observed worker populations with integer
    # map keys. Admission persists JSON and compares a fresh replay with that
    # persisted register, so the return value must already have JSON key types.
    # This preserves the complete serialized evidence rather than dropping the
    # work distributions or weakening the register equality requirement.
    return strict_json(json.dumps(result, sort_keys=True, allow_nan=False))


def join(directory, source, publication, client=None, *, run_id=None, run_attempt=None):
    """Collect fresh current evidence plus every applicable fixed prior cohort."""
    require(admission.SHA.fullmatch(source), 'full current source required')
    run_id = int(os.environ['GITHUB_RUN_ID']) if run_id is None else run_id
    run_attempt = int(os.environ['GITHUB_RUN_ATTEMPT']) if run_attempt is None else run_attempt
    require(admission.positive_int(run_id) and admission.positive_int(run_attempt), 'positive current run/attempt required')
    client = client or GitHub(os.environ['GITHUB_TOKEN'])
    require(not directory.exists(), 'join output must be new')
    directory.mkdir(parents=True)
    write(directory / 'request.json', {'schema': 'cybersand.material-closure-004.forest-join-request.v1',
                                      'source_commit': source, 'run_id': run_id, 'run_attempt': run_attempt})
    populations = [('current', source, run_id, run_attempt)]
    for key, fixed in prior_populations(source):
        prior = client.json('/repos/techrote/cybersand/actions/runs/' + str(fixed['run_id']))
        populations.append((key, fixed['source_commit'], fixed['run_id'], prior['run_attempt']))
    for key, executed, number, attempt in populations:
        try:
            capture(directory / key, executed, number, attempt, client)
            cohort(directory / key, executed, publication, client)
            stable_run(directory / key, executed, client)
        except Exception as error:
            (directory / key).mkdir(exist_ok=True)
            write(directory / key / 'collection-error.json', {'status': 'invalid', 'reason': str(error)})
    result = replay(directory, source, publication)
    write(directory / 'composite.json', result)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source-sha', required=True)
    parser.add_argument('--run-id', type=int)
    parser.add_argument('--attempt', type=int)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--replay', action='store_true')
    args = parser.parse_args()
    import publication
    result = replay(args.output, args.source_sha, publication) if args.replay else join(
        args.output, args.source_sha, publication, run_id=args.run_id, run_attempt=args.attempt)
    print(json.dumps({key: result.get(key) for key in ('source_commit', 'status', 'reason')}))
    raise SystemExit(0 if result['status'] == 'passed' else 1)


if __name__ == '__main__':
    main()
