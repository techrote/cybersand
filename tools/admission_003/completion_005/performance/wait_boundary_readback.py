#!/usr/bin/env python3
"""Strict independent readback for the original bounded wait observation.

This adds exact integer/range checks to the immutable original observer reader.
It does not execute Godot or establish artifact custody/application acceptance.
"""
from __future__ import annotations
import argparse
import hashlib
import importlib.util
import json
from pathlib import Path

APPLICATION = 'fe27ca412cb9d3dc810e37c44001c60cc7bd88a5'
APPLICATION_TREE = '4690dc9d71e7ba267c3e803becb9a287ec662574'
OBSERVER = '32526d75773fe1e5f78decc159cb3bffaf71da70'
RUN = 48450022309
ORIGINAL_READER_SHA256 = 'f3c20d6e6797c614a40bfe83d12e443821a951824b64ff91bd87169da79bd909'
PROBE_SHA256 = '3c159bd0b064aaf6a8e77f4347cc54ddfc97cdaa7ce8e6bdac924f6102531e22'
FIXTURE_SHA256 = '329a9b224f91ff1766d2c7718e39c759e8d30b8731e627d1eca6e04021173c40'
INTEGER_FIELDS = (
    'start_usec', 'completed_usec', 'worker_turn_started_usec', 'deadline_usec',
    'lateness_usec', 'requested_hz', 'requested_interval_usec', 'world_generation',
    'tick_index', 'revision', 'body_sample', 'body_publication',
    'offered_body_sample', 'offered_body_publication', 'scheduler_overruns',
)
POSITIVE_FIELDS = (
    'start_usec', 'completed_usec', 'worker_turn_started_usec', 'deadline_usec',
    'requested_hz', 'requested_interval_usec', 'world_generation', 'tick_index',
)
NONNEGATIVE_FIELDS = ('lateness_usec', 'revision', 'body_publication',
                      'offered_body_publication', 'scheduler_overruns')


def digest(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def load_original(path: Path):
    if digest(path.read_bytes()) != ORIGINAL_READER_SHA256:
        raise ValueError('Original reader differs from immutable observer32526')
    spec = importlib.util.spec_from_file_location('completion005_original_wait_reader', path)
    reader = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(reader)
    if reader.SOURCE != APPLICATION or reader.TREE != APPLICATION_TREE:
        raise ValueError('Original reader application identity differs')
    return reader


def validate_native_event_types(observations):
    count = 0
    for row in observations:
        for event in row['trace']['events']:
            if event.get('kind') != 'native_tick':
                continue
            for key in INTEGER_FIELDS:
                if type(event.get(key)) is not int:
                    raise ValueError('Native field is not an exact integer: ' + key)
            for key in POSITIVE_FIELDS:
                if event[key] <= 0:
                    raise ValueError('Native field must be positive: ' + key)
            for key in NONNEGATIVE_FIELDS:
                if event[key] < 0:
                    raise ValueError('Native field must be nonnegative: ' + key)
            if event['body_sample'] < -1 or event['offered_body_sample'] < -1:
                raise ValueError('Native body-sample identity is out of range')
            if event['lateness_usec'] != max(0, event['start_usec'] - event['deadline_usec']):
                raise ValueError('Native lateness does not match its original clock calculation')
            count += 1
    return count


def validate(observations, original_reader):
    # Preserve every original substantive predicate. A timeout may still leave
    # complete diagnostic windows, but cannot receive original application credit.
    original = original_reader.validate_observations(
        observations, PROBE_SHA256, FIXTURE_SHA256, True)
    native_count = validate_native_event_types(observations)
    waits = original_reader.validate_wait_boundaries(observations)
    return {
        'schema': 'cybersand.completion005.strict-wait-boundary-readback.v1',
        'status': 'PASS', 'application': APPLICATION, 'application_tree': APPLICATION_TREE,
        'observer': OBSERVER, 'run': RUN, 'attempt': 1,
        'original_reader_sha256': ORIGINAL_READER_SHA256,
        'strict_integer_fields': list(INTEGER_FIELDS), 'native_events': native_count,
        'original_observation_reader': original, 'original_wait_reader': waits,
        'original_acceptance': False, 'physical_acceptance': False,
        'scope': 'Complete three-window trace validation only; caller must independently authenticate original artifact and process records. Elapsed spans include instrumentation and descheduling, not direct mutex or thread-CPU measurements.',
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--observations', type=Path, required=True)
    parser.add_argument('--original-reader', type=Path,
                        default=Path(__file__).with_name('run_mature_wait_boundaries.py'))
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    raw = args.observations.read_bytes()
    rows = [json.loads(line) for line in raw.splitlines()]
    result = validate(rows, load_original(args.original_reader))
    result['observations_sha256'] = digest(raw)
    result['readback_sha256'] = digest(Path(__file__).read_bytes())
    args.output.write_text(json.dumps(result, indent=2) + '\n')
    print(json.dumps({'status': result['status'], 'native_events': result['native_events'],
                      'original_acceptance': False, 'output': str(args.output)}))


if __name__ == '__main__':
    main()
