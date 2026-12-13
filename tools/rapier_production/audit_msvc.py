#!/usr/bin/env python3
"""Independently audit a source-bound MSVC archive and current Job retirement.

This reader never upgrades the separate historical retained-handle census.
Archive readback is not a new execution of Windows compiler or native tests.
"""
from __future__ import annotations
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import struct
import zipfile

import run_msvc
import run_candidate_adversarial as admission


def audit(archive, expected_digest, source):
    admission.require(admission.digest(archive) == expected_digest,'MSVC archive hash differs')
    tree = admission.git(run_msvc.ROOT,'rev-parse',source+'^{tree}')
    # The predicates used for readback must be the actual executed predicates.
    relative = 'tools/rapier_production/run_msvc.py'
    admission.require(admission.blob(run_msvc.ROOT,source,relative) == Path(run_msvc.__file__).read_bytes(),
        'MSVC readback predicates differ from executed source')
    with zipfile.ZipFile(archive) as bundle:
        names = bundle.namelist()
        admission.require(len(names) == len(set(names)) and bundle.testzip() is None,'MSVC archive census or CRC differs')
        for name in names:
            path = PurePosixPath(name)
            admission.require(not path.is_absolute() and '..' not in path.parts and '\\' not in name,
                'Nonlocal MSVC archive entry')
        raw = bundle.read
        read = lambda name: json.loads(raw(name))
        manifest = read('original/source-and-binaries.json')
        admission.require(manifest['schema'] == 'cybersand.rapier-production.msvc-native.v1'
            and manifest['ok'] is True and manifest['source'] == source and manifest['tree'] == tree,
            'MSVC source or terminal manifest differs')
        recipe = admission.blob(run_msvc.ROOT,source,'build_windows_msvc.bat')
        # Git stores LF; source-declared attributes materialize this Windows
        # batch recipe as CRLF even with core.autocrlf disabled.
        admission.require(admission.blob(run_msvc.ROOT,source,'.gitattributes')
            == (run_msvc.ROOT/'.gitattributes').read_bytes()
            and admission.git(run_msvc.ROOT,'check-attr','eol','--','build_windows_msvc.bat')
            == 'build_windows_msvc.bat: eol: crlf','Unverified batch checkout attributes')
        checkout_recipe = recipe.replace(b'\r\n',b'\n').replace(b'\n',b'\r\n')
        admission.require(hashlib.sha256(checkout_recipe).hexdigest() == manifest['build_recipe_sha256'],
            'Original MSVC build recipe differs')
        for name,digest in manifest['files_sha256'].items():
            admission.require(hashlib.sha256(raw('original/'+name)).hexdigest() == digest,
                'Original MSVC evidence hash differs: '+name)
        parent = read('original/process-owner.json')
        admission.require(parent['returncode'] == 0 and not parent['timed_out']
            and not parent['parent_left_descendants'] and not parent['original_error'] and not parent['retirement_error'],
            'Native process failed or retained a live descendant')
        current = run_msvc.require_current_job_retirement(parent['retirement_proof'])
        admission.require(current == manifest['current_job_retirement'],'Native current Job seal differs')
        tests = run_msvc.native_terminal(raw('original/command.log').decode(),parent['returncode'])
        admission.require(tests == manifest['tests_passed'] == 192,'Native suite census differs')
        executable = raw('original/tests.exe')
        pe = struct.unpack_from('<I',executable,0x3c)[0]
        optional = pe+24
        admission.require(executable[:2] == b'MZ' and executable[pe:pe+4] == b'PE\x00\x00'
            and struct.unpack_from('<H',executable,optional)[0] == 0x20b,'Native test executable is not PE32+')
        stack_reserve,stack_commit = struct.unpack_from('<QQ',executable,optional+72)
        admission.require((stack_reserve,stack_commit) == (1048576,4096),
            'Default Windows native test stack expectations changed')
        stages = []
        for name,row in manifest['compiler_service_records'].items():
            admission.require(read('original/'+name) == row and row['returncode'] == 0
                and row['service_cleanup_ok'] is True and not row['timed_out']
                and not row['original_error'] and not row['cleanup_error'], 'Compiler stage failed or receipt differs')
            seal = run_msvc.require_current_job_retirement(row['retirement_proof'])
            stages.append({'stage':row['stage'],'compiler_sha256':row['compiler_sha256'],
                'current_job_retirement':seal,'historical_handle_census_complete':row['retirement_proof']['complete'],
                'forced_compiler_service_retirement':row['compiler_service_forced_retirement']})
        admission.require(len(stages) == 4 and {row['stage'] for row in stages} == {'identity','tests','benchmark','shared'}
            and len({row['compiler_sha256'] for row in stages}) == 1,'Missing or mixed compiler stage census')
        controls = read('process-controls/controls.json')
        admission.require(controls['schema'] == 'cybersand.rapier-production.msvc-process-controls.v1'
            and controls['ok'] is True and controls['tests'] == 16 and controls['failures'] == controls['errors'] == 0,
            'Windows process controls incomplete or failed')
        for name,status,left in [('natural-completion',0,False),('surviving-child-refusal',0,True),
                ('original-failure',7,True),('signed-status',0xc00000fd,False),
                ('short-lived-descendants',0,False),('nested-compiler-and-surviving-test',0,True)]:
            row = read('process-controls/'+name+'/process-owner.json')
            admission.require(row['returncode'] == status and row['parent_left_descendants'] is left
                and not row['timed_out'],'Native process control status or survival was suppressed: '+name)
            run_msvc.require_current_job_retirement(row['retirement_proof'])
            if name == 'short-lived-descendants':
                admission.require(row['retired'] is False and row['retirement_proof']['complete'] is False
                    and row['retirement_proof']['job_lifetime_processes'] > len(row['retirement_proof']['retained_job_pids']),
                    'Historical handle coverage gap was relabelled')
        for name,status,timeout,refused in [('retirement',0,False,False),('original-failure',7,False,False),
                ('ntstatus',0xc00000fd,False,False),('timeout',None,True,False),('refused-cleanup',0,False,True)]:
            row = read('process-controls/compiler-service-'+name+'/compiler/compiler-process.json')
            admission.require((status is None or row['returncode'] == status) and row['timed_out'] is timeout
                and row['service_cleanup_ok'] is not refused and bool(row['cleanup_error']) is refused,
                'Compiler timeout, nonzero or cleanup refusal was suppressed: '+name)
            if not refused:
                run_msvc.require_current_job_retirement(row['retirement_proof'])
        return {'schema':'cybersand.rapier-production.msvc-archive-audit.v1','ok':True,
            'source':source,'tree':tree,'archive_sha256':expected_digest,'archive_bytes':archive.stat().st_size,
            'archive_members':len(names),'hashed_original_files':len(manifest['files_sha256']),
            'build_recipe_git_sha256':hashlib.sha256(recipe).hexdigest(),
            'build_recipe_windows_checkout_sha256':manifest['build_recipe_sha256'],
            'native_tests_passed':tests,'actual_windows_controls_passed':controls['tests'],
            'stack_reserve_bytes':stack_reserve,'stack_commit_bytes':stack_commit,
            'native_current_job_retirement':current,
            'native_historical_handle_census_complete':parent['retirement_proof']['complete'],
            'original_historical_retired':parent['retired'],'compiler_stages':stages,
            'owner_physical_acceptance':False,'fresh_execution':False,
            'scope':'Authenticated hosted execution readback; current exact Job retirement passes; historical handle coverage remains separate'}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--archive',type=Path,required=True)
    parser.add_argument('--archive-sha256',required=True)
    parser.add_argument('--expected-source',required=True)
    parser.add_argument('--output',type=Path,required=True)
    args = parser.parse_args()
    admission.require(not args.output.exists(),'Preserve original audit output')
    result = audit(args.archive,args.archive_sha256,args.expected_source)
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps({key:result[key] for key in ('ok','native_tests_passed','actual_windows_controls_passed','stack_reserve_bytes','native_historical_handle_census_complete')}))


if __name__ == '__main__':
    main()
