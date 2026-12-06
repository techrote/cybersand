"""Read the complete original Linux source/native archive without executing native work."""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import io
import json
from pathlib import Path, PurePosixPath
import re
import subprocess
import sys
import tarfile
import zipfile


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ('repository', 'archive', 'output'):
        parser.add_argument('--' + name, type=Path, required=True)
    for name in ('source', 'archive-digest'):
        parser.add_argument('--' + name, required=True)
    for name in ('run-id', 'job-id', 'artifact-id'):
        parser.add_argument('--' + name, type=int, required=True)
    args = parser.parse_args()
    root = args.repository.resolve()
    git = lambda *items: subprocess.check_output(['git', *items], cwd=root)
    frozen = lambda name: git('show', args.source + ':' + name)
    tree = git('rev-parse', args.source + '^{tree}').decode().strip()
    require(sha(args.archive.read_bytes()) == args.archive_digest, 'outer artifact differs from API digest')
    for folder in ('tools/megaflora_performance', 'tools/ci', 'tools/lcb'):
        sys.path.insert(0, str(root / folder))
    import compare
    import delivery_contract as custody
    import mutation_oracle
    import liquid_run_receipt_contract as liquid
    import run_material_audition_qualification as runtime_custody
    dependencies = ['tools/megaflora/qualify.py', 'tools/megaflora002/qualify.py',
                    'tools/material_renaissance/qualification.py', 'tools/material_renaissance_002/qualification.py',
                    'tools/megaflora_performance/compare.py', 'tools/megaflora_performance/delivery_contract.py',
                    'tools/megaflora_performance/mutation_oracle.py', 'tools/ci/run_material_audition_qualification.py',
                    'tools/lcb/liquid_run_receipt_contract.py', 'native/include/cybersand/material.hpp',
                    'native/include/cybersand/interaction_rules.hpp', 'docs/reference/liquid-solver-capability-matrix.json']
    for name in dependencies:
        require((root / name).read_bytes() == frozen(name), 'reader dependency changed: ' + name)
    spec = importlib.util.spec_from_file_location('source008_botanical_population', root / dependencies[1])
    botanical = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(botanical)
    tests = botanical.runner.TESTS
    scopes = ('native/include', 'native/src', 'native/tests', 'native/bench',
              'godot/native_extension', 'tools/megaflora', 'tools/megaflora002')
    with tarfile.open(fileobj=io.BytesIO(git('archive', args.source, *scopes))) as tar:
        source_bytes = {member.name: tar.extractfile(member).read()
                        for member in tar.getmembers() if member.isfile()}
    botanical_inputs = {name: sha(raw) for name, raw in source_bytes.items()
                        if Path(name).suffix in ('.hpp', '.cpp', '.inc', '.h', '.py')}
    native_inputs = {name: sha(raw.replace(b'\r\n', b'\n')) for name, raw in source_bytes.items()
                     if name.startswith(('native/include/', 'native/src/', 'godot/native_extension/'))
                     and Path(name).suffix in runtime_custody.NATIVE_SUFFIXES}
    with zipfile.ZipFile(args.archive) as z:
        names = z.namelist()
        require(len(names) == len(set(names)) and all(not PurePosixPath(n).is_absolute()
                and '..' not in PurePosixPath(n).parts and '\\' not in n for n in names), 'ambiguous archive member')
        read = lambda name: json.loads(z.read(name))
        inventory = {name: {'sha256': sha(z.read(name)), 'bytes': z.getinfo(name).file_size}
                     for name in names if not name.endswith('/')}
        r = read('evidence/botanical-native/receipt.json')
        require(r['source'] == args.source and r['source_tree'] == tree and r['tracked_source_dirty'] is False
                and r['status'] == 'PASS' and r['inputs'] == botanical_inputs, 'botanical source/input identity differs')
        require(r['compiler'] == 'g++-13' and '13.' in r['compiler_identity'].splitlines()[0]
                and r['sanitizers'] is False and r['verify_local_reads'] is True and r['scale_profile'] == 'none',
                'original Linux botanical qualification configuration differs')
        flags = ['-std=c++20', '-O2', '-g0', '-pthread', '-Inative/include', '-Wall', '-Wextra']
        objects = ['build/botanical-native/' + name + '.o' for name in botanical.runner.SOURCES]
        commands = [('build-' + name, ['g++-13', *flags, '-c', 'native/src/' + name + '.cpp', '-o', obj], 420)
                    for name, obj in zip(botanical.runner.SOURCES, objects)]
        recorded_root = PurePosixPath(next(p for p in r['processes'] if p['name'].startswith('run-'))['command'][0]).parents[2]
        for name in tests:
            linked_objects = objects[1:] if name in botanical.runner.EMBEDDED_WORLD_TESTS else objects
            binary = 'build/botanical-native/' + name
            commands += [('link-' + name, ['g++-13', *flags, 'native/tests/' + name + '.cpp', *linked_objects, '-o', binary], 420),
                         ('run-' + name, [str(recorded_root / binary), 'evidence/botanical-native/' + name], 600)]
        verify_flags = flags + ['-DCYBERSAND_VERIFY_LOCAL_NEIGHBOUR']
        verified = 'build/botanical-native/test-megaflora-verified'
        commands += [('build-world-verified', ['g++-13', *verify_flags, '-c', 'native/src/world.cpp', '-o', 'build/botanical-native/world-verified.o'], 420),
                     ('link-megaflora-verified', ['g++-13', *verify_flags, 'native/tests/test_megaflora.cpp', 'build/botanical-native/world-verified.o', *objects[1:], '-o', verified], 420),
                     ('run-megaflora-verified', [str(recorded_root / verified), 'evidence/botanical-native/verified-local-reads'], 420)]
        for name in ('megaflora_gallery', 'megaflora_scale'):
            commands.append(('link-' + name, ['g++-13', *flags, 'native/bench/' + name + '.cpp', *objects, '-o', 'build/botanical-native/' + name], 420))
        require(len(r['processes']) == len(commands), 'botanical native population changed')
        for process, (name, command, limit) in zip(r['processes'], commands):
            require(process['name'] == name and process['command'] == command and process['returncode'] == 0
                    and not process.get('timeout') and process['timeout_seconds'] == limit
                    and sha(z.read('evidence/botanical-native/' + name + '.log')) == process['log_sha256'],
                    'botanical original command/log/watchdog differs: ' + name)
        require(set(r['binaries']) == set(tests) | {'test-megaflora-verified', 'megaflora_gallery', 'megaflora_scale'},
                'botanical binary identity population differs')
        for name, digest in r['native_capture_png_sha256'].items():
            require(sha(z.read('evidence/botanical-native/' + name)) == digest, 'native capture bytes changed')
        botanical_binary_payloads = [name for name in r['binaries'] if 'build/botanical-native/' + name in names]
        require(not botanical_binary_payloads, 'unexpected binary payload contract; review explicitly')
        renaissance_tests = ('test_material_renaissance_quality', 'test_material_renaissance_exotic',
                            'test_material_renaissance_living', 'test_material_renaissance_persistence',
                            'material_renaissance002_artistic_tests', 'material_renaissance002_living_tests')
        renaissance = []
        for sanitized, label in ((False, 'native'), (True, 'sanitized')):
            base = 'build/renaissance-' + label + '/'
            evidence = 'evidence/' + label + '/'
            build = read(base + 'native-build.json'); executed = read(evidence + 'native-execution.json')
            require(build['source_commit'] == executed['source_commit'] == args.source
                    and build['source_tree'] == executed['source_tree'] == tree
                    and build['status'] == 'built-not-executed' and executed['status'] == 'passed'
                    and build['platform'] == executed['platform'] == 'linux' and build['sanitizers'] is sanitized
                    and build['native_inputs'] == native_inputs and '13.' in build['compiler_version'].splitlines()[0]
                    and executed['build_sha256'] == sha(z.read(base + 'native-build.json')), 'Renaissance input/source identity differs')
            require([x['name'] for x in build['tests']] == [x['name'] for x in executed['tests']] == list(renaissance_tests),
                    'Renaissance six-test population differs')
            for item, process in zip(build['tests'], executed['tests']):
                name = item['name']; source = 'native/tests/' + name + '.cpp'
                flags = ['-std=c++20', '-O1', '-Wall', '-Wextra', '-Wpedantic', '-pthread', '-I', str(recorded_root / 'native/include')]
                if sanitized: flags += ['-g', '-fno-omit-frame-pointer', '-fsanitize=address,undefined']
                linked = [str(recorded_root / source)] + [str(recorded_root / ('native/src/' + s + '.cpp'))
                           for s in ('material_rules', 'scheduler_geometry', 'settled_world_discovery')]
                if b'#include "../src/world.cpp"' not in source_bytes[source]: linked.append(str(recorded_root / 'native/src/world.cpp'))
                binary = str(recorded_root / (base + name)); command = ['/usr/bin/g++-13', *flags, *linked, '-o', binary]
                require(item['build']['command'] == command and item['source_sha256'] == sha(source_bytes[source])
                        and item['binary'] == name and process['command'] == [binary]
                        and process['binary_sha256'] == item['binary_sha256'], 'Renaissance command/binary identity differs')
                for receipt, prefix, suffix, limit in ((item['build'], base, '.build', 900), (process, evidence, '', 1200)):
                    require(receipt['status'] == 'passed' and receipt['exit_code'] == 0 and receipt['timeout_seconds'] == limit
                            and {k: v for k, v in receipt.items() if k not in ('name', 'binary_sha256')} == read(prefix + name + suffix + '.receipt.json')
                            and receipt['log_sha256'] == sha(z.read(prefix + name + suffix + '.log')), 'Renaissance retained receipt differs')
            for name, digest in executed['files_sha256'].items(): require(sha(z.read(evidence + name)) == digest, 'Renaissance payload changed')
            renaissance.append({'sanitizers': sanitized, 'native_processes': 6, 'native_input_files': len(native_inputs),
                                'binary_bytes_retained': False, 'binary_identity_scope': 'authenticated producer build and execution receipts'})
        pre = 'evidence/botanical-mutation-oracle/'
        m = read(pre + 'report.json'); source = m['source']; build = m['build']; execution = m['execution']
        require(m['status'] == 'passed' and m['requested_source'] == source['commit'] == args.source and source['dirty'] is False
                and source['inputs'] == custody.committed_inputs(root, args.source) and build['source'] == source,
                'mutation source/input mismatch')
        for name, digest in source['inputs'].items(): require(sha(z.read(pre + 'sources/candidate/' + name)) == digest, 'mutation compiled source bytes differ')
        require(source['apparatus_sha256'] == sha(z.read(pre + 'sources/candidate/' + source['apparatus'])) == sha(frozen(source['apparatus'])), 'mutation apparatus differs')
        for name, digest in source['qualification_tools_sha256'].items(): require(sha(frozen(name)) == digest, 'mutation helper differs')
        require(build['flags'] == compare.compiler_flags(False, False, list(mutation_oracle.DEFINES))
                and len(build['processes']) == 5 and all(custody.successful(p) for p in build['processes']), 'mutation compilation differs')
        binary = build['processes'][-1]['command'][-1]
        output = PurePosixPath(binary).parent
        objects = [str(output / (name + '.o')) for name in compare.CORE]
        expected_mutation_commands = [['/usr/bin/g++-13', *build['flags'], '-c', 'native/src/' + name + '.cpp', '-o', obj]
                                      for name, obj in zip(compare.CORE, objects)]
        expected_mutation_commands.append(['/usr/bin/g++-13', *build['flags'], source['apparatus'], *objects, '-o', binary])
        require([p['command'] for p in build['processes']] == expected_mutation_commands,
                'mutation complete compiler arguments differ')
        for process in build['processes']:
            require(process['timeout_seconds'] == 1800
                    and sha(z.read(pre + 'build/candidate/' + PurePosixPath(process['log']).name)) == process['log_sha256'], 'mutation build log differs')
        require(execution['command'] == [binary] and execution['returncode'] == 0
                and not execution.get('timed_out', False)
                and execution['timeout_seconds'] == m['native_timeout_seconds'] == 1200
                and sha(z.read(pre + 'build/candidate/' + PurePosixPath(binary).name)) == build['binary_sha256'], 'mutation executed binary differs')
        log = z.read(pre + 'execution.log'); require(sha(log) == execution['log_sha256'], 'mutation execution log differs')
        coverage = mutation_oracle.inspect_log(log.decode()); require(coverage == m['coverage'], 'mutation original coverage differs')
        python_guards = {}
        for name in names:
            if not (name.startswith('evidence/') and name.count('/') == 1 and name.endswith('.log')): continue
            text = z.read(name).decode()
            count = re.search(r'Ran (\d+) tests? in [0-9.]+s\s+OK\s*\Z', text)
            if count: python_guards[name] = int(count[1])
        expected_logs = ('convergence-admission-tests', 'legacy-guard-tests', 'capability-guard-tests', 'successor-guard-tests',
                         'laboratory-successor-guards', 'fallback-successor-guards', 'gallery-delivery-guards',
                         'gallery-performance-custody', 'inertial-parameter-tests', 'liquid-receipt-guards',
                         'performance-guard-tests', 'delivery-guards', 'portable-clone-guards', 'texture-import-guards',
                         'publication-guards', 'materials-lab-source', 'current-catalogue-tests', 'botanical-delivery-guards',
                         'botanical-performance-guards', 'optimisation-apparatus-tests')
        require(set(python_guards) == {'evidence/' + name + '.log' for name in expected_logs}, 'original Python guard population incomplete')
        core = z.read('evidence/core-execution.log').decode()
        require(core.endswith('192 tests passed\n') and len(re.findall(r'^\[pass\]', core, re.M)) == 192
                and '[fail]' not in core, 'full original core population incomplete')
        markers = {'native-work-profile.log': r'NATIVE_WORK_PROFILE PASS checks=(\d+) profile_bytes=176',
                   'epoch-certificate.log': r'EPOCH_CERTIFICATE PASS checks=(\d+)',
                   'epoch-certificate-sanitized.log': r'EPOCH_CERTIFICATE PASS checks=(\d+)',
                   'botanical-residency-sanitized.log': r'PASS (\d+) checks'}
        standalone = {}
        for name, pattern in markers.items():
            text = z.read('evidence/' + name).decode(); matched = re.search(pattern + r'\s*\Z', text)
            require(matched and not re.search(r'ERROR: (AddressSanitizer|LeakSanitizer)|runtime error:', text), 'native/sanitizer terminal result missing')
            standalone[name] = {'checks': int(matched[1]), 'log_sha256': sha(z.read('evidence/' + name))}
        require(z.read('evidence/census-disabled.log') == b'MEGAFLORA_WORK_CENSUS PASS enabled=0 evaluated_updates=0\n'
                and z.read('evidence/census-enabled.log') == b'MEGAFLORA_WORK_CENSUS PASS enabled=1 aggregation=4x10000 overflow=detected fixed_bytes=152\n', 'census controls differ')
        liquid_identity = liquid.current_identities()
        require({PurePosixPath(name).stem for name in names if name.startswith('evidence/liquid-receipts/')
                 and name.endswith('.bin')} == set(liquid.CASES), 'liquid receipt population changed')
        for case in liquid.CASES:
            expected = liquid.canonical(case, liquid_identity, liquid.CURRENT_LIQUIDS, liquid.CURRENT_PHYSICAL_FACTS)
            require(z.read('evidence/liquid-receipts/' + case + '.bin') == expected, 'liquid native receipt bytes differ: ' + case)
        provider = read('evidence/provider-policy.json'); require(provider['status'] == 'passed' and not provider['errors'], 'provider policy failed')
        compatibility = read('evidence/compatibility.json')
        require(compatibility['identity_successor']['existing_cell_bytes'] == 8 and compatibility['identity_successor']['additional_cell_bytes'] == 0
                and compatibility['identity_successor']['invalid_id'] == 10, 'cell/identity compatibility changed')
        result = {'schema': 'cybersand.megaflora008.independent-original-source-native-review.v1', 'status': 'passed',
                  'source_commit': args.source, 'source_tree': tree, 'run_id': args.run_id, 'run_attempt': 1,
                  'job_id': args.job_id, 'artifact_id': args.artifact_id, 'archive_sha256': args.archive_digest,
                  'archive_bytes': args.archive.stat().st_size, 'independent_reader_sha256': sha(Path(__file__).read_bytes()),
                  'reader_dependencies': {name: sha(frozen(name)) for name in dependencies},
                  'python_guard_tests': python_guards, 'core_native_tests': 192,
                  'renaissance_native_suites': renaissance, 'botanical_native_tests': list(tests),
                  'botanical_native_processes': len(commands), 'botanical_native_input_files': len(botanical_inputs),
                  'botanical_unit_and_verified_read_executions': 20, 'botanical_native_captures_rehashed': len(r['native_capture_png_sha256']),
                  'botanical_unit_binary_bytes_retained': False, 'botanical_unit_executable_identity_scope': 'authenticated producer build and execution receipts',
                  'mutation_actual_sources_and_binary_bytes_rehashed': True, 'mutation_coverage': coverage,
                  'standalone_native_and_sanitizer_guards': standalone, 'native_liquid_receipt_pairs': len(liquid.CASES),
                  'residency_asan_allocation_fault_scope': 'ASan-intercepted allocation-fault subcases remain explicitly unsupported; normal native fault controls remain separate.',
                  'raw_member_inventory': inventory, 'native_execution_repeated_by_reader': False,
                  'graphical_or_performance_admission_claimed': False, 'physical_owner_acceptance': False}
        require(not args.output.exists(), 'choose a new immutable review output')
        args.output.write_text(json.dumps(result, indent=2) + '\n')
        print('passed', len(python_guards), 'Python suites;', len(commands), 'botanical process receipts;', len(inventory), 'raw members')


if __name__ == '__main__':
    main()
