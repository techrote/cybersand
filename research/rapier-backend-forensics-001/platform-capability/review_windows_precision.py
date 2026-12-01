#!/usr/bin/env python3
"""Supplement exact addon comparison with a bounded, explicit f32 interpretation.

This does not alter the original review or assert that JSON retained engine bits.
Only observed Vector2 position/velocity components may receive this interpretation.
"""
from __future__ import annotations
import argparse
from collections import Counter
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import struct

EXCLUDED = {'godot', 'thread_environment', 'thread_name_counts'}
VECTOR_COMPONENT = re.compile(r'^\$(?:\.checkpoints\[\d+\]\.(?:left|right)|\.(?:left|right)_final)\[(?:0|1|3|4)\]$')
GODOT = '5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88'

def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def load(path):
    return json.loads(Path(path).read_text(encoding='utf-8'))

def differences(left, right, path='$'):
    if type(left) is not type(right):
        yield {'path': path, 'linux': left, 'windows': right, 'kind': 'type'}
    elif isinstance(left, dict):
        if left.keys() != right.keys():
            yield {'path': path, 'linux': sorted(left), 'windows': sorted(right), 'kind': 'keys'}
            return
        for key in sorted(left):
            if path != '$' or key not in EXCLUDED:
                yield from differences(left[key], right[key], path + '.' + key)
    elif isinstance(left, list):
        if len(left) != len(right):
            yield {'path': path, 'linux': len(left), 'windows': len(right), 'kind': 'length'}
            return
        for i, (a, b) in enumerate(zip(left, right)):
            yield from differences(a, b, path + '[' + str(i) + ']')
    elif isinstance(left, float):
        if struct.pack('>d', left) != struct.pack('>d', right):
            a, b = struct.pack('>f', left), struct.pack('>f', right)
            yield {'path': path, 'linux': left, 'windows': right, 'kind': 'parsed-float-bits',
                   'absolute_delta': abs(left-right), 'declared_vector_component': bool(VECTOR_COMPONENT.fullmatch(path)),
                   'same_when_rounded_to_f32': a == b, 'linux_f32_bits_hex': a.hex(), 'windows_f32_bits_hex': b.hex(),
                   'exact_f32_value': struct.unpack('>f', a)[0]}
    elif left != right:
        yield {'path': path, 'linux': left, 'windows': right, 'kind': 'value'}

def compiler_fields(raw):
    return {k: v.strip() for line in raw.splitlines() if ': ' in line for k, v in [line.split(': ', 1)]}

