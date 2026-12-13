#!/usr/bin/env python3
"""Stream the exact hosted largest-world evidence without extracting dense state."""
import argparse
import csv
import gzip
import hashlib
import io
import json
import lzma
from pathlib import Path, PurePosixPath
import re
import struct
import subprocess
import sys
import urllib.request
import zipfile

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--repository', type=Path, required=True)
parser.add_argument('--archive', type=Path)
parser.add_argument('--archive-url')
parser.add_argument('--output-directory', type=Path, required=True)
parser.add_argument('--retain-original-archive', action='store_true')
args = parser.parse_args()
ROOT = args.repository.resolve()
sys.path.insert(0, str(ROOT / 'tools/megaflora_performance'))
import delivery_contract

FINAL = '58186571629d0eba0cd9616b14b04b60921c77a5'
CONTROL = '867b31fcb3bee9a7b092e74641e30053fe1bb27a'
OBSERVER = '8db3506bf5664fe7c1dae20c7f0edd73734cb42e'
LOCAL_OBSERVER = 'b5a8690b16f20be5041be2cd7c09a19776165352'
TREE = '87e07d77c40b2ac2539e12b7a77b7b36a6dbe85b'
ARTIFACT = 15704111536
ARCHIVE_SHA = '3dfefc193b5fed7308c4fcb4d851d90045b871cc8ae4c1e9a6223e1f91e688ed'
POINTS = [0, 64, 254, 255, 256, 257, 1024, 4096, 8192, 16384, 21246, 21247, 32768]
PROBE = 'native/bench/material_largest_literal.cpp'
HELPER = 'native/bench/megaflora_scale.cpp'
PROBE_SHA = '2f04bf4e142bc4f0d9d4e5947a828da67f4f0874d1dfc009b5dece7227f16f52'
HELPER_SHA = 'c67ef016aa2474f53a66c606816de9505355a437674690ffe49988889dc0320c'
FIELDS = 'tick native_ns visited_cells moved_cells active_chunks_before active_chunks_after active_blocks_after dirty_chunks scheduled_cores chunk_allocations temperature_field_allocations deferred_events observed_workers phase_0_jobs phase_1_jobs phase_2_jobs phase_3_jobs'.split()


def require(value, reason):
    if not value:
        raise ValueError(reason)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def git(*command):
    return subprocess.check_output(['git', *command], cwd=ROOT)


def write(name, data):
    (args.output_directory / name).write_text(json.dumps(data, indent=2, sort_keys=True) + '\n')


