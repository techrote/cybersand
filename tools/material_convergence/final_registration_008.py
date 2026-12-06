#!/usr/bin/env python3
"""Freeze the complete final Draft evidence population without granting admission.

request_template() prepares hashes before the final request is committed. It
does not trigger CI. Actual admission still requires assemble_admission_008.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess

import assemble_admission_008 as assembly

ROOT = Path(__file__).resolve().parents[2]
REPOSITORY = 'techrote/cybersand'
BRANCH = 'refs/heads/integration/megaflora-definitive-completion-008'
WORKFLOW = '.github/workflows/megaflora-008-final-admission.yml'
REQUEST = '.github/megaflora-008-final-admission.json'
GUARD_TREES = ('tools/material_convergence', 'tools/ci', 'tools/docs',
               'tools/megaflora_performance', '.github/qualification')
HISTORICAL = 'docs/audits/material-renaissance-admission-closure-003/historical-admission-register.json'
DECLARATIONS = {'schema': 'cybersand.megaflora008.final-admission-request.v1',
                'source_commit': assembly.SOURCE, 'disposition': 'Draft/HOLD',
                'merge_authorized': False, 'runtime_publication_authorized': False,
                'original_requirement_count': 45, 'original_mandatory_requirement_count': 37,
                'additional_mandatory_requirement_count': 10,
                'nonpublication_mandatory_requirement_count': 46}


def need(condition, message):
    if not condition:
        raise ValueError('Megaflora 008 final registration: ' + message)


def local_bytes(repository, name):
    need(isinstance(name, str), 'typed repository-relative input required')
    path = Path(name)
    need(not path.is_absolute() and '..' not in path.parts and str(path) == name,
         'input path must be canonical and repository relative')
    actual = repository / path
    need(actual.is_file() and not any(p.is_symlink() for p in (actual, *actual.parents)
                                     if p != repository and p.is_relative_to(repository)),
         'input absent or aliased: ' + name)
    return actual.read_bytes()


def scalar_strings(value):
    if isinstance(value, str):
        return {value}
    if isinstance(value, dict):
        return set().union(*(scalar_strings(v) for v in value.values())) if value else set()
    if isinstance(value, list):
        return set().union(*(scalar_strings(v) for v in value)) if value else set()
    return set()


def executed_evidence(rows, mandatory, read):
    """A status label alone is never an executed mandatory observation."""
    for row in rows:
        if row['id'] not in mandatory or row['status'] not in ('passed', 'failed'):
            continue
        if row['status'] == 'failed' and row.get('executed_source_commit') is None:
            continue
        if row['id'] == 'cumulative-adoption-manifest':
            continue  # Documentary adoption is not an execution claim.
        source = row.get('executed_source_commit')
        need(isinstance(source, str) and re.fullmatch(r'[0-9a-f]{40}', source)
             and row.get('independent_complete_input_review') is True,
             row['id'] + ' needs independently reviewed actual execution source')
        references, reports = row.get('evidence', []), []
        for item in references:
            if 'path' not in item:
                continue
            raw = read(item['path'])
            need(hashlib.sha256(raw).hexdigest() == item.get('sha256'), row['id'] + ' local review digest differs')
            if item['path'].endswith('.json'):
                reports.append(scalar_strings(json.loads(raw)))
        artifacts = [item for item in references if 'artifact_id' in item]
        need(reports and artifacts, row['id'] + ' needs both independent local review and actual artifact evidence')
        for item in artifacts:
            need(all(type(item.get(key)) is int and item[key] > 0 for key in ('artifact_id', 'run_id'))
                 and isinstance(item.get('sha256'), str) and re.fullmatch(r'[0-9a-f]{64}', item['sha256']),
                 row['id'] + ' actual artifact identity invalid')
            locator = (f'https://github.com/{REPOSITORY}/actions/runs/{item["run_id"]}'
                       f'/artifacts/{item["artifact_id"]}')
            need(item.get('url') == locator, row['id'] + ' artifact locator differs')
            need(any(source in values and item['sha256'] in values for values in reports),
                 row['id'] + ' artifact/source pair is absent from its actual independent reviews')


def input_manifest(repository):
    paths = {str(path) for path in assembly.FRAGMENTS}
    paths.add(str(assembly.BASE / 'cumulative-adoption-manifest.json'))
    paths.add(WORKFLOW)
    paths.update(subprocess.check_output(['git', 'ls-tree', '-r', '--name-only', 'HEAD', '--', *GUARD_TREES],
                                        cwd=repository, text=True).splitlines())
    paths.update(('tools/material_convergence/final_registration_008.py',
                  'tools/material_convergence/test_final_registration_008.py'))
    rows = [row for path in assembly.FRAGMENTS for row in json.loads(local_bytes(repository, str(path)))]
    historical = assembly.admission_008.read_tracked(repository, HISTORICAL)
    need(hashlib.sha256(historical).hexdigest() == assembly.admission_008.closure_register.HISTORICAL_SHA256,
         'original requirement register changed')
    originals = json.loads(historical)['requirements']
    expected = {row['id'] for row in originals} | set(assembly.admission_008.EXTRA_REQUIREMENTS)
    mandatory = {row['id'] for row in originals if row['required_for_hosted_admission']}
    mandatory.update(assembly.admission_008.EXTRA_REQUIREMENTS)
    need(len(rows) == len({row['id'] for row in rows}) == 55
         and {row['id'] for row in rows} == expected and len(mandatory) == 47,
         'complete unchanged 55-identity / 47-mandatory observation population required')
    for row in rows:
        for evidence in row.get('evidence', []):
            if 'path' in evidence:
                raw = local_bytes(repository, evidence['path'])
                need(hashlib.sha256(raw).hexdigest() == evidence.get('sha256'),
                     'actual observation evidence digest differs: ' + evidence['path'])
                paths.add(evidence['path'])
    executed_evidence(rows, mandatory, lambda name: local_bytes(repository, name))
    return {name: hashlib.sha256(local_bytes(repository, name)).hexdigest() for name in sorted(paths)}


def request_template(repository=ROOT):
    return {**DECLARATIONS, 'evidence_inputs_sha256': input_manifest(repository)}


def validate_request(request, expected):
    need(isinstance(request, dict) and set(request) == set(DECLARATIONS) | {'evidence_inputs_sha256'},
         'exact final request schema required')
    for key, value in DECLARATIONS.items():
        need(type(request[key]) is type(value) and request[key] == value,
             'registered declaration changed: ' + key)
    actual = request['evidence_inputs_sha256']
    need(isinstance(actual, dict) and actual and set(actual) == set(expected),
         'complete exact evidence and apparatus input population required; subsets and additions refuse')
    need(all(isinstance(value, str) and re.fullmatch(r'[0-9a-f]{64}', value)
             and value == expected[path] for path, value in actual.items()),
         'registered evidence or apparatus bytes changed')


def validate_environment(environment, head):
    need(environment.get('GITHUB_REPOSITORY') == REPOSITORY
         and environment.get('GITHUB_REF') == BRANCH
         and environment.get('GITHUB_WORKFLOW_REF') == REPOSITORY + '/' + WORKFLOW + '@' + BRANCH
         and environment.get('GITHUB_EVENT_NAME') in ('push', 'workflow_dispatch'),
         'exact registered repository, branch and workflow route required')
    need(isinstance(head, str) and re.fullmatch(r'[0-9a-f]{40}', head)
         and environment.get('GITHUB_SHA') == head, 'actual checkout is not the workflow head')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--request', type=Path, default=Path(REQUEST))
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    need(args.request == Path(REQUEST), 'only the registered request path is admitted')
    need(not args.output.exists(), 'preserve prior final registration receipts')
    head = subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip()
    validate_environment(os.environ, head)
    request_raw = local_bytes(ROOT, REQUEST)
    request = json.loads(request_raw)
    expected = input_manifest(ROOT)
    validate_request(request, expected)
    result = {'schema': 'cybersand.megaflora008.final-registration.v1', 'status': 'registered-not-admitted',
              'product_source': assembly.SOURCE, 'actual_apparatus_head': head,
              'actual_apparatus_tree': subprocess.check_output(['git', 'rev-parse', 'HEAD^{tree}'], cwd=ROOT, text=True).strip(),
              'request_sha256': hashlib.sha256(request_raw).hexdigest(), 'registered_inputs': len(expected),
              'request': request, 'runtime_publication_authorized': False,
              'complete_draft_admission_requires_separate_actual_reduction': True}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps({key: result[key] for key in ('status', 'actual_apparatus_head', 'registered_inputs')}))


if __name__ == '__main__':
    main()
