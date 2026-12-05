#!/usr/bin/env python3
"""Build source-matched native probes; keep every original result and capture."""
from __future__ import annotations
import argparse
import hashlib
import json
import platform
import subprocess
import struct
import zlib
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCES = ['world', 'material_rules', 'scheduler_geometry', 'settled_world_discovery']
TESTS = ['test_megaflora_woody_planner', 'test_megaflora_colony_plans',
         'test_megaflora_fungal_planner', 'test_megaflora', 'test_megaflora_woody',
         'test_megaflora_colonies', 'test_megaflora_fungal', 'test_material_renaissance_living',
         'material_renaissance002_living_tests']
# White-box probes that include world.cpp must not link a second World object.
# Successor entry points declare their additions without changing old probes.
EMBEDDED_WORLD_TESTS = set()


def retain_pngs(directory):
    """Losslessly encode the native RGB captures without an image dependency."""
    records = {}
    for source in sorted(directory.rglob('*.ppm')):
        raw = source.read_bytes()
        magic, extent, maximum, pixels = raw.split(b'\n', 3)
        width, height = map(int, extent.split())
        if magic != b'P6' or maximum != b'255' or len(pixels) != width * height * 3:
            raise ValueError('invalid native capture: ' + str(source))
        def chunk(kind, content):
            return (struct.pack('>I', len(content)) + kind + content +
                    struct.pack('>I', zlib.crc32(kind + content) & 0xffffffff))
        rows = b''.join(b'\0' + pixels[y*width*3:(y+1)*width*3] for y in range(height))
        png = (b'\x89PNG\r\n\x1a\n' +
               chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 2, 0, 0, 0)) +
               chunk(b'IDAT', zlib.compress(rows)) + chunk(b'IEND', b''))
        output = source.with_suffix('.png')
        output.write_bytes(png)
        records[str(output.relative_to(directory))] = hashlib.sha256(png).hexdigest()
    return records


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--compiler', default='g++')
    parser.add_argument('--output', type=Path, default=Path('build/megaflora-qualified'))
    parser.add_argument('--evidence', type=Path, default=Path('evidence/megaflora'))
    parser.add_argument('--sanitizers', action='store_true')
    parser.add_argument('--verify-local-reads', action='store_true')
    parser.add_argument('--scale-profile', choices=('none', 'specimen', 'landscape', 'stress', 'all', 'botanical'), default='none')
    parser.add_argument('--scale-seconds', type=float, default=180.0,
                        help='native tick-time budget per case; incomplete cases remain failures')
    args = parser.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    args.evidence.mkdir(parents=True, exist_ok=True)
    msvc = Path(args.compiler).name.lower() in ('cl', 'cl.exe')
    identity = subprocess.run([args.compiler] if msvc else [args.compiler, '--version'],
                              text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    receipt = {'source': subprocess.check_output(['git', 'rev-parse', 'HEAD'], cwd=ROOT, text=True).strip(),
               'source_tree': subprocess.check_output(['git', 'rev-parse', 'HEAD^{tree}'], cwd=ROOT, text=True).strip(),
               'tracked_source_dirty': bool(subprocess.check_output(['git', 'status', '--porcelain', '--untracked-files=no'], cwd=ROOT, text=True).strip()),
               'platform': platform.platform(), 'compiler': args.compiler,
               'compiler_identity': identity.stdout, 'sanitizers': args.sanitizers,
               'verify_local_reads': args.verify_local_reads,
               'scale_profile': args.scale_profile, 'scale_seconds_per_case': args.scale_seconds,
               'inputs': {}, 'binaries': {}, 'processes': [], 'status': 'RUNNING'}
    for tree in ('native/include', 'native/src', 'native/tests', 'native/bench', 'godot/native_extension', 'tools/megaflora', 'tools/megaflora002'):
        for file in sorted((ROOT / tree).rglob('*')):
            if file.is_file() and file.suffix in ('.hpp', '.cpp', '.inc', '.h', '.py'):
                receipt['inputs'][str(file.relative_to(ROOT))] = hashlib.sha256(file.read_bytes()).hexdigest()

    def save():
        (args.evidence / 'receipt.json').write_text(json.dumps(receipt, indent=2) + '\n')

    def run(label, command, timeout=420):
        start = time.monotonic()
        row = {'name': label, 'command': list(map(str, command)), 'timeout_seconds': timeout}
        receipt['processes'].append(row)
        save()
        log_path = args.evidence / (label + '.log')
        try:
            with log_path.open('w') as log:
                result = subprocess.run(list(map(str, command)), cwd=ROOT, stdout=log,
                                        stderr=subprocess.STDOUT, timeout=timeout)
            row['returncode'] = result.returncode
        except subprocess.TimeoutExpired:
            row.update(returncode=124, timeout=True)
        row['seconds'] = time.monotonic() - start
        row['log_sha256'] = hashlib.sha256(log_path.read_bytes()).hexdigest()
        save()
        print(label, row['returncode'], flush=True)
        if row['returncode']:
            print(log_path.read_text(errors='replace')[-16000:], flush=True)
        return row['returncode'] == 0

    try:
        if receipt['tracked_source_dirty']:
            raise RuntimeError('source checkout is dirty before qualification')
        flags = (['/nologo', '/std:c++20', '/EHsc', '/O2', '/bigobj', '/DNOMINMAX', '/Inative/include']
                 if msvc else ['-std=c++20', '-O2', '-g0', '-pthread', '-Inative/include', '-Wall', '-Wextra'])
        if args.sanitizers:
            if msvc:
                raise ValueError('sanitizer lane uses GCC')
            flags = [flag for flag in flags if flag != '-O2'] + ['-O1', '-fsanitize=address,undefined', '-fno-omit-frame-pointer']
        objects = []
        for name in SOURCES:
            obj = args.output / (name + ('.obj' if msvc else '.o'))
            objects.append(obj)
            if not run('build-' + name, [args.compiler, *flags, '/c' if msvc else '-c',
                        'native/src/' + name + '.cpp', *(['/Fo' + str(obj)] if msvc else ['-o', obj])]):
                raise RuntimeError('shared native build failed: ' + name)
        passed = True
        for name in TESTS:
            exe = args.output / (name + ('.exe' if msvc else ''))
            test_objects = objects[1:] if name in EMBEDDED_WORLD_TESTS else objects
            linked = run('link-' + name, [args.compiler, *flags, 'native/tests/' + name + '.cpp',
                         *test_objects, *(['/Fe' + str(exe)] if msvc else ['-o', exe])])
            if linked:
                receipt['binaries'][name] = hashlib.sha256(exe.read_bytes()).hexdigest()
                passed = run('run-' + name, [exe.resolve(), args.evidence / name], timeout=600) and passed
            else:
                passed = False
        if args.verify_local_reads:
            obj = args.output / ('world-verified' + ('.obj' if msvc else '.o'))
            verify_flags = [*flags, '/DCYBERSAND_VERIFY_LOCAL_NEIGHBOUR' if msvc else '-DCYBERSAND_VERIFY_LOCAL_NEIGHBOUR']
            built = run('build-world-verified', [args.compiler, *verify_flags, '/c' if msvc else '-c',
                        'native/src/world.cpp', *(['/Fo' + str(obj)] if msvc else ['-o', obj])])
            exe = args.output / ('test-megaflora-verified' + ('.exe' if msvc else ''))
            if built:
                built = run('link-megaflora-verified', [args.compiler, *verify_flags, 'native/tests/test_megaflora.cpp',
                            obj, *objects[1:], *(['/Fe' + str(exe)] if msvc else ['-o', exe])])
            if built:
                receipt['binaries']['test-megaflora-verified'] = hashlib.sha256(exe.read_bytes()).hexdigest()
                passed = run('run-megaflora-verified', [exe.resolve(), args.evidence / 'verified-local-reads']) and passed
            else:
                passed = False
        for name in ('megaflora_gallery', 'megaflora_scale'):
            exe = args.output / (name + ('.exe' if msvc else ''))
            linked = run('link-' + name, [args.compiler, *flags, 'native/bench/' + name + '.cpp',
                         *objects, *(['/Fe' + str(exe)] if msvc else ['-o', exe])])
            passed = linked and passed
            if linked:
                receipt['binaries'][name] = hashlib.sha256(exe.read_bytes()).hexdigest()
                if name == 'megaflora_scale' and args.scale_profile != 'none':
                    passed = run('run-megaflora-scale-' + args.scale_profile,
                                 [exe.resolve(), args.evidence / 'scale', '--profile', args.scale_profile,
                                  '--seconds', args.scale_seconds, '--source-label', receipt['source']],
                                 timeout=9000 if args.scale_profile == 'botanical' else 1500) and passed
                    if args.scale_profile == 'all':
                        observed_ok = run('run-megaflora-wake-observer',
                                          [exe.resolve(), args.evidence / 'wake-observer', '--case',
                                           'rested-cut-recovery-2048x1024', '--workers', '4', '--observe-wakes',
                                           '--seconds', args.scale_seconds, '--source-label', receipt['source']],
                                          timeout=420)
                        passed = observed_ok and passed
                        if observed_ok:
                            case = Path('rested-cut-recovery-2048x1024/summary.json')
                            plain = json.loads((args.evidence / 'scale' / case).read_text())
                            observed = json.loads((args.evidence / 'wake-observer' / case).read_text())
                            equal = (plain['completed_window'] and observed['completed_window'] and
                                     plain['content_hash'] == observed['content_hash'] and
                                     observed['observed_workers'] == 4)
                            receipt['wake_observer_parity'] = {
                                'equal_physical_content': equal,
                                'plain_hash': plain['content_hash'], 'observed_hash': observed['content_hash'],
                                'observed_workers': observed['observed_workers'],
                                'block_wakes': observed['block_wakes_excluding_setup'],
                                'block_sleeps': observed['block_sleeps_excluding_setup']}
                            passed = equal and passed
        if not passed:
            raise RuntimeError('one or more probes failed; all available original outcomes retained')
        receipt['status'] = 'PASS'
    except BaseException as error:
        receipt.update(status='FAIL', error=str(error))
        raise
    finally:
        receipt['native_capture_png_sha256'] = retain_pngs(args.evidence)
        save()


if __name__ == '__main__':
    main()