def main():
    require(bool(args.archive) != bool(args.archive_url), 'supply exactly one archive source')
    raw = args.archive.read_bytes() if args.archive else urllib.request.urlopen(args.archive_url, timeout=120).read()
    require(len(raw) == 43576549 and sha(raw) == ARCHIVE_SHA, 'original hosted ZIP identity differs')
    z = zipfile.ZipFile(io.BytesIO(raw))
    names = z.namelist()
    require(len(set(names)) == len(names) == 557 and
            all(not PurePosixPath(n).is_absolute() and '..' not in PurePosixPath(n).parts for n in names),
            'duplicate, missing or unsafe ZIP member')
    inventory = {}
    for item in z.infolist():
        h, size = hashlib.sha256(), 0
        with z.open(item) as stream:
            for block in iter(lambda: stream.read(1024 * 1024), b''):
                h.update(block); size += len(block)
        require(size == item.file_size, 'ZIP member size differs')
        inventory[item.filename] = {'bytes': size, 'sha256': h.hexdigest()}
    read = lambda name: z.read('largest/' + name)
    load = lambda name: json.loads(read(name))
    report = load('replay.json')
    require(report['status'] == 'passed' and report['source_commit'] == FINAL and report['observer_commit'] == OBSERVER and
            report['observer_tree'] == TREE and report['source_tree'] == git('rev-parse', FINAL + '^{tree}').decode().strip() and
            report['run_id'] == '47068777381' and report['run_attempt'] == '1' and report['phase'] == 'largest' and
            report['original_admission_changed'] is False and report['physical_owner_acceptance'] is False,
            'final source, observer, execution or scope differs')
    require(git('rev-parse', LOCAL_OBSERVER + '^{tree}').decode().strip() == TREE, 'local observer tree mapping differs')
    for name, expected in report['execution_inputs'].items():
        require(sha(git('show', LOCAL_OBSERVER + ':' + name)) == expected, 'committed observer input differs')
    declared = load('replay-inventory.json')
    actual = {name[len('largest/'):]: value for name, value in inventory.items()
              if name.startswith('largest/') and name != 'largest/replay-inventory.json'}
    require(declared == actual, 'complete raw replay inventory differs')
    roles, snapshots = {}, {}
    for role, source in (('control', CONTROL), ('candidate', FINAL)):
        prefix = f'roles/{role}/'
        declaration = load(prefix + 'artifact-manifest.json')['files']
        actual_role = {name[len('largest/' + prefix):]: value for name, value in inventory.items()
                       if name.startswith('largest/' + prefix) and name != 'largest/' + prefix + 'artifact-manifest.json'}
        require(declaration == actual_role, 'complete original role inventory differs')
        rr = load(prefix + 'role-report.json')
        require(rr['status'] == 'passed' and rr['source_commit'] == source and rr['observer_commit'] == OBSERVER and
                rr['observer_tree'] == TREE and rr['run_id'] == '47068777381' and rr['run_attempt'] == '1' and
                rr['observer_cpp_sha256'] == PROBE_SHA and rr['fixture_sha256'] == HELPER_SHA and rr['fixture_source'] == FINAL and
                rr['native_timing_measured'] is False and rr['original_performance_gate_executed'] is False and
                rr['original_native_budget_seconds'] == 600 and rr['functional_process_wall_timeout_seconds'] == 3600,
                'role source, apparatus or distinct functional scope differs')
        bound = load(prefix + 'source-inputs.json')
        for staged_role, ref in (('control', CONTROL), ('candidate', FINAL)):
            inputs = delivery_contract.committed_inputs(ROOT, ref)
            identity = bound[staged_role]
            require(identity['commit'] == ref and identity['dirty'] is False and identity['inputs'] == inputs and
                    identity['native_inputs_sha256'] == sha(json.dumps(inputs, sort_keys=True).encode()),
                    'complete staged native input inventory differs')
            for name, expected in inputs.items():
                require(sha(read(prefix + 'sources/' + staged_role + '/' + name)) == expected, 'actual staged input differs')
        require(sha(read(prefix + 'sources/' + role + '/' + PROBE)) == PROBE_SHA and
                sha(read(prefix + 'sources/' + role + '/' + HELPER)) == HELPER_SHA, 'compiled observer/recipe differs')
        build = load(prefix + f'build/{role}/build.json')
        require(build['source'] == bound[role] and build['sanitizers'] is False and len(build['processes']) == 5 and
                build['flags'] == ['-std=c++20', '-O2', '-g0', '-pthread', '-Inative/include', '-Wall', '-Wextra'],
                'original normal build configuration differs')
        require(sha(read(prefix + f'build/{role}/large_forest_literal')) == rr['binary_sha256'] == build['binary_sha256'],
                'actual native executable differs')
        for process in build['processes']:
            require(process['returncode'] == 0 and sha(read(prefix + f'build/{role}/' + Path(process['log']).name)) ==
                    process['log_sha256'], 'compiler process or raw log differs')
        process = load(prefix + 'execution/process.json')
        require(process == rr['process'] and process['status'] == 'passed' and process['returncode'] == 0 and
                process['exit_kind'] == 'natural' and process['wall_timeout_seconds'] == 3600 and
                Path(process['command'][0]).parts[-2:] == (role, 'large_forest_literal'), 'complete native execution differs')
        for name in ('stdout.log', 'stderr.log'):
            value = read(prefix + 'execution/' + name)
            require(len(value) == process[name]['bytes'] and sha(value) == process[name]['sha256'], 'native log differs')
        require(read(prefix + 'execution/stderr.log') == b'' and
                b'LARGE_FOREST_LITERAL_PASS ticks=32768 workers=1 checkpoints=13' in read(prefix + 'execution/stdout.log'),
                'natural completion trailer absent or native diagnostics present')
        native = load(prefix + 'captures/summary.json')
        require(native == rr['native_summary'] and native['completed_original_ticks'] == 32768 and
                native['checkpoints'] == POINTS and native['configured_workers'] == native['observed_workers'] == 1 and
                native['final_flora'] == 812661 and native['native_timing_measured'] is False, 'original native population incomplete')
        snapshots[role] = load(prefix + 'snapshot-manifest.json')['snapshots']
        require(set(snapshots[role]) == {f'captures/tick-{t}.{suffix}' for t in POINTS for suffix in ('cells', 'cyps')},
                'literal checkpoint population differs')
        roles[role] = {'source': source, 'binary_sha256': build['binary_sha256'], 'native_inputs': len(bound[role]['inputs']),
                       'process': process, 'native_summary': native, 'compiler': build['compiler']}
    literal = []
    for name in sorted(snapshots['control']):
        a, b = snapshots['control'][name], snapshots['candidate'][name]
        an, bn = 'largest/roles/control/' + a['gzip_path'], 'largest/roles/candidate/' + b['gzip_path']
        require(inventory[an] == {'bytes': a['gzip_bytes'], 'sha256': a['gzip_sha256']} and
                inventory[bn] == {'bytes': b['gzip_bytes'], 'sha256': b['gzip_sha256']}, 'sealed checkpoint custody differs')
        h, size, header = hashlib.sha256(), 0, b''
        with z.open(an) as za, z.open(bn) as zb, gzip.GzipFile(fileobj=za) as left, gzip.GzipFile(fileobj=zb) as right:
            while True:
                x, y = left.read(1024 * 1024), right.read(1024 * 1024)
                require(x == y, 'literal native bytes differ: ' + name)
                if not x:
                    break
                if not header:
                    header = x[:38]
                h.update(x); size += len(x)
        require(size == a['bytes'] == b['bytes'] and h.hexdigest() == a['sha256'] == b['sha256'], 'logical checkpoint identity differs')
        if name.endswith('.cells'):
            require(header[:6] == b'CYMF1\0' and struct.unpack('<4q', header[6:]) == (0, 0, 8192, 1024) and
                    size == 38 + 8388608 * 6, 'full dense tuple extent differs')
        else:
            require(header[:4] == b'CYPS', 'supported save format differs')
        literal.append({'path': name, 'bytes': size, 'sha256': h.hexdigest(), 'literal_equal': True})
    left, right = 'roles/control/captures/', 'roles/candidate/captures/'
    require(read(left + 'seed-recipe.rects') == read(right + 'seed-recipe.rects'), 'authored recipe differs')
    states, censuses, restore = [], [], {}
    for tick in POINTS:
        state = load(left + f'tick-{tick}.state.json')
        require(state == load(right + f'tick-{tick}.state.json') and state['tick'] == tick and
                state['dense_tuple_cells'] == 8388608, 'complete state/physical hash differs')
        ca, cb = load(left + f'tick-{tick}.census.json'), load(right + f'tick-{tick}.census.json')
        for value in (ca, cb):
            for key in ('owned_storage_estimate_bytes', 'reservation_estimate_bytes'):
                del value[key]
        require(ca == cb and ca['tick'] == tick, 'biological census differs')
        states.append(state); censuses.append(ca)
    work = read(left + 'ticks.csv')
    require(work == read(right + 'ticks.csv') and work.endswith(b'\n'), 'complete semantic work differs')
    reader = csv.DictReader(io.StringIO(work.decode()))
    require(reader.fieldnames == FIELDS, 'work schema differs')
    rows = list(reader)
    require(len(rows) == 32768 and all(set(v) == set(FIELDS) and all(re.fullmatch(r'[0-9]+', x or '') for x in v.values())
                                     for v in rows), 'malformed or incomplete original work rows')
    require([int(v['tick']) for v in rows] == list(range(1, 32769)) and all(v['native_ns'] == '0' for v in rows) and
            max(int(v['observed_workers']) for v in rows) == 1, 'original semantic window or untimed scope differs')
    for role in ('control', 'candidate'):
        value = load(f'roles/{role}/captures/post-window-replay.json')
        require(value['continuation_ticks'] == 64 and value['initial_physical_equal'] is True and
                value['continued_physical_equal'] is True, 'supported Restore or continuation differs')
        restore[role] = value
    comparison = load('comparison/summary.json')
    require(comparison['status'] == 'passed' and comparison['literal_pairs'] == 26 and
            comparison['literal_checkpoints'] == literal and comparison['state_checkpoints'] == states and
            comparison['semantic_censuses'] == censuses, 'original independent comparison receipt differs')
    cpu = next(line.split(':', 1)[1].strip() for line in read('cpuinfo.txt').decode().splitlines() if line.startswith('model name'))
    result = {'schema': 'cybersand.material-closure-003.independent-largest-functional-review.v1', 'status': 'passed',
              'source_commit': FINAL, 'observer_commit': OBSERVER, 'observer_tree': TREE, 'run_id': 47068777381, 'run_attempt': 1,
              'artifact_id': ARTIFACT, 'artifact_bytes': len(raw), 'artifact_sha256': ARCHIVE_SHA, 'raw_members': len(inventory),
              'expanded_archive_bytes': sum(i['bytes'] for i in inventory.values()), 'cpu': cpu, 'roles': roles,
              'literal_pairs': literal, 'logical_bytes_compared': sum(p['bytes'] for p in literal),
              'full_semantic_work_rows': len(rows), 'raw_work_sha256': sha(work), 'states': states, 'biological_censuses': censuses,
              'post_restore': restore, 'original_600_second_performance_requirement_executed': False,
              'native_timing_measured': False, 'physical_owner_acceptance': False,
              'scope': 'Actual final-source original full largest-world functional and supported Restore population; separate 3600-wall budget'}
    args.output_directory.mkdir(parents=True, exist_ok=True)
    write(f'largest-{ARTIFACT}-raw-members.json', inventory)
    write(f'largest-{ARTIFACT}-independent-review.json', result)
    if args.retain_original_archive:
        packed = lzma.compress(raw, preset=9)
        require(lzma.decompress(packed) == raw, 'retained original ZIP lossless round-trip failed')
        parts = []
        for index, start in enumerate(range(0, len(packed), 4194304), 1):
            payload = packed[start:start + 4194304]
            name = f'largest-{ARTIFACT}.zip.xz.part-{index:04d}'
            (args.output_directory / name).write_bytes(payload)
            parts.append({'path': name, 'bytes': len(payload), 'sha256': sha(payload)})
        require(b''.join((args.output_directory / p['path']).read_bytes() for p in parts) == packed, 'retained segmented stream differs')
        write(f'largest-{ARTIFACT}.zip.xz.parts.json', {'original_archive_bytes': len(raw), 'original_archive_sha256': ARCHIVE_SHA,
              'encoding': 'Concatenate parts in order, XZ-decompress to the unchanged original GitHub ZIP',
              'compressed_bytes': len(packed), 'compressed_sha256': sha(packed), 'parts': parts, 'round_trip_verified': True})
    print(json.dumps({'status': 'passed', 'literal_pairs': 26, 'work_rows': 32768, 'cpu': cpu,
                      'artifact_sha256': ARCHIVE_SHA, 'logical_bytes_compared': result['logical_bytes_compared']}))


if __name__ == '__main__':
    main()
