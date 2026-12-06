#!/usr/bin/env python3
"""Re-read complete exact/sanitizer artifacts without extracting bulk snapshots."""
from __future__ import annotations
import argparse
from dataclasses import dataclass
import hashlib
import io
import json
from pathlib import Path, PurePosixPath
import zipfile

import compare
import delivery_contract as custody
from admission_007_review import linked_output, recorded_path


@dataclass(frozen=True)
class Member:
    archive: zipfile.ZipFile
    path: PurePosixPath

    def __truediv__(self, value):
        return Member(self.archive, self.path / value)

    @property
    def parent(self):
        return Member(self.archive, self.path.parent)

    def read_bytes(self):
        return self.archive.read(str(self.path))

    def read_text(self):
        return self.read_bytes().decode('utf-8')

    def open(self, mode='r', **kwargs):
        raw = self.archive.open(str(self.path))
        return raw if 'b' in mode else io.TextIOWrapper(raw, encoding='utf-8', **kwargs)

    def __str__(self):
        return str(self.path)


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def review(archive_path, prefix, repository, source):
    with zipfile.ZipFile(archive_path) as archive:
        names = archive.namelist()
        custody.require(len(names) == len(set(names)) and all(
            not PurePosixPath(n).is_absolute() and '..' not in PurePosixPath(n).parts for n in names),
            'duplicated or unsafe original ZIP member')
        base = Member(archive, PurePosixPath(prefix))
        report_raw = (base / 'report.json').read_bytes()
        report = json.loads(report_raw)
        custody.require(report['status'] == 'passed' and report['development_subset'] is False and
                         report['physical_owner_acceptance'] is False, 'incomplete exact campaign')
        windows = report['platform'].startswith('Windows')
        defines = [] if windows else ['CYBERSAND_VERIFY_EPOCH_CLEAR_CERTIFICATE',
            'CYBERSAND_VERIFY_BOTANICAL_NOOP_CACHE', 'CYBERSAND_VERIFY_RESTING_METADATA_CERTIFICATE']
        if windows:
            custody.validate_exact_report(report, repository, source)
        expected_apparatus = digest(custody.git(repository, 'show', source + ':' + custody.PROBE))
        custody.require(report['source_inputs']['apparatus_path'] == custody.PROBE and
                         report['source_inputs']['apparatus_sha256'] == expected_apparatus,
                         'exact observer differs from committed candidate')
        builds = report['builds']
        for role, commit in (('control', custody.BASE), ('candidate', source)):
            source_row, build = report['source_inputs'][role], builds[role]
            inputs = custody.committed_inputs(repository, commit)
            custody.require(source_row['commit'] == commit and source_row['dirty'] is False and
                source_row['tree'] == custody.git(repository, 'rev-parse', commit + '^{tree}').decode().strip() and
                source_row['inputs'] == inputs and source_row['native_inputs_sha256'] ==
                    digest(json.dumps(inputs, sort_keys=True).encode()) and build['source'] == source_row,
                'complete committed native source/build identity differs')
            staged = base / 'sources' / role
            staged_prefix = str(staged.path) + '/'
            actual_paths = {name[len(staged_prefix):] for name in names if name.startswith(staged_prefix) and
                name[len(staged_prefix):].startswith(('native/include/', 'native/src/')) and
                PurePosixPath(name).suffix in ('.hpp', '.h', '.cpp', '.inc')}
            custody.require(actual_paths == set(inputs), 'retained native input population differs')
            custody.require(all(digest((staged / name).read_bytes()) == sha for name, sha in inputs.items()) and
                             digest((staged / custody.PROBE).read_bytes()) == expected_apparatus,
                             'retained actual compilation inputs changed')
            custody.require(build['flags'] == compare.compiler_flags(windows, report['sanitizers'], defines, False)
                and build['sanitizers'] is report['sanitizers'] and
                build['apparatus_sha256'] == expected_apparatus and build['apparatus'] == custody.PROBE,
                'compiler or exact observer configuration changed')
            processes = build['processes']
            custody.require(len(processes) == len(compare.CORE) + 1 and all(custody.successful(p) for p in processes),
                             'compile/link population incomplete')
            for process in processes:
                custody.require(digest((base / 'build' / role / recorded_path(process['log']).name).read_bytes())
                                 == process['log_sha256'], 'original compiler log changed')
            binary_name = recorded_path(linked_output(build)).name
            custody.require(digest((base / 'build' / role / binary_name).read_bytes()) == build['binary_sha256'],
                             'actual executed binary bytes changed')
        custody.require(builds['control']['compiler'] == builds['candidate']['compiler'], 'paired compiler differs')
        cases = compare.matrix(report['full_matrix'], None, None)
        expected = {f'{scene}-c{chunk}-w{workers}': (scene, workers, chunk) for scene, workers, chunk in cases}
        processes = report['processes']
        custody.require(len(processes) == 2 * len(expected) and
            {(r['role'], r['case']) for r in processes} == {(role, case) for role in ('control', 'candidate') for case in expected},
            'original native process population differs')
        for process in processes:
            scene, workers, chunk = expected[process['case']]
            command = process['command']
            executable = recorded_path(linked_output(builds[process['role']]))
            expected_output = executable.parent.parent.parent / 'runs' / process['role'] / process['case']
            custody.require(custody.successful(process) and process['timeout_seconds'] == 1800 and
                command[0] == linked_output(builds[process['role']]) and
                recorded_path(command[1]) == expected_output and command[2:] ==
                    ['--scenario', scene, '--workers', str(workers), '--chunk-size', str(chunk),
                     '--ticks', '1024', '--trace-every', '4' if report['full_matrix'] else '16'] and
                digest((base / recorded_path(process['log']).name).read_bytes()) == process['log_sha256'],
                'actual process arguments or retained log differs')
        comparisons = report['comparisons']
        custody.require(len(comparisons) == len(expected) and {r['case'] for r in comparisons} == set(expected),
                         'exact comparison case population differs')
        keys = ('passed', 'observations', 'snapshot_files', 'semantic_mismatches', 'byte_mismatches',
                'work_differences', 'equal_observed_work')
        results = []
        for row in comparisons:
            reduced = compare.compare_directories(base / 'runs' / 'control' / row['case'],
                                                   base / 'runs' / 'candidate' / row['case'])
            custody.require(reduced['passed'] and all(reduced[k] == row[k] for k in keys),
                             'independent source comparison differs from original raw bytes')
            results.append({'case': row['case'], **{k: reduced[k] for k in keys}})
        expected_parity = {(role, scene, chunk, 1, workers) for role in ('control', 'candidate')
                           for scene, workers, chunk in cases if workers != 1}
        parity = report['worker_parity']
        custody.require(len(parity) == len(expected_parity) and
            {(r['role'], r['scenario'], r['chunk_size'], *r['workers']) for r in parity} == expected_parity,
            'worker parity population differs')
        for row in parity:
            stem = f"{row['scenario']}-c{row['chunk_size']}-w"
            reduced = compare.compare_directories(base / 'runs' / row['role'] / (stem + str(row['workers'][0])),
                base / 'runs' / row['role'] / (stem + str(row['workers'][1])), allow_worker_difference=True)
            custody.require(reduced['passed'] and all(reduced[k] == row[k] for k in keys),
                             'independent worker comparison differs from original raw bytes')
    return {'schema': 'cybersand.megaflora008.independent-exact-artifact-review.v1', 'status': 'passed',
        'source_commit': source, 'control_commit': custody.BASE, 'archive_sha256': compare.digest(archive_path),
        'archive_bytes': archive_path.stat().st_size, 'report_member': prefix + '/report.json',
        'report_sha256': digest(report_raw),
        'reader_sha256': compare.digest(Path(__file__)), 'platform': report['platform'],
        'sanitizers': report['sanitizers'], 'full_matrix': report['full_matrix'],
        'native_processes': len(processes), 'source_comparisons': results, 'worker_comparisons': len(parity),
        'actual_compiled_sources_binaries_and_logs_rehashed': True, 'all_original_snapshots_decompressed_rehashed_and_compared': True,
        'native_execution_repeated': False, 'performance_admission_claimed': False, 'physical_owner_acceptance': False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--archive', type=Path, required=True)
    parser.add_argument('--prefix', required=True)
    parser.add_argument('--repository', type=Path, required=True)
    parser.add_argument('--source', required=True)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    custody.require(not args.output.exists(), 'independent output must be fresh')
    value = review(args.archive, args.prefix, args.repository, args.source)
    args.output.write_text(json.dumps(value, indent=2) + '\n')
    print(json.dumps({k: value[k] for k in ('status', 'native_processes', 'worker_comparisons', 'sanitizers')}))


if __name__ == '__main__':
    main()
