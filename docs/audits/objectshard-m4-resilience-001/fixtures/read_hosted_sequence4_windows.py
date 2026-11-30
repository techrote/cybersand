"""Independent, read-only replay of hosted Windows focused evidence.

This does not execute Godot or grant new physical qualification. It authenticates
original logs/semantic receipts/raw payloads and binds their input identities to
the immutable published Git tree without importing the production verifier.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess

APP = 'ecc9ed6f2aef8e171b1d36ddcad678080f9470db'
TREE = '2f21941900c9d7b2af7020949005ebf201fb4c45'
DLL = 'b35a6104c413db8afea625600f93692c684cadca81fbec6e0157ff34282760d7'
RAPIER = 'b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7'
REPO = None
NAMES = ['test_object_shard_m4_' + x for x in (
    'constraint_bridge', 'motion_recovery', 'completed_sample', 'resilience_fire',
    'resilience', 'coupled_recovery', 'small_fragment_chain',
    'sparse_parent_motion', 'same_world_physical_chain', 'disabled_input')]
SCHEMAS = [
    'objectshard-m4-constraint-bridge-v1', 'objectshard-m4-motion-recovery-protocol-v1',
    'objectshard-m4-completed-sample-v1', 'objectshard-m4-resilience-fire-v1',
    'objectshard-m4-resilience-workbench-v1', 'objectshard-m4-coupled-recovery-v1',
    'objectshard-m4-small-fragment-native-chain-v1', 'objectshard-m4-sparse-parent-motion-v1',
    'objectshard-m4-sameworld-rapier-physical-chain-v1', 'objectshard-m4-disabled-input-v1']
ERROR = re.compile(r'(?mi)^\s*(?:SCRIPT ERROR:|ERROR:|SKIP\b)|\bskipped\b')

def sha(raw): return hashlib.sha256(raw).hexdigest()
def file_sha(path):
    with path.open('rb') as stream: return hashlib.file_digest(stream, 'sha256').hexdigest()
def git(*argv): return subprocess.check_output(['git', '-C', str(REPO), *argv])
def canonical(value): return (json.dumps(value, indent=2, sort_keys=True, ensure_ascii=False) + '\n').encode()

def review(folder):
    record_path = folder / 'FOCUSED-QUALIFICATION.json'
    record = json.loads(record_path.read_bytes())
    assert record['schema'] == 'objectshard-m4-resilience-focused-qualification-v1'
    assert record['status'] == 'passed' and record['failures'] == []
    assert record['platform'] == 'windows' and record['rendered'] is True
    assert record['engine_sha256'] in (
        'b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8',
        'd8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c')
    assert record['physical_owner_accepted'] is False
    assert record['full_integrated_qualification'] == 'deferred until owner physical retest'
    assert record['source'] == {'source_commit': APP, 'source_tree': TREE}
    assert git('rev-parse', APP + '^{tree}').decode().strip() == TREE
    inventory = {}
    for line in git('ls-tree', '-rz', APP).split(b'\0'):
        if not line: continue
        info, name = line.split(b'\t', 1)
        mode, kind, oid = info.decode().split()
        assert kind == 'blob' and mode in ('100644', '100755')
        inventory[name.decode()] = oid
    executed = record['executed_source']
    assert executed['tracked_file_count'] == len(inventory)
    assert executed['committed_inventory_sha256'] == sha(canonical(inventory))
    runtime = record['runtime']
    assert runtime['runtime_source_commit'] == APP and runtime['runtime_build_commit'] == APP
    assert runtime['cybersand_runtime']['sha256'] == DLL
    assert runtime['cybersand_runtime']['size'] == 7416832
    assert runtime['rapier_runtime']['sha256'] == RAPIER
    assert executed['native_overlays_sha256'] == {
        runtime['cybersand_runtime']['path']: DLL,
        runtime['runtime_provenance']['path']: runtime['runtime_provenance']['sha256']}
    inputs = {**runtime['native_source_inputs'], **record['script_inputs_sha256'],
              **executed['extension_descriptors_sha256']}
    for name, expected in inputs.items():
        assert name in inventory and sha(git('cat-file', 'blob', inventory[name])) == expected, name
    assert set(record['script_inputs_sha256']) >= {'godot/tests/' + n + '.gd' for n in NAMES}
    assert record['cases_selected'] == dict(zip(NAMES, SCHEMAS))
    assert [case['name'] for case in record['cases']] == ['import', *NAMES]
    summaries = []
    used_raw_paths = set()
    for case in record['cases']:
        log = folder / case['log']
        assert log.parent == folder and log.is_file() and not log.is_symlink()
        assert file_sha(log) == case['log_sha256']
        raw = log.read_text(encoding='utf-8')
        assert case['returncode'] == 0 and case['natural_completion'] is True
        assert case['timed_out'] is False and case['error_or_skip'] is False and ERROR.search(raw) is None
        summary = {k: case[k] for k in ('name', 'wall_seconds', 'log_sha256', 'returncode')}
        if case['name'] != 'import':
            values = []
            for line in raw.splitlines():
                try: value = json.loads(line)
                except json.JSONDecodeError: continue
                if isinstance(value, dict) and value.get('schema') == record['cases_selected'][case['name']]:
                    values.append(value)
            assert len(values) == 1 and values[0] == case['receipt']
            value = values[0]
            assert type(value['checks']) is int and value['checks'] > 0
            assert value['failures'] == [] or type(value['failures']) is int and value['failures'] == 0
            namespace = 'inventory/' + case['name'] + '/'
            expected = case['inventory_files']
            observed = {}
            for path in (folder / namespace).glob('*'):
                assert path.is_file() and not path.is_symlink()
                key = namespace + path.name
                assert key not in used_raw_paths
                used_raw_paths.add(key)
                observed[key] = {'bytes': path.stat().st_size, 'sha256': file_sha(path)}
            assert observed == expected
            retained = {}
            def walk(item):
                if isinstance(item, dict):
                    if item.get('retained') is True and 'path' in item:
                        portable = item['path'].replace('\\', '/')
                        assert portable.count(namespace) == 1
                        key = namespace + portable.split(namespace, 1)[1]
                        assert '/' not in key[len(namespace):]
                        identity = {k: item[k] for k in ('bytes', 'sha256')}
                        assert key not in retained or retained[key] == identity
                        retained[key] = identity
                        assert expected[key] == identity
                    for child in item.values(): walk(child)
                elif isinstance(item, list):
                    for child in item: walk(child)
            walk(value)
            summary.update(checks=value['checks'], failures=0, raw_files=len(expected),
                           raw_bytes=sum(x['bytes'] for x in expected.values()),
                           explicitly_referenced_raw_files=len(retained))
        summaries.append(summary)
    return {'schema': 'objectshard-resilience-independent-hosted-focus-replay-v1',
            'scope': 'Read-only independent replay of provider-retained execution evidence; no new engine execution or owner acceptance',
            'source_commit': APP, 'source_tree': TREE, 'focused_manifest_sha256': file_sha(record_path),
            'runtime_sha256': DLL, 'rapier_sha256': RAPIER, 'engine_sha256': record['engine_sha256'],
            'tracked_source_files': len(inventory), 'native_input_count': len(runtime['native_source_inputs']),
            'script_input_count': len(record['script_inputs_sha256']),
            'checks_in_original_executions': sum(x.get('checks', 0) for x in summaries),
            'raw_file_count': len(used_raw_paths), 'original_wall_seconds': record['wall_seconds'],
            'cases': summaries, 'status': 'passed', 'physical_owner_accepted': False}

if __name__ == '__main__':
    parser = argparse.ArgumentParser(); parser.add_argument('folder', type=Path); parser.add_argument('output', type=Path)
    parser.add_argument('--repository', type=Path, required=True)
    args = parser.parse_args(); REPO = args.repository.resolve(); result = review(args.folder.resolve())
    result['reader_sha256'] = file_sha(Path(__file__))
    args.output.write_bytes(canonical(result)); print(json.dumps(result, indent=2))
