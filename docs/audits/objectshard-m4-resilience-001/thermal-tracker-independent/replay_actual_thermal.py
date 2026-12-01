"""Read the exact corrected actual fixture receipt; never execute the application."""
import argparse
import hashlib
import json
import math
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('--directory', type=Path, required=True)
parser.add_argument('--output', type=Path, required=True)
args = parser.parse_args()
root = args.directory
sha = lambda data: hashlib.sha256(data).hexdigest()
checks = 0


def need(condition, message):
    global checks
    checks += 1
    if not condition:
        raise AssertionError(message)


log_bytes = (root / 'engine.log').read_bytes()
record_bytes = (root / 'semantic-receipt.json').read_bytes()
record = json.loads(record_bytes)
run = json.loads((root / 'receipt.json').read_bytes())
inputs = json.loads((root / 'inputs.json').read_bytes())
lines = [line for line in log_bytes.decode().splitlines()
         if '"schema":"objectshard-m4-resilience-workbench-v1"' in line]
need(len(lines) == 1, 'one actual semantic receipt in original log')
need(json.loads(lines[0][lines[0].index('{'):]) == record,
     'saved semantic receipt equals original executable stdout')
need(run['status'] == 'passed' and run['returncode'] == 0 and not run['timed_out']
     and run['all_tracked_inputs_unchanged'] is True,
     'actual run succeeded with unchanged source inputs')
need(run['log_sha256'] == sha(log_bytes), 'exact original actual log hash')
need(inputs['base_application'] == 'fca186a5ebbaae34889a4cb17e9fc6671e50c33e'
     and inputs['fixture_sha256'] == '9811d1698132a8ac5561abe3372894abaf45928630c9fb6dec90114ee720ee74',
     'explicit source6 base plus corrected test identity')
need(record['failures'] == [] and record['checks'] == 4681,
     'retained successful actual single-fixture result')
need(len(record['evidence']['cases']) == 8, 'all eight actual scenarios completed')
combined = [case for case in record['evidence']['cases'] if case['kind'] == 'combined']
need(len(combined) == 2, 'two independently installed combined scenarios')
summaries = []
for index, case in enumerate(combined):
    floor = int(case['floor_open_tick'])
    need(floor >= case['before_tick'] and case['after_tick'] >= floor + 120,
         'unchanged actual support-open plus 120-tick eligibility')
    need(case['after']['held_reason'] == '' and case['after']['motion_recovery_failures'] == 0,
         'no actual terminal hold or failed recovery')
    thermal = case['thermal_fragments']
    motion = case['thermal_motion']
    need(0 < len(motion) <= 16, 'bounded retained physical fragment roster')
    rows = []
    for key, track in motion.items():
        discovery = thermal[key]
        need(str(track['id']) == key and track['source'] == 'actual_rapier_diagnostics',
             'actual physical source and body ID')
        for field in ('id', 'generation', 'body_generation', 'geometry_revision', 'geometry_digest'):
            need(track[field] == discovery[field], 'discovery identity retained: ' + field)
        need(0 < discovery['mass'] <= 2, 'actual discovered one/two-cell physical mass')
        need(floor <= track['anchor_native_tick'] <= track['last_native_tick'] <= case['after_tick']
             and track['anchor_native_tick'] >= discovery['native_tick'],
             'track starts at first eligible post-opening discovered identity')
        need(track['observations'] >= 2, 'multiple actual physical observations')
        numbers = [track[field] for field in ('anchor_x', 'anchor_y', 'last_x', 'last_y', 'maximum_travel')]
        need(all(math.isfinite(value) for value in numbers), 'finite recorded physical coordinates')
        distance = math.hypot(track['last_x'] - track['anchor_x'], track['last_y'] - track['anchor_y'])
        need(track['maximum_travel'] + 1e-9 >= distance,
             'reported trajectory maximum covers independently calculated endpoint displacement')
        rows.append({'id': track['id'], 'anchor_tick': track['anchor_native_tick'],
                     'last_tick': track['last_native_tick'], 'observations': track['observations'],
                     'endpoint_displacement': distance,
                     'downward_endpoint_displacement': track['last_y'] - track['anchor_y'],
                     'reported_maximum_travel': track['maximum_travel']})
    endpoint_maximum = max(row['endpoint_displacement'] for row in rows)
    need(endpoint_maximum > 8, 'retained endpoints independently satisfy the unchanged >8px gate')
    need(max(row['downward_endpoint_displacement'] for row in rows) > 8,
         'retained actual endpoints include a genuine downward fall after support opening')
    need(case['small_fragment_travel'] == max(row['reported_maximum_travel'] for row in rows),
         'case maximum agrees with bounded per-identity tracks')
    summaries.append({'case': index + 1, 'before_tick': case['before_tick'],
                      'after_tick': case['after_tick'], 'support_open_tick': floor,
                      'reported_maximum_travel': case['small_fragment_travel'],
                      'independently_calculated_endpoint_maximum': endpoint_maximum,
                      'tracks': rows})

result = {'schema': 'objectshard-m4-thermal-motion-independent-replay-v1',
          'status': 'passed', 'checks': checks, 'cases': summaries,
          'log_sha256': sha(log_bytes), 'semantic_receipt_sha256': sha(record_bytes),
          'run_receipt_sha256': sha((root / 'receipt.json').read_bytes()),
          'inputs_sha256': sha((root / 'inputs.json').read_bytes()),
          'scope': 'Read-only replay of the original actual Linux single-fixture evidence. '
                   'Identity, post-opening eligibility and retained physical endpoints are independently checked. '
                   'The full trajectory maximum is an original bounded test observation; endpoint distance alone '
                   'exceeds the unchanged 8px requirement. No new physics execution, Windows, full admission or owner acceptance.'}
args.output.write_text(json.dumps(result, indent=2) + '\n')
print(json.dumps({'status': result['status'], 'checks': checks,
                  'endpoint_maxima': [case['independently_calculated_endpoint_maximum'] for case in summaries],
                  'reported_maxima': [case['reported_maximum_travel'] for case in summaries],
                  'result_sha256': sha(args.output.read_bytes())}, indent=2))
