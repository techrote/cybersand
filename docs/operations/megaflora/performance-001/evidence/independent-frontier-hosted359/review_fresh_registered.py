from pathlib import Path
import ast
import hashlib
import json
import math
import re
import subprocess
import sys
import types

SOURCE = '359ef65a8f754528cda3207ade903454ec6f436c'
ROOT = Path('/workspace/scratch/f77d6abb986b/qualification')
INPUT = ROOT / 'build/hosted-46850251237/artifact-15588594303/extracted'

def git_bytes(path):
    return subprocess.check_output(['git', 'show', SOURCE + ':' + path], cwd=ROOT)

def sha(data):
    return hashlib.sha256(data).hexdigest()

def require(value, message):
    if not value:
        raise ValueError(message)

# Execute the original committed reducer and original verifier function without
# importing unrelated package/engine launch operations. No acceptance rule is
# replaced: custody.require is its usual raising assertion.
benchmark_source = git_bytes('tools/material_renaissance/benchmark.py')
benchmark = types.ModuleType('benchmark')
exec(compile(benchmark_source, 'frozen359/benchmark.py', 'exec'), benchmark.__dict__)
sys.modules['benchmark'] = benchmark
publication_source = git_bytes('tools/material_renaissance/publication.py')
tree = ast.parse(publication_source)
function = next(n for n in tree.body if isinstance(n, ast.FunctionDef) and n.name == 'verify_performance')
scope = dict(Path=Path, json=json, math=math, re=re,
             custody=types.SimpleNamespace(require=require))
exec(compile(ast.Module(body=[function], type_ignores=[]), 'frozen359/verify_performance', 'exec'), scope)
report = scope['verify_performance'](INPUT / 'performance.json', SOURCE)
assert (INPUT / 'candidate-source.txt').read_text().strip() == SOURCE
assert (INPUT / 'accepted-source.txt').read_text().strip() == benchmark.BASELINE_SOURCE
identities = dict(line.split(None, 1)[::-1] for line in (INPUT / 'probe-binaries.sha256').read_text().splitlines() if line.strip())
assert identities['native/bench/material_renaissance.cpp'] == sha(git_bytes('native/bench/material_renaissance.cpp'))
for item in report['executables'].values():
    assert identities[item['path']] == item['sha256']
raw = [json.loads(line) for line in (INPUT / 'performance.runs.jsonl').read_text().splitlines() if line.strip()]
for item in raw:
    args = [report['executables'][item['role']]['path'], '--scene', item['scene'],
            '--size', str(item['side']), '--workers', str(item['workers']),
            '--ticks', str(item['semantic_ticks']), '--warmup', str(item['warmup_ticks']),
            '--seed', str(item['seed'])]
    assert item['command'] == args
unchanged = [{k: row[k] for k in ('scene', 'side', 'workers', 'throughput_retention',
                                 'median_throughput_gate_pass', 'tuple_identity_pass',
                                 'p95_tail_ratio', 'p99_tail_ratio')}
             for row in report['groups'] if row['unchanged_default_workload']]
output = dict(schema='cybersand.megaflora-performance.independent-retention-review.v1',
              status='passed', candidate_source=SOURCE, baseline_source=report['baseline_source'],
              registered_analyzer_sha256=sha(benchmark_source),
              registered_verifier_source_sha256=sha(publication_source),
              report_sha256=sha((INPUT/'performance.json').read_bytes()),
              raw_sha256=sha((INPUT/'performance.runs.jsonl').read_bytes()),
              raw_processes=len(raw), groups_recomputed=len(report['groups']),
              hardware=report['hardware'], minimum_current_retention=min(x['throughput_retention'] for x in unchanged),
              unchanged_pairs=unchanged, physical_owner_acceptance=False,
              historical_amd_failure_resolved=False,
              exact_binaries_rerun=False,
              raw_compile_flags_scope='Original compiler description and checksum ledger; compiler invocation is in the original workflow, executables are not inside this artifact.')
(INPUT.parent.parent/'independent-registered-retention-review.json').write_text(json.dumps(output, indent=2, sort_keys=True)+'\n')
print('Registered gate independently re-reduced:',len(raw),'processes;',len(report['groups']),'groups;',output['minimum_current_retention'],'minimum retention')
for row in unchanged:
    print(row['scene'],row['side'],row['workers'],round(100*row['throughput_retention'],4),row['p99_tail_ratio'])
