#!/usr/bin/env python3
"""Source-bound real Rapier specimens. Preserve failures; never retune envelopes."""
from __future__ import annotations
import argparse
from collections import Counter
import hashlib
import json
import math
import os
from pathlib import Path
import platform
import shutil
import signal
import subprocess
import sys
import time
import rapier_child_memory as child_memory

ROOT = Path(__file__).resolve().parents[2]
LAB = Path('godot/qualification/rapier_adversarial')
POLICY = Path(__file__).with_name('rapier_adversarial_policy.json')
ORACLES = ROOT / LAB / 'oracle_contracts.json'
BODY_COUNTS = (0, 1, 10, 32, 64, 128, 256, 512, 1000)


def digest(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def strict_json_loads(value):
    def constant(token):
        raise ValueError('Nonfinite JSON constant: ' + token)
    def pairs(items):
        result = {}
        for key, item in items:
            if key in result:
                raise ValueError('Duplicate JSON key: ' + key)
            result[key] = item
        return result
    result = json.loads(value, parse_constant=constant, object_pairs_hook=pairs)
    json.dumps(result, allow_nan=False)  # Also rejects exponent overflow to infinity.
    return result


def same_value(a, b):
    """JSON numbers transport as floats in Godot; Boolean substitution is forbidden."""
    if type(a) is bool or type(b) is bool:
        return type(a) is bool and type(b) is bool and a == b
    if type(a) in (int, float) and type(b) in (int, float):
        return nonnegative_number(abs(a)) and nonnegative_number(abs(b)) and a == b
    if type(a) is not type(b):
        return False
    if isinstance(a, dict):
        return a.keys() == b.keys() and all(same_value(a[k], b[k]) for k in a)
    if isinstance(a, list):
        return len(a) == len(b) and all(same_value(x, y) for x, y in zip(a, b))
    return a == b


def required_count(spec, request):
    if type(spec) is int:
        return spec
    if not isinstance(spec, dict):
        raise ValueError('Invalid oracle count')
    fields = spec.get('product', [spec.get('field')])
    value = 1
    for field in fields:
        item = request.get(field)
        if type(item) is not int or item < 0:
            raise ValueError('Invalid oracle count field: ' + str(field))
        value *= item + spec.get('product_offsets', {}).get(field, 0)
    divisor = spec.get('divisor', 1)
    if type(divisor) is not int or divisor < 1:
        raise ValueError('Invalid oracle divisor')
    value = math.ceil(value / divisor) if spec.get('rounding') == 'ceil' else value // divisor
    return max(0, value * spec.get('multiplier', 1) + spec.get('offset', 0))


def oracle_integrity(receipt, request):
    """Invocation coverage uses passed + failed counts; controls keep their oracles."""
    try:
        overlay = strict_json_loads(ORACLES.read_text())
        contract = overlay['cases'][request['id']]
    except (OSError, ValueError, KeyError, TypeError):
        return ['oracle_contract_unregistered']
    errors = []
    if not same_value(request.get('oracle_contract'), contract) or request.get('oracle_contract_sha256') != digest(ORACLES):
        errors.append('oracle_contract_identity')
    counts = Counter(row['code'] for row in receipt['checks'])
    if 'check_counts' in receipt:
        aggregate = receipt['check_counts']
        if not isinstance(aggregate, dict) or any(not isinstance(row, dict) or any(type(row.get(k)) is not int or row[k] < 0 for k in ('passed', 'failed')) for row in aggregate.values()):
            return errors + ['check_counts_schema']
        counts = Counter({code: row['passed'] + row['failed'] for code, row in aggregate.items()})
    if sum(counts.values()) < 1:
        errors.append('no_oracle_invocations')
    try:
        for requirement in contract['required_checks']:
            enabled = True
            for field, expected in requirement.get('when', {}).items():
                if field.endswith('_min'):
                    actual = request.get(field[:-4], -1)
                    enabled &= type(actual) is int and actual >= expected
                else:
                    enabled &= same_value(request.get(field), expected)
            if enabled and counts[requirement['code']] < required_count(requirement['count'], request):
                errors.append('missing_required_oracle:' + requirement['code'])
    except (ValueError, KeyError, TypeError):
        errors.append('oracle_contract_schema')
    return errors


def write_json(path, value):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    temp = path.with_name(path.name + '.tmp')
    temp.write_text(json.dumps(value, indent=2, sort_keys=True, allow_nan=False) + '\n')
    temp.replace(path)


def git(root, *args):
    return subprocess.check_output(['git', '-C', str(root), *args], text=True).strip()


def inventory(project):
    result = {}
    # Hash all script dependencies, case definitions, configuration, and loaded
    # runtime bytes. Import caches and unrelated art are excluded explicitly.
    for path in sorted(project.rglob('*')):
        if not path.is_file() or '.godot' in path.relative_to(project).parts:
            continue
        if path.suffix in ('.gd', '.gdextension', '.json', '.godot'):
            result[str(path.relative_to(project))] = digest(path)
    for relative in runtime_paths():
        path = project / relative
        if not path.is_file() or path.stat().st_size < 1024:
            raise ValueError('Runtime missing or still an LFS pointer: ' + str(path))
        result[relative] = digest(path)
    # These portable tracked bootstrap inputs decide extension and class loading.
    for name in ('extension_list.cfg', 'global_script_class_cache.cfg'):
        path = project / '.godot' / name
        if not path.is_file():
            raise ValueError('Missing portable bootstrap input: ' + str(path))
        result['.godot/' + name] = digest(path)
    result['external:tools/ci/rapier_child_memory.py'] = digest(child_memory.__file__)
    return result


def runtime_paths():
    if sys.platform == 'win32':
        return ['addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll', 'addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll']
    if sys.platform.startswith('linux'):
        return ['addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so', 'addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so']
    raise ValueError('This runner currently qualifies Linux/Windows x86_64 only')


def verify_lfs(root, project, commit):
    result = {}
    for relative in runtime_paths():
        raw = subprocess.check_output(['git', '-C', str(root), 'show', f'{commit}:godot/{relative}'])
        if not raw.startswith(b'version https://git-lfs.github.com/spec/v1\n'):
            raise ValueError('Expected a pinned LFS pointer for ' + relative)
        fields = dict(line.split(' ', 1) for line in raw.decode().splitlines())
        expected = fields['oid'].split(':', 1)[1]
        actual = digest(project / relative)
        if actual != expected or (project / relative).stat().st_size != int(fields['size']):
            raise ValueError('Selected runtime does not match target source: ' + relative)
        result[relative] = {'sha256': actual, 'size': int(fields['size'])}
    return result


def stage(target_root, output):
    project = output / 'project'
    immutable_runtimes = {(target_root / 'godot' / name).resolve() for name in runtime_paths()}
    def ignore(directory, names):
        return ['.godot'] if '.godot' in names else []
    def copy_input(source, destination):
        # The caller verifies these immutable native bytes against committed
        # LFS identities before staging. Fixtures never write native libraries.
        # Sharing the bytes avoids one large duplicate per independent campaign.
        if Path(source).resolve() in immutable_runtimes:
            try:
                os.link(source, destination)
                return destination
            except OSError:
                pass
        return shutil.copy2(source, destination)
    shutil.copytree(target_root / 'godot', project, ignore=ignore, copy_function=copy_input)
    bootstrap = target_root / 'godot/.godot'
    (project / '.godot').mkdir(exist_ok=True)
    for name in ('extension_list.cfg', 'global_script_class_cache.cfg', 'uid_cache.bin'):
        if (bootstrap / name).is_file():
            shutil.copy2(bootstrap / name, project / '.godot' / name)
    destination = project / 'qualification/rapier_adversarial'
    if destination.exists():
        shutil.rmtree(destination)
    shutil.copytree(ROOT / LAB, destination)
    return project


def rss_bytes(process):
    try:
        if sys.platform.startswith('linux'):
            for line in Path(f'/proc/{process.pid}/status').read_text().splitlines():
                if line.startswith('VmRSS:'):
                    return int(line.split()[1]) * 1024
        elif sys.platform == 'win32':
            import ctypes
            from ctypes import wintypes
            class Counters(ctypes.Structure):
                _fields_ = [('cb', wintypes.DWORD), ('PageFaultCount', wintypes.DWORD)] + [(n, ctypes.c_size_t) for n in ('PeakWorkingSetSize', 'WorkingSetSize', 'QuotaPeakPagedPoolUsage', 'QuotaPagedPoolUsage', 'QuotaPeakNonPagedPoolUsage', 'QuotaNonPagedPoolUsage', 'PagefileUsage', 'PeakPagefileUsage')]
            row = Counters(); row.cb = ctypes.sizeof(row)
            if ctypes.windll.psapi.GetProcessMemoryInfo(wintypes.HANDLE(int(process._handle)), ctypes.byref(row), row.cb):
                return int(row.WorkingSetSize)
    except (OSError, ValueError):
        pass
    return None


def invoke(command, cwd, directory, timeout, engine_binding=None):
    directory.mkdir(parents=True, exist_ok=True)
    log = directory / 'process.log'
    start = time.monotonic()
    rss = []
    memory_rows = []
    windows = sys.platform == 'win32'
    binding = dict(engine_binding or child_memory.resolve_windows_engine(command[0], cwd)) if windows else None
    before_memory = child_memory.verify_engine_bytes(binding) if windows else None
    timed_out = False
    with log.open('wb') as handle:
        process = subprocess.Popen(command, cwd=cwd, stdout=handle, stderr=subprocess.STDOUT,
                                   start_new_session=os.name != 'nt', creationflags=subprocess.CREATE_NEW_PROCESS_GROUP if os.name == 'nt' else 0)
        sampler, sampler_error = None, None
        if windows and before_memory['status'] == 'ok':
            try:
                sampler = child_memory.WindowsMemorySampler(process, binding['expected_image'], role=binding['role'])
            except (OSError, ValueError, AttributeError) as exc:
                sampler_error = type(exc).__name__
        while process.poll() is None:
            now = time.monotonic()
            value = rss_bytes(process)
            if value is not None:
                rss.append({'elapsed_sec': now - start, 'rss_bytes': value})
            if sampler is not None:
                observation = sampler.sample()
            elif windows:
                observation = {'schema': child_memory.SCHEMA, 'status': 'sampled',
                    'root': {'pid': process.pid, 'status': 'ok' if value is not None else 'unavailable', 'working_set_bytes': value},
                    'engine': child_memory.absent('sampler_initialization_failed' if sampler_error else before_memory['status']),
                    'scope': binding.get('role')}
            else:
                resident = {'pid': process.pid, 'status': 'ok' if value is not None else 'unavailable', 'rss_bytes': value}
                observation = {'schema': child_memory.SCHEMA, 'status': 'sampled', 'scope': 'linux_launched_engine',
                               'root': resident, 'engine': dict(resident)}
            observation['elapsed_sec'] = now - start
            memory_rows.append(observation)
            if now - start > timeout:
                timed_out = True
                if os.name == 'nt':
                    subprocess.run(['taskkill', '/PID', str(process.pid), '/T', '/F'], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=15)
                else:
                    os.killpg(process.pid, signal.SIGKILL)
                break
            time.sleep(0.05)
        returncode = process.wait(timeout=20)
    write_json(directory / 'rss.json', rss)
    write_json(directory / 'process-memory.json', memory_rows)
    after_memory = child_memory.verify_engine_bytes(binding) if windows else None
    binding_stable = not windows or before_memory['status'] == after_memory['status'] == 'ok'
    metric = 'working_set_bytes' if windows else 'rss_bytes'
    engine_values = [row['engine'][metric] for row in memory_rows
                     if row['engine']['status'] == 'ok' and row['engine'].get(metric) is not None] if binding_stable else []
    record = {'command': command, 'returncode': returncode, 'timed_out': timed_out,
              'elapsed_sec': time.monotonic() - start, 'rss_sample_interval_sec': .05,
              'rss_peak_bytes': max((row['rss_bytes'] for row in rss), default=None),
              'log_sha256': digest(log), 'rss_sha256': digest(directory / 'rss.json')}
    record['rss_scope'] = 'launcher_only' if sys.platform == 'win32' else 'engine_process'
    record['engine_rss_available'] = bool(engine_values)
    record['engine_resident_metric'] = metric
    record['verified_engine_peak_bytes'] = max(engine_values, default=None)
    record['verified_engine_sample_count'] = len(engine_values)
    record['engine_memory_status_counts'] = dict(Counter(row['engine']['status'] for row in memory_rows))
    record['process_memory_sha256'] = digest(directory / 'process-memory.json')
    record['memory_sampler_sha256'] = digest(child_memory.__file__)
    record['engine_executable_binding'] = {'expected': binding, 'before': before_memory, 'after': after_memory,
                                           'stable': binding_stable} if windows else None
    record['memory_sampler_initialization_error'] = sampler_error
    record['engine_rss_limitation'] = ('Windows working sets are sampled separately; PID/path/creation-time identity and executable byte binding are distinct. '
        'No surviving-engine lifetime is established after launcher exit. Unavailable observations remain null.') if windows else None
    write_json(directory / 'process.json', record)
    return record


def quantiles(values):
    values = sorted(values)
    if not values:
        return None
    # Nearest rank; preserve individual observations in samples.jsonl.
    def q(p):
        return values[max(0, math.ceil(p * len(values)) - 1)]
    return {'count': len(values), 'p50': q(.50), 'p95': q(.95), 'p99': q(.99), 'max': values[-1], 'mean': sum(values) / len(values)}


def nonnegative_number(value):
    if type(value) not in (int, float):
        return False
    try:
        return math.isfinite(value) and value >= 0
    except OverflowError:
        return False


def sample_integrity(receipt, samples, request):
    """Reject partial/contradictory measurement rows, including valid-looking JSON."""
    import re
    errors = []
    timing_keys = ('step_usec', 'solver_usec', 'flush_usec', 'publication_usec', 'observer_usec', 'fixture_usec', 'turn_before_observer_usec')
    count_keys = ('bodies', 'dynamic_bodies', 'static_bodies', 'shapes', 'joints', 'sleeping', 'reported_contact_points', 'contact_report_saturated_bodies', 'godot_static_memory_bytes')
    numeric = nonnegative_number
    matrix_population = None
    if request.get('id') == 'shape_population':
        count = request.get('bodies')
        colliders = request.get('colliders', 1)
        ratio = request.get('static_ratio', 0.0)
        if type(count) is not int or not 1 <= count <= 4096 or type(colliders) is not int or colliders < 1 or not numeric(ratio) or ratio > 1:
            errors.append('matrix_population_request_schema')
        else:
            # The registered fixture makes body i static iff i < n * ratio.
            # Sleeping can change after contacts, so it is not a fixed count.
            static = sum(index < count * ratio for index in range(count))
            matrix_population = {'bodies': count, 'static_bodies': static,
                                 'dynamic_bodies': count - static, 'shapes': count * colliders}
    chain = ''
    semantic = 0
    for row in samples:
        if matrix_population is not None:
            for key, expected in matrix_population.items():
                if row.get(key) != expected:
                    errors.append('matrix_population_mismatch:' + key)
        if type(row.get('step')) is not int or row['step'] < 1:
            errors.append('sample_step_schema')
        if any(not numeric(row.get(k)) for k in timing_keys):
            errors.append('sample_timing_schema')
        elif row['solver_usec'] + row['flush_usec'] + row['publication_usec'] > row['step_usec'] + 3 or row['step_usec'] + row['fixture_usec'] > row['turn_before_observer_usec'] + 3:
            errors.append('sample_timing_contradiction')
        if any(type(row.get(k)) is not int or row[k] < 0 for k in count_keys):
            errors.append('sample_count_schema')
        else:
            if row['dynamic_bodies'] + row['static_bodies'] != row['bodies'] or row['sleeping'] > row['dynamic_bodies'] or row['contact_report_saturated_bodies'] > row['bodies']:
                errors.append('sample_count_contradiction')
        if type(row.get('generation')) is not int or row['generation'] < 1:
            errors.append('sample_generation_schema')
        if type(row.get('semantic_step_executed')) is not bool:
            errors.append('sample_semantic_schema')
        semantic += row.get('semantic_step_executed') is True
        if type(row.get('finite')) is not bool or not numeric(row.get('max_speed')):
            errors.append('sample_state_schema')
        state_hash = row.get('state_digest', '')
        if not isinstance(state_hash, str) or not re.fullmatch('[0-9a-f]{64}', state_hash):
            errors.append('state_digest_schema')
        else:
            chain = hashlib.sha256((chain + state_hash).encode()).hexdigest()
            if row.get('trace_digest') != chain:
                errors.append('trace_chain_mismatch')
    if receipt.get('semantic_steps') != semantic:
        errors.append('semantic_stream_mismatch')
    cutoff = request.get('fault_after_step')
    if request.get('fault') == 'skip_step_after_warmup':
        if type(cutoff) is not int or not 0 < cutoff < request['steps']:
            errors.append('fault_cutoff_schema')
        elif any(row.get('semantic_step_executed') is not (index < cutoff) for index, row in enumerate(samples)):
            errors.append('fault_semantic_sequence')
    elif request.get('fault') == 'skip_step' and any(row.get('semantic_step_executed') is not False for row in samples):
        errors.append('fault_semantic_sequence')
    if samples and receipt.get('trace_digest') != samples[-1].get('trace_digest'):
        errors.append('final_digest_mismatch')
    serialized = receipt.get('final_state_serialized')
    try:
        if not isinstance(serialized, str):
            raise ValueError('Missing serialized digest input')
        projected = strict_json_loads(serialized)
        if not same_value(projected, receipt.get('final_state')):
            errors.append('final_state_projection_mismatch')
        state_hash = hashlib.sha256(serialized.encode()).hexdigest()
        if state_hash != receipt.get('final_state_digest') or not samples or state_hash != samples[-1].get('state_digest'):
            errors.append('final_state_digest_mismatch')
    except (ValueError, TypeError, OverflowError):
        errors.append('final_state_serialized_schema')
    if not isinstance(receipt.get('final_state'), list):
        errors.append('final_state_schema')
    elif samples and len(receipt['final_state']) != samples[-1].get('bodies'):
        errors.append('final_roster_count')
    else:
        ids = []
        for row in receipt['final_state']:
            if not isinstance(row, list) or len(row) != 10 or not isinstance(row[0], str) or row[1] not in ('static', 'dynamic') or type(row[8]) is not bool or not all(nonnegative_number(abs(v)) if type(v) in (int, float) else False for v in row[2:8]) or not numeric(row[9]) or row[9] <= 0:
                errors.append('final_state_schema')
                break
            ids.append(row[0])
        if ids != sorted(set(ids)):
            errors.append('final_state_ids')
        if samples and 'final_state_schema' not in errors:
            states = receipt['final_state']
            if sum(row[1] == 'dynamic' for row in states) != samples[-1].get('dynamic_bodies') or sum(row[1] == 'static' for row in states) != samples[-1].get('static_bodies') or sum(row[8] and row[1] == 'dynamic' for row in states) != samples[-1].get('sleeping'):
                errors.append('final_state_count_contradiction')
    if request['id'] != 'empty_world' and request.get('bodies', 0) > 0 and not any(type(r.get('bodies')) is int and r['bodies'] > 0 for r in samples):
        errors.append('empty_population_witness')
    costs = receipt.get('cost_usec', {})
    if any(not numeric(costs.get(k)) for k in ('create', 'destroy', 'teardown', 'reconstruction', 'create_max', 'destroy_max', 'teardown_max', 'reconstruction_max')):
        errors.append('lifecycle_timing_schema')
    for name in ('create', 'destroy', 'teardown', 'reconstruction'):
        if numeric(costs.get(name)) and numeric(costs.get(name + '_max')) and costs[name + '_max'] > costs[name]:
            errors.append('lifecycle_cost_max_exceeds_total:' + name)
    if not numeric(receipt.get('timing', {}).get('loop_usec')) or receipt.get('timing', {}).get('loop_usec', 0) <= 0:
        errors.append('loop_timing_schema')
    elif all(numeric(r.get(k)) for r in samples for k in ('turn_before_observer_usec', 'observer_usec')) and sum(r['turn_before_observer_usec'] + r['observer_usec'] for r in samples) > receipt['timing']['loop_usec'] + 3 * len(samples):
        errors.append('loop_timing_contradiction')
    return sorted(set(errors))


def retention_integrity(receipt, samples, request):
    """Bound in-process observer storage without dropping the evidence stream."""
    keys = ('sample_accounting', 'check_accounting', 'check_counts')
    required = request.get('streaming_observer') is True
    if not required and not any(key in receipt for key in keys):
        return []  # Original v1 receipts retain every row in memory.
    if any(not isinstance(receipt.get(key), dict) for key in keys):
        return ['retention_accounting_schema']
    sa, ca, cc = (receipt[key] for key in keys)
    if any(type(sa.get(k)) is not int or sa[k] < 0 for k in ('total', 'retained', 'dropped')) or any(type(ca.get(k)) is not int or ca[k] < 0 for k in ('total', 'retained', 'successes_dropped', 'failures_retained')):
        return ['retention_accounting_schema']
    if any(not isinstance(code, str) or not code or not isinstance(row, dict) or any(type(row.get(k)) is not int or row[k] < 0 for k in ('passed', 'failed')) for code, row in cc.items()):
        return ['check_counts_schema']
    limits = [request.get('sample_retention_limit', -1), request.get('success_check_retention_limit', -1)]
    if any(type(n) is not int or n < -1 for n in limits):
        return ['retention_limit_schema']
    errors = []
    expected_samples = len(samples) if limits[0] < 0 else min(len(samples), limits[0])
    if sa['total'] != len(samples) or sa['retained'] != expected_samples or sa['retained'] + sa['dropped'] != sa['total']:
        errors.append('sample_retention_accounting')
    passed = sum(row['passed'] for row in cc.values())
    failed = sum(row['failed'] for row in cc.values())
    checks = receipt['checks']
    retained_passed = sum(row['passed'] for row in checks)
    expected_passed = passed if limits[1] < 0 else min(passed, limits[1])
    if not cc or ca['total'] < 1 or ca['total'] != passed + failed or ca['retained'] != len(checks) or ca['total'] != ca['retained'] + ca['successes_dropped'] or ca['failures_retained'] != failed or failed != receipt.get('failures') or retained_passed != expected_passed:
        errors.append('check_retention_accounting')
    for code in set(cc) | {row['code'] for row in checks}:
        observed = [row for row in checks if row['code'] == code]
        totals = cc.get(code, {'passed': 0, 'failed': 0})
        if sum(not row['passed'] for row in observed) != totals['failed'] or sum(row['passed'] for row in observed) > totals['passed']:
            errors.append('check_counts_contradiction')
    return errors


def evaluate(receipt, samples, process, request, policy, runtime_errors=False):
    errors = list(getattr(samples, 'errors', []))
    def invalid(code):
        return {'outcome': 'FAIL', 'disposition': 'CONTROL_INVALID' if request.get('expected') == 'fail' else 'FAIL', 'expectation_met': False, 'errors': sorted(set(errors + [code]))}
    for key in ('bodies', 'capacity', 'seed', 'steps', 'colliders', 'ordinal', 'repetition', 'sample_retention_limit', 'success_check_retention_limit'):
        if key in request and type(request[key]) is not int:
            return invalid('request_integer_schema:' + key)
    if type(request.get('steps')) is not int or request['steps'] < 1 or request.get('expected') not in ('pass', 'fail'):
        return invalid('request_schema')
    if type(process.get('timed_out')) is not bool or type(process.get('returncode')) is not int:
        return invalid('process_schema')
    if process['timed_out']:
        errors.append('process_timeout')
    if runtime_errors:
        errors.append('runtime_errors')
    if not isinstance(receipt, dict) or not receipt:
        return invalid('missing_receipt')
    try:
        json.dumps(receipt, allow_nan=False)
    except (ValueError, TypeError, OverflowError):
        return invalid('non_json_receipt_value')
    if any(not isinstance(receipt.get(key), dict) for key in ('configuration', 'resource_accounting', 'cost_usec', 'timing', 'metrics')):
        return invalid('receipt_container_schema')
    if not isinstance(samples, list) or any(not isinstance(row, dict) for row in samples):
        return invalid('sample_row_schema')
    try:
        json.dumps(samples, allow_nan=False)
    except (ValueError, TypeError, OverflowError):
        return invalid('non_json_sample_value')
    checks = receipt.get('checks')
    if not isinstance(checks, list) or any(not isinstance(c, dict) or type(c.get('passed')) is not bool or not isinstance(c.get('code'), str) or not c['code'] for c in checks):
        return invalid('check_schema')
    if receipt.get('schema') != 'cybersand.rapier-adversarial.receipt.v1':
        errors.append('receipt_schema')
    if receipt.get('case') != request['id']:
        errors.append('case_identity')
    configuration = receipt['configuration']
    for key, value in request.items():
        if key not in configuration or not same_value(configuration[key], value):
            errors.append('configuration_identity:' + key)
    for key in configuration.keys() - request.keys() - {'request'}:
        errors.append('unrequested_configuration:' + key)
    if request.get('case', request['id']) != request['id'] or configuration.get('id') != request['id'] or configuration.get('case', request['id']) != request['id']:
        errors.append('configuration_case_binding')
    expected_steps = request['steps']
    if receipt.get('completed') is not True or type(receipt.get('steps_completed')) is not int or receipt.get('steps_completed') != expected_steps:
        errors.append('incomplete_steps')
    if type(receipt.get('semantic_steps')) is not int or receipt['semantic_steps'] < 0:
        errors.append('semantic_step_schema')
    if len(samples) != expected_steps or [row.get('step') for row in samples] != list(range(1, expected_steps + 1)):
        errors.append('missing_or_nonconsecutive_samples')
    if request.get('fault') not in ('skip_step', 'skip_step_after_warmup') and receipt.get('semantic_steps') != expected_steps:
        errors.append('semantic_step_count')
    accounting = receipt.get('resource_accounting', {})
    if accounting.get('scope') != 'fixture_registered_resources' or accounting.get('excludes') != ['adapter_internal_RIDs', 'backend_internal_resources']:
        errors.append('resource_inventory_scope')
    if any(type(accounting.get(k)) is not int or accounting[k] < 0 for k in ('created', 'removed', 'live_bodies', 'live_joints')) or accounting.get('created') != accounting.get('removed') or accounting.get('live_bodies') != 0 or accounting.get('live_joints') != 0:
        errors.append('unbalanced_lifetime')
    checks = receipt.get('checks', [])
    failed = {c.get('code') for c in checks if not c.get('passed')}
    if receipt.get('physics_outcome') != ('FAIL' if failed else 'PASS'):
        errors.append('physics_verdict_contradiction')
    if (not checks and request.get('streaming_observer') is not True) or type(receipt.get('failures')) is not int or receipt.get('failures') != sum(not c.get('passed') for c in checks):
        errors.append('check_accounting')
    if process['returncode'] != (1 if failed else 0):
        errors.append('process_exit_mismatch')
    for row in samples:
        if not row.get('finite'):
            errors.append('nonfinite_state')
            break
    errors.extend(sample_integrity(receipt, samples, request))
    errors.extend(retention_integrity(receipt, samples, request))
    errors.extend(oracle_integrity(receipt, request))
    drain = receipt['timing']
    if request.get('lifecycle_drain_world_boundaries') is True:
        if request.get('allow_frame_drains') is not True or type(drain.get('process_frame_drains')) is not int or drain['process_frame_drains'] < 1:
            errors.append('missing_declared_frame_drains')
        if not nonnegative_number(drain.get('process_frame_drain_usec')) or type(drain.get('drain_physics_frame_opportunities')) is not int or drain['drain_physics_frame_opportunities'] < 0:
            errors.append('frame_drain_timing_schema')
        elif nonnegative_number(drain.get('loop_usec')) and drain['process_frame_drain_usec'] > drain['loop_usec']:
            errors.append('frame_drain_timing_contradiction')
    elif drain.get('process_frame_drains', 0) != 0:
        errors.append('undeclared_frame_drains')
    if type(request.get('warmup', 0)) is not int or request.get('warmup', 0) < 0:
        errors.append('warmup_schema')
    # Invalid evidence cannot safely produce derived statistics. Keep the raw
    # files and fail this case; continue the campaign to preserve other cases.
    if errors:
        return {'outcome': 'FAIL', 'disposition': 'CONTROL_INVALID' if request.get('expected') == 'fail' else 'FAIL',
                'expectation_met': False, 'errors': sorted(set(errors)), 'failed_check_codes': sorted(failed),
                'sample_count': len(samples), 'trace_digest': receipt.get('trace_digest') if isinstance(receipt.get('trace_digest'), str) else None}
    warmup = int(request.get('warmup', 0))
    measured = samples[warmup:]
    if not measured:
        errors.append('no_measured_steps')
    latency = {key: quantiles([float(row[key]) for row in measured if key in row])
               for key in ('step_usec', 'solver_usec', 'flush_usec', 'publication_usec', 'observer_usec', 'fixture_usec', 'turn_before_observer_usec')}
    elapsed = float(receipt.get('timing', {}).get('loop_usec', 0))
    hz = receipt.get('semantic_steps', 0) * 1e6 / elapsed if elapsed > 0 else 0
    throughput = {'instrumented_semantic_hz': hz, 'includes_observer_and_fixture': True,
                  'step_service_hz': len(measured) * 1e6 / max(1, sum(float(r.get('step_usec', 0)) for r in measured))}
    performance = 'PASS'
    q = latency['step_usec']
    if q:
        for label in ('pass', 'degraded'):
            band = policy[label]
            meets = (q['p95'] <= band['step_p95_usec'] and q['p99'] <= band['step_p99_usec']
                     and q['max'] <= band['step_max_usec'] and hz >= band['instrumented_semantic_hz']
                     and max(receipt.get('cost_usec', {}).get('teardown_max', math.inf), receipt.get('cost_usec', {}).get('reconstruction_max', math.inf)) <= band['lifecycle_max_usec'])
            if meets:
                performance = label.upper()
                break
        else:
            performance = 'FAIL'
    else:
        performance = 'FAIL'
    negative = request.get('expected') == 'fail'
    required = set(request.get('expected_failure_codes', []))
    allowed = set(request.get('allowed_failure_codes', required))
    if negative:
        matched = bool(required) and required <= failed and failed <= allowed and not errors
        outcome = 'FAIL' if failed or errors else 'PASS'
        expectation_met = matched
        disposition = 'CONTROL_DETECTED' if matched else ('CONTROL_MISSED' if not failed and not errors else 'CONTROL_INVALID')
    else:
        outcome = 'FAIL' if failed or errors else performance
        if outcome == 'PASS' and receipt.get('metrics', {}).get('physical_envelope') == 'DEGRADED':
            outcome = 'DEGRADED'
        if receipt.get('metrics', {}).get('physical_envelope') == 'FAIL':
            outcome = 'FAIL'
        expectation_met = outcome in ('PASS', 'DEGRADED')
        disposition = outcome
    return {'outcome': outcome, 'disposition': disposition, 'expectation_met': expectation_met,
            'errors': sorted(set(errors)), 'failed_check_codes': sorted(failed), 'expected_failure_codes': sorted(required),
            'performance_envelope': performance, 'latency_usec': latency, 'throughput': throughput,
            'sample_count': len(samples), 'measured_sample_count': len(measured),
            'peak_reported_contact_points': max((r.get('reported_contact_points', 0) for r in samples), default=0),
            'peak_sleeping_bodies': max((r.get('sleeping', 0) for r in samples), default=0),
            'peak_contact_saturated_bodies': max((r.get('contact_report_saturated_bodies', 0) for r in samples), default=0),
            'peak_godot_static_memory_bytes': max((r.get('godot_static_memory_bytes', 0) for r in samples), default=0),
            'trace_digest': receipt.get('trace_digest'), 'cost_usec': receipt.get('cost_usec'),
            'resource_accounting': accounting, 'physical_metrics': receipt.get('metrics', {})}


def make_plan(catalog, args):
    by_id = {row['id']: row for row in catalog}
    if len(by_id) != len(catalog):
        raise ValueError('Duplicate case IDs')
    plan = []
    def add(name, overrides=None):
        row = dict(by_id[name])
        row.update({'case': name, 'bodies': args.bodies, 'seed': args.seed, 'adapter': args.adapter, 'capacity': args.capacity})
        row.update(overrides or {})
        if getattr(args, 'drain_world_boundaries', False):
            if row.get('allow_frame_drains') is not True:
                raise ValueError(f'{name}: frame drainage is not declared by this diagnostic fixture')
            row['lifecycle_drain_world_boundaries'] = True
        if name == 'destruction_capacity_recovery' or row.get('capacity_matches_bodies') is True:
            row['capacity'] = min(args.capacity, args.bodies)
        for key in ('sample_retention_limit', 'success_check_retention_limit'):
            value = getattr(args, key, None)
            if value is not None:
                row[key] = value
            if row.get(key, -1) >= 0 and row.get('streaming_observer') is not True:
                raise ValueError(f'{name}: bounded observation is not declared by this fixture')
        if args.steps is not None:
            row['steps'] = args.steps
        if row['steps'] < row['minimum_steps']:
            raise ValueError(f"{name}: --steps cannot truncate its minimum duration {row['minimum_steps']}")
        if row['bodies'] < row.get('minimum_bodies', 0):
            raise ValueError(f"{name}: needs >= {row['minimum_bodies']} requested bodies")
        if 'adapters' in row and args.adapter not in row['adapters']:
            return
        if args.adapter != 'direct' and name == 'empty_world':
            return
        row['ordinal'] = len(plan)
        row['label'] = name + '-' + str(row['ordinal']).zfill(3)
        plan.append(row)
    if args.cases:
        for name in args.cases.split(','):
            if name not in by_id:
                raise ValueError('Unknown case ' + name)
            add(name, {'bodies': 0} if name == 'empty_world' else {})
    elif args.suite in ('corpus', 'full'):
        for row in catalog:
            if row['id'] != 'long_soak':
                add(row['id'], {'bodies': 0} if row['id'] == 'empty_world' else {})
    elif args.suite == 'smoke':
        for name in ['empty_world', 'freefall', 'control_no_step', 'world_replacement']:
            add(name, {'bodies': 0} if name == 'empty_world' else {})
        for lane in ('destruction', 'machinery', 'flight_water'):
            positive = next((r for r in catalog if r['lane'] == lane and r['expected'] == 'pass'), None)
            controls = [r for r in catalog if r['lane'] == lane and r['expected'] == 'fail']
            if positive is None or not controls:
                raise ValueError('Missing positive/hostile lane coverage: ' + lane)
            add(positive['id'])
            for row in controls:
                add(row['id'])
    if not args.cases and args.suite in ('matrix', 'full'):
        for count in BODY_COUNTS:
            add('empty_world' if count == 0 else 'shape_population', {'bodies': count})
            if count > 0:
                add('freefall', {'bodies': count})
            if count >= 10:
                add('contact_crush', {'bodies': count})
        dimensions = {'colliders': [4, 16, 32], 'static_ratio': [.5, .9], 'sleep_ratio': [.5, .9, 1.0],
                      'shape_scale': [.03125, .125, 16, 128], 'velocity': [240, 1000, 12000], 'ccd': [False]}
        for key, values in dimensions.items():
            for value in values:
                add('shape_population', {'bodies': 64, key: value})
        for ratio in (1, 100, 10000, 1000000):
            add('contact_crush', {'bodies': 64, 'mass_ratio': ratio})
    if not args.cases and args.suite in ('soak', 'full'):
        add('long_soak')
    if not plan:
        raise ValueError('No applicable cases; nothing was qualified')
    return [dict(row, repetition=repeat) for repeat in range(args.repeat) for row in plan]


class JsonlRows(list):
    """Parsed prefix is retained for inspection; any malformed byte invalidates it."""
    def __init__(self):
        super().__init__()
        self.errors = []


def load_jsonl(path):
    rows = JsonlRows()
    try:
        with Path(path).open('rb') as stream:
            for number, line in enumerate(stream, 1):
                try:
                    value = strict_json_loads(line.decode('utf-8'))
                    if not isinstance(value, dict):
                        raise ValueError('JSONL row is not an object')
                    if not rows.errors:
                        rows.append(value)
                except (ValueError, TypeError, OverflowError, UnicodeError):
                    rows.errors.append('malformed_jsonl_line:' + str(number))
    except (OSError, UnicodeError):
        rows.errors.append('unreadable_jsonl')
    return rows


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', required=True)
    parser.add_argument('--output', type=Path, required=True)
    parser.add_argument('--target-root', type=Path, default=ROOT)
    parser.add_argument('--adapter', choices=('direct', 'bridge', 'owned'), default='direct')
    parser.add_argument('--suite', choices=('smoke', 'corpus', 'matrix', 'soak', 'full'), default='smoke')
    parser.add_argument('--cases', help='Comma-separated case IDs, overriding suite')
    parser.add_argument('--bodies', type=int, default=32)
    parser.add_argument('--capacity', type=int, default=4096)
    parser.add_argument('--seed', type=int, default=1701)
    parser.add_argument('--steps', type=int, help='Must not shorten a registered minimum')
    parser.add_argument('--repeat', type=int, default=1)
    parser.add_argument('--timeout', type=float, default=180)
    parser.add_argument('--sample-retention-limit', type=int, help='In-memory rows; -1 retains all. Complete JSONL is always required.')
    parser.add_argument('--success-check-retention-limit', type=int, help='Bound successful check details; all failures and aggregate counts remain.')
    parser.add_argument('--drain-world-boundaries', action='store_true', help='Explicit SceneTree frame drains for a declared lifecycle diagnostic only; included in timing and receipts.')
    parser.add_argument('--graphical', action='store_true')
    args = parser.parse_args(argv)
    if any(n is not None and n < -1 for n in (args.sample_retention_limit, args.success_check_retention_limit)):
        parser.error('Retention limits must be -1 or nonnegative')
    if args.repeat < 1 or args.repeat > 100 or args.bodies < 0 or args.bodies > 4096 or args.capacity < 1 or args.capacity > 32768 or not math.isfinite(args.timeout) or args.timeout <= 0:
        parser.error('Invalid bounded run parameters')
    output = args.output.resolve()
    if output.exists():
        parser.error('Output already exists; preserve previous evidence and use a fresh directory')
    output.mkdir(parents=True)
    target_root = args.target_root.resolve()
    godot = str(Path(shutil.which(args.godot) or args.godot).resolve())
    target_sha = git(target_root, 'rev-parse', 'HEAD')
    verify_lfs(target_root, target_root / 'godot', target_sha)
    project = stage(target_root, output)
    runtimes = verify_lfs(target_root, project, target_sha)
    version = subprocess.check_output([godot, '--version'], text=True, timeout=30).strip()
    pinned = json.loads((target_root / 'third_party/godot-runtime.lock.json').read_text())['godot_version']
    if version != pinned:
        raise ValueError(f'Godot version {version} differs from required {pinned}')
    before = inventory(project)
    bootstrap_hashes = {name: digest(target_root / 'godot' / name) for name in ('.godot/extension_list.cfg', '.godot/global_script_class_cache.cfg')}
    if any(before.get(name) != value for name, value in bootstrap_hashes.items()):
        raise ValueError('Portable bootstrap input changed during staging')
    policy_bytes = POLICY.read_bytes()
    policy = json.loads(policy_bytes)
    policy_sha256 = hashlib.sha256(policy_bytes).hexdigest()
    engine_binding = child_memory.resolve_windows_engine(godot, target_root) if sys.platform == 'win32' else None
    identity = {'schema': 'cybersand.rapier-adversarial.identity.v1', 'target_source': target_sha,
                'lab_source': git(ROOT, 'rev-parse', 'HEAD'), 'lab_files': {str(p.relative_to(ROOT)): digest(p) for p in sorted((ROOT / LAB).rglob('*')) if p.is_file() and p.suffix != '.uid'},
                'runner_sha256': digest(__file__), 'policy_sha256': policy_sha256, 'godot_version': version,
                'memory_sampler_sha256': digest(child_memory.__file__), 'windows_engine_executable': engine_binding,
                'godot_sha256': digest(godot), 'runtimes': runtimes, 'project_inputs': before,
                'target_portable_bootstrap_sha256': bootstrap_hashes,
                'runtime_storage': {name: 'verified_immutable_hardlink' if os.path.samefile(target_root / 'godot' / name, project / name) else 'isolated_copy' for name in runtime_paths()},
                'platform': platform.platform(), 'cpu_count': os.cpu_count(),
                'cpu_affinity': sorted(os.sched_getaffinity(0)) if hasattr(os, 'sched_getaffinity') else None,
                'python': sys.version, 'host_contention_controlled': False,
                'target_branch': git(target_root, 'branch', '--show-current'), 'owner_physical_acceptance': False}
    write_json(output / 'identity.json', identity)
    # Preserve the exact policy bytes whose identity is attested, not a
    # reserialized equivalent with a different byte hash.
    (output / 'policy.json').write_bytes(policy_bytes)
    catalog_path = output / 'catalog.json'
    command = [godot, '--headless', '--path', str(project), '--script', 'res://qualification/rapier_adversarial/run.gd', '--', '--catalog=' + str(catalog_path)]
    preflight = invoke(command, target_root, output / 'catalog-process', 60, engine_binding=engine_binding)
    log = (output / 'catalog-process/process.log').read_text(errors='replace')
    if preflight['returncode'] != 0 or 'SCRIPT ERROR' in log or 'ERROR:' in log or not catalog_path.exists():
        raise RuntimeError('Catalog failed; original process record retained')
    catalog = json.loads(catalog_path.read_text())['cases']
    lanes = {r['lane'] for r in catalog}
    if lanes != {'pathological', 'destruction', 'machinery', 'flight_water'}:
        raise ValueError('Incomplete fixture corpus: ' + str(lanes))
    plan = make_plan(catalog, args)
    write_json(output / 'plan.json', plan)
    summary = {'schema': 'cybersand.rapier-adversarial.campaign.v1', 'identity_sha256': digest(output / 'identity.json'),
               'policy_sha256': policy_sha256, 'plan_sha256': digest(output / 'plan.json'), 'completed': False,
               'requested_cases': len(plan), 'results': [], 'source_drift': None}
    write_json(output / 'campaign.json', summary)
    for index, planned in enumerate(plan):
        directory = output / 'cases' / f'{index:04d}-{planned["label"]}-r{planned["repetition"]}'
        directory.mkdir(parents=True)
        request = dict(planned, receipt=str(directory / 'receipt.json'), sample_path=str(directory / 'samples.jsonl'), events_path=str(directory / 'events.jsonl'), graphical=args.graphical)
        write_json(directory / 'request.json', request)
        command = [godot] + ([] if args.graphical else ['--headless']) + ['--path', str(project), '--script', 'res://qualification/rapier_adversarial/run.gd', '--', '--request=' + str(directory / 'request.json')]
        process = invoke(command, target_root, directory, args.timeout, engine_binding=engine_binding)
        receipt = None
        if (directory / 'receipt.json').exists():
            try:
                receipt = strict_json_loads((directory / 'receipt.json').read_text())
            except (ValueError, OSError):
                pass
        samples = load_jsonl(directory / 'samples.jsonl')
        events = load_jsonl(directory / 'events.jsonl')
        samples.errors.extend('events_' + error for error in events.errors)
        log = (directory / 'process.log').read_text(errors='replace')
        runtime_errors = any(marker in log for marker in ('SCRIPT ERROR', 'ERROR:', 'ObjectDB instances leaked', 'RID allocations of type'))
        evaluation = evaluate(receipt, samples, process, request, policy, runtime_errors)
        evaluation.update({'case': planned['id'], 'lane': planned['lane'], 'expected': planned['expected'], 'label': directory.name, 'configuration': planned, 'process': process,
                           'artifact_hashes': {name: digest(directory / name) for name in ('request.json', 'receipt.json', 'samples.jsonl', 'events.jsonl', 'process.log', 'process.json', 'rss.json', 'process-memory.json') if (directory / name).exists()}})
        write_json(directory / 'evaluation.json', evaluation)
        summary['results'].append(evaluation)
        summary['counts'] = dict(Counter(row.get('disposition', 'FAIL') for row in summary['results']))
        write_json(output / 'campaign.json', summary)
        print(f"[{index + 1}/{len(plan)}] {planned['id']} {evaluation.get('disposition', 'FAIL')} bodies={planned['bodies']} failures={evaluation.get('failed_check_codes', [])} errors={evaluation.get('errors', [])}", flush=True)
    after = inventory(project)
    summary['source_drift'] = sorted(k for k in set(before) | set(after) if before.get(k) != after.get(k))
    summary['completed'] = len(summary['results']) == len(plan) and not summary['source_drift']
    summary['all_expectations_met'] = summary['completed'] and all(row['expectation_met'] for row in summary['results'])
    repeats = {}
    for row in summary['results']:
        cfg = {k: v for k, v in row['configuration'].items() if k not in ('repetition', 'ordinal', 'label')}
        key = json.dumps(cfg, sort_keys=True)
        repeats.setdefault(key, []).append(row)
    summary['same_build_repeat_digests'] = [{'case': rows[0]['case'], 'labels': [r['label'] for r in rows], 'digests': [r.get('trace_digest') for r in rows], 'match': len({r.get('trace_digest') for r in rows}) == 1 and all(r.get('trace_digest') for r in rows)} for rows in repeats.values() if len(rows) > 1]
    write_json(output / 'campaign.json', summary)
    print(json.dumps({'output': str(output), 'completed': summary['completed'], 'counts': summary.get('counts'), 'source_drift': summary['source_drift']}), flush=True)
    return 0 if summary['all_expectations_met'] else 1


if __name__ == '__main__':
    try:
        raise SystemExit(main())
    except (OSError, ValueError, RuntimeError, subprocess.SubprocessError) as exc:
        print('RAPIER LAB FAILED:', exc, file=sys.stderr)
        raise SystemExit(2)