def main():
    parser = argparse.ArgumentParser()
    for name in ['linux-campaign-root', 'windows-campaign-root', 'original-review', 'output']:
        parser.add_argument('--' + name, type=Path, required=True)
    args = parser.parse_args()
    original = load(args.original_review)
    assert original['verdict'] == 'CAUSAL_TOPOLOGY_CONFIRMED'
    unique, rows, variants = {}, [], {}
    all_differences = []
    inputs = {}
    for variant in original['variants']:
        paths = {'linux': args.linux_campaign_root / variant / 'campaign.json', 'windows': args.windows_campaign_root / variant / 'campaign.json'}
        inputs[variant] = {host: sha(path) for host, path in paths.items()}
        observed = {host: {r['id']: r for r in load(path)['rows']} for host, path in paths.items()}
        assert observed['linux'].keys() == observed['windows'].keys()
        affected, count = 0, 0
        for row_id in sorted(observed['linux']):
            delta = list(differences(observed['linux'][row_id]['result'], observed['windows'][row_id]['result']))
            if delta:
                affected += 1
                count += len(delta)
                indices = []
                for item in delta:
                    key = json.dumps(item, sort_keys=True)
                    if key not in unique: unique[key] = len(unique)
                    indices.append(unique[key])
                rows.append({'variant': variant, 'row': row_id, 'difference_site_indices': indices})
                all_differences.extend(delta)
        assert affected == 90 - original['variants'][variant]['exact_cross_host_equal_rows']
        variants[variant] = {'rows': len(observed['linux']), 'exact_equal_rows': 90-affected, 'differing_rows': affected, 'differing_scalar_occurrences': count}
    linux_build = load(args.linux_campaign_root / 'build-receipt.json')
    windows_build = load(args.windows_campaign_root / 'build-receipt.json')
    compilers = {'linux': compiler_fields(linux_build['rustc']), 'windows': compiler_fields(windows_build['rustc'])}
    compiler_equal = all(compilers['linux'][field] == compilers['windows'][field] for field in ['commit-hash', 'commit-date', 'release', 'LLVM version'])
    only_vec_f32 = all(d.get('declared_vector_component') and d.get('same_when_rounded_to_f32') for d in all_differences)
    pairs = Counter((d['linux'], d['windows'], d['exact_f32_value'], d['linux_f32_bits_hex']) for d in all_differences if d['kind'] == 'parsed-float-bits')
    result = {
        'schema': 'rapier-addon-cross-host-json-precision-review/v1',
        'reviewed_utc': datetime.now(timezone.utc).isoformat(),
        'review_script_sha256': sha(__file__), 'original_review_sha256': sha(args.original_review),
        'original_exact_review_unchanged': True, 'source_commit': original['source_commit'],
        'run_ids': {'linux': 46558576195, 'windows': original['run_id']},
        'campaign_sha256': inputs, 'compilers': compilers, 'compiler_commit_release_llvm_equal': compiler_equal,
        'excluded_observation_fields': sorted(EXCLUDED), 'variants': variants,
        'differing_rows': len(rows), 'differing_scalar_occurrences': len(all_differences),
        'max_absolute_parsed_json_delta': max(d.get('absolute_delta', 0) for d in all_differences),
        'all_differences_are_declared_vector_components_with_identical_f32_rounding': only_vec_f32,
        'unique_value_pairs': [{'linux': a, 'windows': b, 'exact_f32_value': v, 'f32_bits_hex': bits, 'occurrences': n} for (a,b,v,bits),n in sorted(pairs.items())],
        'unique_difference_sites': [json.loads(key) for key in unique], 'affected_rows': rows,
        'source_evidence': {
            'fixture': {'path': 'addon-removal/probe.gd', 'sha256': 'aff702fac5f227ead9bc5a614dcb439498d1b9d9a757cc9be82df70a11f5ad6a', 'state_of': 'Position and linear velocity are Vector2 components; observation uses JSON.stringify(result) with its defaults.'},
            'godot_commit': GODOT,
            'json': {'url': 'https://github.com/godotengine/godot/blob/' + GODOT + '/core/io/json.cpp', 'finding': 'JSON.stringify defaults full_precision=false. The float branch computes precision from magnitude and calls String::num; full_precision uses String::num_scientific. Both branches serialize either sign of exactly zero as 0.0.'},
            'number_format': {'url': 'https://github.com/godotengine/godot/blob/' + GODOT + '/core/string/ustring.cpp', 'finding': 'String::num formats through snprintf. MINGW_ENABLED or _MSC_VER aliases snprintf to _snprintf_s. String::num_scientific uses grisu2::to_chars.'},
            'vector_type': {'url': 'https://github.com/godotengine/godot/blob/' + GODOT + '/core/math/vector2.h', 'finding': 'Vector2 components are real_t, which defaults to float unless REAL_T_IS_DOUBLE is selected.'},
        },
        'verdict': 'EXACT_JSON_DIFFERS_BUT_OBSERVED_VECTOR_VALUES_ARE_F32_EQUIVALENT' if only_vec_f32 and compiler_equal else 'REQUIRES_FURTHER_REVIEW',
        'interpretation': 'The observed differences are consistent with default JSON formatting of the same f32 values. This is a source-backed interpretation, not a direct capture of original engine bits.',
        'limits': ['Original 318/360 exact parsed observation equality remains unchanged; no tolerance is substituted in that gate.', 'Mapping a parsed JSON number to f32 is an analysis step, not a new physics execution or retained original bit capture.', 'JSON formatting collapses signed zero and loses precision; these observations alone cannot prove equality of all engine state.', 'These isolated addon controls do not diagnose the synthesis owner\'s earlier coupled-platform differences.'],
    }
    args.output.write_text(json.dumps(result, indent=2) + '\n', encoding='utf-8')
    print(json.dumps({k: result[k] for k in ['verdict','differing_rows','differing_scalar_occurrences','max_absolute_parsed_json_delta','compiler_commit_release_llvm_equal']}))
    return int(not (only_vec_f32 and compiler_equal))

if __name__ == '__main__': raise SystemExit(main())
