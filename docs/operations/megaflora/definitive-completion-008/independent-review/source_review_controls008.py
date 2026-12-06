"""Adversarially exercise the source-archive reader using retained actual evidence."""
import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import zipfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ('repository', 'archive', 'output'):
        parser.add_argument('--' + key, type=Path, required=True)
    parser.add_argument('--source', required=True)
    for key in ('run-id', 'job-id', 'artifact-id'):
        parser.add_argument('--' + key, type=int, required=True)
    args = parser.parse_args()
    reader = Path(__file__).with_name('reduce-source008.py')
    with zipfile.ZipFile(args.archive) as archive:
        original = {name: archive.read(name) for name in archive.namelist()}
    cases = ('wrong-source', 'missing-native-process', 'missing-native-log', 'wrong-compiled-source',
             'wrong-core-population', 'changed-liquid-byte', 'forged-mutation-coverage', 'changed-mutation-binary')
    expected_refusals = {
        'wrong-source': 'botanical source/input identity differs',
        'missing-native-process': 'botanical native population changed',
        'missing-native-log': 'evidence/botanical-native/run-test_material_convergence_prepared.log',
        'wrong-compiled-source': 'Renaissance input/source identity differs',
        'wrong-core-population': 'full original core population incomplete',
        'changed-liquid-byte': 'liquid native receipt bytes differ: controlled_native_scope',
        'forged-mutation-coverage': 'mutation original coverage differs',
        'changed-mutation-binary': 'mutation executed binary differs',
    }
    results = []
    with tempfile.TemporaryDirectory(prefix='megaflora008-source-negative-') as directory:
        directory = Path(directory)
        for name in cases:
            payload = dict(original)
            def edit(member, callback):
                value = json.loads(payload[member]); callback(value)
                payload[member] = (json.dumps(value, indent=2) + '\n').encode()
            if name == 'wrong-source':
                edit('evidence/botanical-native/receipt.json', lambda value: value.update(source='f' * 40))
            if name == 'missing-native-process':
                edit('evidence/botanical-native/receipt.json', lambda value: value['processes'].pop())
            if name == 'missing-native-log':
                del payload['evidence/botanical-native/run-test_material_convergence_prepared.log']
            if name == 'wrong-compiled-source':
                edit('build/renaissance-native/native-build.json', lambda value: value['native_inputs'].update({'native/src/world.cpp': '0' * 64}))
            if name == 'wrong-core-population':
                payload['evidence/core-execution.log'] = payload['evidence/core-execution.log'].replace(b'192 tests passed', b'191 tests passed')
            if name == 'changed-liquid-byte':
                member = 'evidence/liquid-receipts/controlled_native_scope.bin'
                raw = payload[member]; payload[member] = raw[:-1] + bytes([raw[-1] ^ 1])
            if name == 'forged-mutation-coverage':
                edit('evidence/botanical-mutation-oracle/report.json', lambda value: value['coverage'].update(checks=value['coverage']['checks'] + 1))
            if name == 'changed-mutation-binary':
                report = json.loads(payload['evidence/botanical-mutation-oracle/report.json'])
                member = 'evidence/botanical-mutation-oracle/build/candidate/' + Path(report['execution']['command'][0]).name
                raw = payload[member]; payload[member] = raw[:-1] + bytes([raw[-1] ^ 1])
            fixture = directory / (name + '.zip')
            with zipfile.ZipFile(fixture, 'w', compression=zipfile.ZIP_DEFLATED) as archive:
                for member, raw in payload.items(): archive.writestr(member, raw)
            digest = hashlib.sha256(fixture.read_bytes()).hexdigest()
            output = directory / (name + '.json')
            command = [sys.executable, str(reader), '--repository', str(args.repository), '--archive', str(fixture),
                       '--source', args.source, '--run-id', str(args.run_id), '--job-id', str(args.job_id),
                       '--artifact-id', str(args.artifact_id), '--archive-digest', digest, '--output', str(output)]
            process = subprocess.run(command, capture_output=True, text=True, timeout=60)
            if process.returncode == 0 or output.exists() or expected_refusals[name] not in process.stderr:
                raise ValueError('altered actual evidence was admitted: ' + name)
            results.append({'case': name, 'fixture_sha256': digest, 'returncode': process.returncode,
                            'refusal': process.stderr.strip().splitlines()[-1], 'pass_receipt_created': False})
    report = {'schema': 'cybersand.megaflora008.source-archive-negative-controls.v1', 'status': 'passed',
              'source_commit': args.source, 'run_id': args.run_id, 'artifact_id': args.artifact_id,
              'actual_archive_sha256': hashlib.sha256(args.archive.read_bytes()).hexdigest(),
              'reader_sha256': hashlib.sha256(reader.read_bytes()).hexdigest(),
              'control_apparatus_sha256': hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
              'tests': results, 'native_execution_repeated': False,
              'scope': 'Every altered ZIP receives its own declared outer digest so the original interior source/population/byte checks must refuse it.'}
    if args.output.exists(): raise ValueError('preserve prior control receipts')
    args.output.write_text(json.dumps(report, indent=2) + '\n')
    print('passed', len(results), 'actual-evidence negative controls')


if __name__ == '__main__':
    main()
