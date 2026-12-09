#!/usr/bin/env python3
"""Independently replay the six original927 palette cohorts from bounded custody.

Every substantive pixel/process predicate uses the unchanged original reader.
The hosted extraction hashes the entire original ZIP and every original member;
large source/cache payloads are not represented as locally downloaded. Their
complete byte inventories are joined here to the original sealed manifest.
Actual executed source inputs are independently joined to immutable Git blobs.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.metadata
import json
from pathlib import Path
import re
import subprocess
import sys
import zipfile

SOURCE = '927cc44c46c9cfacd5017806d0f2bb51ea079a15'
TREE = 'd0a089b2f2d914bfb599963705f94f2f4524bb14'
OBSERVER = 'e0880de34837e61058b4b96fd9e2f3982e8df658'
EXTRACTION_RUN = 48419470125
BOUNDED = {
    16342880031: (9049602, '33fb9d99aaac640b1d8f46e697e30699d88959ddcf2b4d8dda9c32b84b690b36'),
    16342670079: (1279558, '799d4d347165cd4dd04302ee20c8fc4bafa3abee60a73eafe4ea9b8564c37daf'),
    16342665179: (1025212, 'c3b70b9e7d88a2d1ab6da2f75e204a9992e2168ae0cbc411275f7d63b7102826'),
    16342136190: (1152894, '31818f90d797a7725ea94a7c0de91fa919733a72bd23feb3bd376f5163aaf1cf'),
    16341074763: (1620165, '1e58d4e7775d4b7a1ec0be66695ba6b75957bb192f0f9a4f92698413f182db0e'),
    16340688401: (23518301, '18a75671f41d29792ca75c95afa73ffa623c9a3d0d842f76bb7839caca1f35ac'),
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def read(path):
    return json.loads(path.read_bytes())


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--repository', type=Path, required=True)
    parser.add_argument('--evidence', type=Path, required=True)
    parser.add_argument('--aggregate', type=Path, required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    root = args.repository.resolve()

    def git(*arguments):
        return subprocess.check_output(['git', '-C', str(root), *arguments], timeout=300)

    require(git('rev-parse', SOURCE + '^{tree}').decode().strip() == TREE, 'Source tree differs')
    sys.path.insert(0, str(root / 'tools/play'))
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    import extract_927_palette as extraction
    import palette_qualification_contract as c
    import run_palette_shader_qualification as producer
    import palette_checkout_custody as checkout
    import palette_windows_compiler as compiler_reader
    import compare_pace003_palette_atlas as atlas
    import run_windows_godot_regressions as windows

    reader_packages = {name: importlib.metadata.version(name) for name, _ in
                       (item.split('==') for item in c.PYTHON_PACKAGES)}
    require(reader_packages == dict(item.split('==') for item in c.PYTHON_PACKAGES),
            'Independent pixel reader must use the original exact package versions')

    observer_path = 'tools/admission_003/completion_005/correctness/extract_927_palette.py'
    require(Path(extraction.__file__).read_bytes() == git('show', OBSERVER + ':' + observer_path),
            'Immutable extraction implementation differs')
    apparatus = producer.REQUIRED_APPARATUS | {
        'tools/play/compare_pace003_palette_atlas.py', 'tools/ci/run_windows_godot_regressions.py'}
    for name in apparatus:
        require((root / name).read_bytes() == git('show', SOURCE + ':' + name),
                'Original reader implementation differs: ' + name)

    names = git('ls-tree', '-r', '--name-only', SOURCE, '--', *producer.SCOPES).decode().splitlines()
    names = sorted(name for name in names if not name.startswith('godot/.godot/'))
    all_attributes = [name for name in git('ls-tree', '-r', '--name-only', SOURCE).decode().splitlines()
                      if name == '.gitattributes' or name.endswith('/.gitattributes')]
    blobs = {}
    requested = sorted(set(names) | set(all_attributes))
    for start in range(0, len(requested), 100):
        batch = requested[start:start + 100]
        data = subprocess.run(['git', '-C', str(root), 'cat-file', '--batch'],
            input=''.join(SOURCE + ':' + name + '\n' for name in batch).encode(),
            stdout=subprocess.PIPE, check=True, timeout=300).stdout
        offset = 0
        for name in batch:
            end = data.index(b'\n', offset)
            header = data[offset:end].split()
            require(len(header) == 3 and header[1] == b'blob', 'Missing original Git input')
            size = int(header[2]); offset = end + 1
            blobs[name] = data[offset:offset + size]; offset += size + 1
        require(offset == len(data), 'Unexpected Git batch bytes')
    attributes = {name: blobs[name] for name in all_attributes}
    source_archive = None
    cohorts = {}; summaries = []; totals = {'full_original_members': 0, 'retained_original_members': 0,
        'retained_original_bytes': 0, 'original_source_inputs': len(names), 'natural_case_processes': 0}

    for artifact_id, (size, digest) in sorted(BOUNDED.items()):
        directory = args.evidence / str(artifact_id)
        outer = args.evidence / (str(artifact_id) + '.zip')
        require(outer.stat().st_size == size and sha(outer.read_bytes()) == digest, 'Bounded outer archive differs')
        provider = read(directory / 'bounded-provider-metadata.json')
        require(provider['id'] == artifact_id and provider['size_in_bytes'] == size
                and provider['digest'] == 'sha256:' + digest
                and provider['workflow_run']['id'] == EXTRACTION_RUN
                and provider['workflow_run']['head_sha'] == OBSERVER, 'Bounded provider association differs')
        with zipfile.ZipFile(outer) as archive:
            infos = archive.infolist()
            archive_names = [extraction.member_name(info) for info in infos]
            require(len(archive_names) == len(set(archive_names)), 'Duplicate bounded members')
            files = {info.filename for info in infos if not info.is_dir()}
            require(files == {p.relative_to(directory).as_posix() for p in directory.rglob('*')
                              if p.is_file() and p.name != 'bounded-provider-metadata.json'}, 'Bounded inventory is open')
            for info in infos:
                if info.is_dir():
                    continue
                path = directory / info.filename
                require(not path.is_symlink() and path.resolve().is_relative_to(directory.resolve())
                        and path.read_bytes() == archive.read(info), 'Bounded retained member differs')
        receipt = read(directory / 'extraction-receipt.json')
        require(receipt['application_source'] == SOURCE and receipt['application_tree'] == TREE
                and receipt['observer_source'] == OBSERVER and receipt['original_run'] == extraction.RUN
                and receipt['original_attempt'] == 1 and len(receipt['originals']) == 1,
                'Extraction identity differs')
        original = receipt['originals'][0]
        expected = next(value for value in extraction.ORIGINALS if value['artifact'] == original['artifact'])
        require(all(original[key] == value for key, value in expected.items()), 'Original producer pin differs')
        run = read(directory / 'original-run.json')
        require(run['id'] == extraction.RUN and run['head_sha'] == SOURCE and run['run_attempt'] == 1
                and run['status'] == 'completed' and run['conclusion'] == 'success', 'Original run not terminal/source-bound')
        original_root = directory / ('original-' + str(original['artifact']))
        original_provider = read(original_root / 'provider-artifact.json')
        job = read(original_root / 'provider-job.json')
        require(original_provider['id'] == expected['artifact'] and original_provider['size_in_bytes'] == expected['bytes']
                and original_provider['digest'] == 'sha256:' + expected['sha256']
                and original_provider['workflow_run']['id'] == extraction.RUN
                and original_provider['workflow_run']['head_sha'] == SOURCE
                and job['id'] == expected['job'] and job['run_id'] == extraction.RUN and job['run_attempt'] == 1
                and job['head_sha'] == SOURCE and job['status'] == 'completed' and job['conclusion'] == 'success',
                'Original artifact/job association differs')
        full = read(original_root / 'complete-original-member-manifest.json')
        full_map = {item['path']: item for item in full}
        require(len(full_map) == len(full) == original['members'], 'Original whole member inventory differs')
        retained = {item['path'] for item in full if item['retained']}
        require(len(retained) == original['retained_members']
                and all(item['retained'] is extraction.selected(item['path']) for item in full),
                'Original selected population differs')
        extras = {'provider-artifact.json', 'provider-job.json', 'provider-job.log',
                  'complete-original-member-manifest.json', 'authenticated-extraction-receipt.json'}
        require(retained | extras == {p.relative_to(original_root).as_posix() for p in original_root.rglob('*')
                                       if p.is_file()}, 'Original retained inventory is open')
        require(read(original_root / 'authenticated-extraction-receipt.json') == original,
                'Per-cohort extraction receipt differs')
        for name in retained:
            path = original_root / name; value = full_map[name]
            require(path.stat().st_size == value['bytes'] and sha(path.read_bytes()) == value['sha256'],
                    'Retained original evidence changed: ' + name)
        cohort = original_root / 'qualification'
        sealed = read(cohort / 'manifest.json')['files']
        expected_manifest = {name.removeprefix('qualification/'): {'bytes': item['bytes'], 'sha256': item['sha256']}
                             for name, item in full_map.items()
                             if name.startswith('qualification/') and name != 'qualification/manifest.json'}
        require(sealed == expected_manifest, 'Original sealed inventory differs from whole archive hashing')
        report = read(cohort / 'qualification.json')
        key = report['platform'], report['group'], report['shard_index']
        require(key == (expected['platform'], expected['group'], expected['shard']) and key not in cohorts,
                'Duplicate/foreign original cohort')
        cohorts[key] = cohort
        require(report['schema'] == 'palette-shader-qualification-v2' and report['completed'] is True
                and report['errors'] == [] and report['source_unchanged'] is True and report['status'] == 'passed'
                and report['source_commit'] == SOURCE and report['source_tree'] == TREE
                and str(report['run_id']) == str(extraction.RUN) and str(report['run_attempt']) == '1',
                'Original qualification source/status differs')
        digest = report['source_archive_sha256']
        require(digest == original['source_archive_sha256'] == full_map['qualification/executed-source.tar']['sha256']
                and (source_archive is None or digest == source_archive), 'Original/fresh hosted source archive differs')
        source_archive = digest
        require(set(report['source_inputs']) == set(report['source_inputs_after']) == set(names),
                'Executed source population differs')
        require(set(report['runtimes']) == producer.runtime_paths(report['platform']), 'Original runtime population differs')
        for name in names:
            raw = blobs[name]
            forms = checkout.allowed_checkout_digests(name, raw, attributes)
            if name in producer.NORMALIZED_IMPORTS:
                forms |= producer.import_checkout_digests(raw)
            if name in report['runtimes']:
                pointer = re.fullmatch(rb'version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize (\d+)\n', raw)
                runtime = report['runtimes'][name]
                require(pointer is not None and runtime['sha256'] == pointer[1].decode()
                        and runtime['bytes'] == int(pointer[2]), 'Runtime differs from original LFS identity')
                forms = {pointer[1].decode()}
            require(report['source_inputs'][name] in forms and report['source_inputs_after'][name] in forms,
                    'Executed source input differs from exact Git/checkout forms: ' + name)
        changed = sorted(name for name in names if report['source_inputs'][name] != report['source_inputs_after'][name])
        require(set(changed).issubset(producer.NORMALIZED_IMPORTS)
                and changed == report['permitted_import_rewrites'], 'Original postflight import rewrite differs')
        palette = blobs[c.PALETTE]
        require(report['shader_hashes'] == {'full_crossfade': sha(palette), 'angle_bounded_crossfade': sha(c.BOUNDED + palette)}
                and (cohort / 'source-inputs/candidate-full.gdshader').read_bytes() == palette
                and (cohort / 'source-inputs/candidate-bounded.gdshader').read_bytes() == c.BOUNDED + palette,
                'Original executable shader variants differ')
        require(sha(blobs['godot/tests/support/ci_execution_policy.json']) == c.policy.identity()['sha256']
                and c._same(report['execution_policy'], c.policy.identity()), 'Original execution policy differs')
        platform_name = 'windows' if report['platform'] == 'win32' else 'linux'
        provenance = [f'godot/addons/cybersand_native/runtime-provenance{("" if platform_name == "windows" else ".linux")}.json',
                      f'godot/addons/godot-rapier2d/runtime-provenance.{platform_name}.json']
        for name in provenance:
            manifest = json.loads(blobs[name]); runtime = report['runtimes'][manifest['artifact']]
            require(runtime['sha256'] == manifest['sha256'] and runtime['bytes'] == manifest['size']
                    and manifest.get('source_inputs'), 'Runtime provenance differs')
            for dependency, digest in manifest['source_inputs'].items():
                if dependency not in blobs:
                    blobs[dependency] = git('show', SOURCE + ':' + dependency)
                require(sha(blobs[dependency].replace(b'\r\n', b'\n')) == digest,
                        'Original compiled runtime is stale: ' + dependency)
        require(report['engine']['version'] == c.VERSION, 'Original engine version differs')
        if report['platform'] == 'linux':
            require(report['engine']['archive_sha256'] == json.loads(blobs['third_party/godot-runtime.lock.json'])['editor']['sha256'],
                    'Linux engine archive differs')
        else:
            require(report['engine']['archive_sha512'] == windows.GODOT_SHA512, 'Windows engine archive differs')
        c.verify_host_paths(report)
        if report['platform'] == 'linux' and report['group'] == 'visual':
            baseline = (cohort / 'source-inputs/baseline-full.gdshader').read_bytes()
            require(sha(baseline) == c.BASELINE_SHADER and baseline == git('show', c.BASELINE + ':' + c.PALETTE),
                    'Historical original atlas baseline differs')
        require(report['python_packages'] == dict(item.split('==') for item in c.PYTHON_PACKAGES),
                'Original pixel reader package registration differs')
        expected_cases = c.cohort_plan(*key)
        require(report['shard_count'] == (2 if key[1] == 'visual' else 1)
                and report['budgets'] == c.budgets(*key) and report['case_plan'] == expected_cases
                and [row['case'] for row in report['rows']] == expected_cases, 'Original case/budget population differs')
        import_log = (cohort / 'import.log').read_bytes()
        require(sha(import_log) == report['import_log_sha256'], 'Original import log differs')
        c.verify_process(report['import'], {'name': 'import', 'rendered': False,
            'timeout': c.policy.watchdog_seconds('godot_import_seconds')}, import_log.decode(), report)
        cases = []
        for case, row in zip(expected_cases, report['rows']):
            require(row['directory'] == case['name'], 'Original case directory differs')
            reduced = c.verify_case(case, row, cohort / row['directory'], report)
            require(reduced == row['readback'], 'Original substantive case reduction differs')
            compiler = read(cohort / row['directory'] / 'compiler-observation.json')
            require(compiler == row['compiler'] and compiler.get('observer_joined') is True,
                    'Original compiler observer failed to retire')
            observations = compiler.get('observations')
            require(isinstance(observations, list) and 1 <= len(observations) <= 3
                    and all(value.get('status') in ('observed', 'unavailable') and value.get('helper_joined') is not False
                            and (value['status'] != 'unavailable' or isinstance(value.get('reason'), str) and bool(value['reason']))
                            for value in observations), 'Original compiler availability/cleanup evidence differs')
            for observation in observations:
                if observation['status'] == 'observed':
                    compiler_reader._decode_reply(json.dumps(observation).encode(), reduced['context']['process_id'])
                    require(report['platform'] == 'win32' and observation['requested_pid'] == reduced['context']['process_id']
                            and observation['process']['image_path'].replace('\\', '/').casefold()
                            == reduced['context']['engine_path'].replace('\\', '/').casefold()
                            and observation.get('helper_joined') is True and observation.get('helper_natural_completion') is True
                            and observation.get('helper_returncode') == 0
                            and c._same(observation.get('execution_policy'), c.policy.identity()),
                            'Original actual compiler/process association differs')
            require(row['known_processes_exited'] is True, 'Original process retirement unobserved')
            cases.append({'case': case['name'], 'seconds': row['process']['seconds'], **reduced})
        if key[1] == 'main-cache':
            cold, warm = report['rows']
            require(cold['cache_before'] == {} and cold['cache_after'] == warm['cache_before']
                    and cold['cache_root'] == warm['cache_root']
                    and any('/shader_cache/' in '/' + name for name in cold['cache_after']), 'Original cache lineage differs')
            for prefix, row in [('cold-cache-snapshot/', cold), ('main-cache/', warm)]:
                members = {name.removeprefix(prefix): value for name, value in sealed.items() if name.startswith(prefix)}
                require(members == row['cache_after'], 'Entire original cache custody inventory differs')
        native = None
        if key == ('linux', 'visual', 1):
            native = atlas.compare(cohort / 'atlas-baseline-full/captures', cohort / 'atlas-candidate-full/captures')
            require(native['passed'] and native == report['native_parity'], 'Original native byte-exact atlas differs')
        summaries.append({'cohort': expected['cohort'], 'original': expected, 'bounded_artifact': artifact_id,
            'source_inputs_joined': len(names), 'retained_members': len(retained), 'whole_archive_members': len(full),
            'source_archive_sha256': source_archive, 'runtimes': report['runtimes'], 'engine': report['engine'],
            'cases': cases, 'native_parity': native, 'status': 'passed'})
        totals['full_original_members'] += len(full)
        totals['retained_original_members'] += len(retained)
        totals['retained_original_bytes'] += sum(full_map[name]['bytes'] for name in retained)
        totals['natural_case_processes'] += len(cases)
        print('PASS', expected['cohort'], len(cases), flush=True)
    expected_keys = {(row['platform'], row['group'], row['shard_index']) for row in c.hosted_plan()['include']}
    require(set(cohorts) == expected_keys and totals['natural_case_processes'] == 19, 'Incomplete original six-cohort population')
    cross = c.compare_bounded_backends(cohorts[('linux', 'visual', 0)] / 'bounded-oracle/captures',
                                     cohorts[('win32', 'visual', 0)] / 'bounded-oracle/captures')
    aggregate = read(args.aggregate)
    require(aggregate['schema'] == 'palette-shader-suite-v3' and aggregate['status'] == 'passed'
            and aggregate['source_commit'] == SOURCE and aggregate['cohorts'] == 6 and aggregate['process_cases'] == 19
            and aggregate['tolerance'] == c.TOLERANCE and aggregate['bounded_cross_backend'] == cross,
            'Actual recomputed original cross-backend aggregate differs')
    output = {'schema': 'cybersand.completion005.original927-palette-independent-replay.v1',
        'status': 'PASS original registered six-cohort backend contract; retained adverse diagnostic explicit',
        'application_source': SOURCE, 'application_tree': TREE, 'original_run': extraction.RUN, 'attempt': 1,
        'extraction_observer': OBSERVER, 'extraction_run': EXTRACTION_RUN,
        'independent_reader_packages': reader_packages, 'totals': totals,
        'cohorts': summaries, 'bounded_cross_backend': cross,
        'custody_scope': {'locally_rehashed': 'all six bounded ZIPs and every retained original source/log/receipt/pixel member',
            'hosted_rehashed': 'every full original provider ZIP and member, including omitted source archive and shader-cache bytes',
            'source_authority': 'all2788 original execution inputs independently joined to immutable927 Git blobs and explicit checkout/LFS forms',
            'cache_authority': 'complete independently hashed original member inventories equal original closed cache inventories',
            'source_archive': 'six hosted fresh exact-Git archive reproductions; no claim of local full-source-archive extraction'},
        'limitations': ['Hosted adapters do not qualify owner physical NVIDIA hardware.',
            'Main cache qualification is not explicit complete-shader Main60 or graphical Mature acceptance.',
            'Original v2 finished-image cross-backend diagnostic remains failed; v3 original acceptance unchanged.']}
    args.output.write_text(json.dumps(output, indent=2, sort_keys=True) + '\n')
    print(json.dumps({'status': output['status'], 'totals': totals, 'output_sha256': sha(args.output.read_bytes())}))


if __name__ == '__main__':
    main()
