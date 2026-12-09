#!/usr/bin/env python3
"""Exact source-bound integer classification proof; no rendered/performance pass."""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess

BASE = '4ef3b80abec9ffb29186467ba11258abb538ef3b'
BASE_TREE = 'f22108570a1da921814793ddae503590a213b89d'
SHADER = 'godot/shaders/material_palette.gdshader'
BASE_SHA = '8f8c6021b259f9e5eddf2ddbd463796951cf8d13f5295e5b2d8da7b934a67349'
ROOT = Path(__file__).resolve().parents[4]
SOLID = {1, 7, 9, 13, 28, 29, 31, 35}
LIQUID = {3, 8, 12, 16, 20, 21, 24, 30, 32, 33, 36}


def sha(raw):
    return hashlib.sha256(raw).hexdigest()


def require(condition, message):
    if not condition:
        raise ValueError(message)


def body(source, name):
    matches = list(re.finditer(r'bool ' + name + r'\(int material_id\) \{.*?\n\}', source, re.S))
    require(len(matches) == 1, 'Predicate source boundary is not unique: ' + name)
    return matches[0]


def tokens(source):
    return re.sub(r'\s+', '', re.sub(r'//[^\n]*|/\*.*?\*/', '', source, flags=re.S))


def prove(root):
    original = subprocess.check_output(['git', '-C', str(root), 'show', BASE + ':' + SHADER])
    require(sha(original) == BASE_SHA, 'Frozen original shader changed')
    require(subprocess.check_output(['git', '-C', str(root), 'rev-parse', BASE + '^{tree}'], text=True).strip() == BASE_TREE,
            'Frozen original tree changed')
    current = (root / SHADER).read_bytes()
    old, new = original.decode(), current.decode()
    last = re.findall(r'const int LAST_MATERIAL_ID = (\d+);', old)
    require(last == ['131'], 'Original solid high range changed')
    require(set(map(int, re.findall(r'material_id == (\d+)', body(old, 'is_relief_solid')[0]))) == SOLID,
            'Original solid enumeration differs')
    require(set(map(int, re.findall(r'material_id == (\d+)', body(old, 'is_liquid_surface')[0]))) == LIQUID,
            'Original liquid enumeration differs')
    expected_solid = '''bool is_relief_solid(int material_id) {
        if (material_id >= 38) return material_id <= LAST_MATERIAL_ID;
        uint bit = uint(material_id);
        uint members = bit < uint(32) ? ((uint(0xb000) << uint(16)) | uint(0x2282)) : uint(0x00000008);
        return bit < uint(38) && ((members >> (bit & uint(31))) & uint(1)) != uint(0);
    }'''
    expected_liquid = '''bool is_liquid_surface(int material_id) {
        uint bit = uint(material_id);
        uint members = bit < uint(32) ? ((uint(0x4131) << uint(16)) | uint(0x1108)) : uint(0x00000013);
        return bit <= uint(36) && ((members >> (bit & uint(31))) & uint(1)) != uint(0);
    }'''
    restored = new
    predicate_hashes = {}
    for name, expected in [('is_relief_solid', expected_solid), ('is_liquid_surface', expected_liquid)]:
        before, after = body(old, name), body(restored, name)
        require(tokens(after[0]) == tokens(expected), 'Candidate predicate differs from proved exact grammar: ' + name)
        predicate_hashes[name] = {'original':sha(before[0].encode()), 'candidate':sha(after[0].encode())}
        restored = restored[:after.start()] + before[0] + restored[after.end():]
    require(restored.encode() == original, 'Bytes outside the two predicates changed')
    solid_masks = [sum(1 << (item - word * 32) for item in SOLID if word * 32 <= item < (word + 1) * 32) for word in (0, 1)]
    liquid_masks = [sum(1 << (item - word * 32) for item in LIQUID if word * 32 <= item < (word + 1) * 32) for word in (0, 1)]
    require(solid_masks == [0xb0002282, 0x8] and liquid_masks == [0x41311108, 0x13], 'Masks differ from literal original sets')
    halves = [(0xb000, 0x2282), (0x4131, 0x1108)]
    require(all(0 <= value <= 65535 for pair in halves for value in pair), 'Constructor input exceeds exact16-bit bound')
    require([(high << 16) | low for high, low in halves] == [solid_masks[0], liquid_masks[0]], 'Split words do not reconstruct literal masks')
    def candidate_solid(value):
        if value >= 38:
            return value <= 131
        bit = value & 0xffffffff
        members = solid_masks[0 if bit < 32 else 1]
        return bit < 38 and (members >> (bit & 31)) & 1 != 0
    def candidate_liquid(value):
        bit = value & 0xffffffff
        members = liquid_masks[0 if bit < 32 else 1]
        return bit <= 36 and (members >> (bit & 31)) & 1 != 0
    values = set(range(-257, 513)) | {-2**31, -2**31 + 1, 2**31 - 2, 2**31 - 1}
    for bit in range(31):
        for offset in (-2, -1, 0, 1, 2):
            values.add(2**bit + offset); values.add(-2**bit + offset)
    values = sorted(v for v in values if -2**31 <= v <= 2**31 - 1)
    for value in values:
        require(candidate_solid(value) == (value in SOLID or 38 <= value <= 131), 'Solid truth differs: ' + str(value))
        require(candidate_liquid(value) == (value in LIQUID), 'Liquid truth differs: ' + str(value))
        require(0 <= ((value & 0xffffffff) & 31) <= 31, 'Shift is undefined')
    # This is a complete integer-domain proof, not an assertion that sampling
    # signed extremes exhausts 2**32 values: the domain partitions below cover
    # every input, and every finite middle value is enumerated explicitly.
    for value in range(38):
        require(candidate_solid(value) == (value in SOLID), 'Middle solid partition differs')
        require(candidate_liquid(value) == (value in LIQUID), 'Middle liquid partition differs')
    return {'schema':'cybersand.completion004.integer-predicate-proof.v1', 'status':'PASS',
            'base_source':BASE, 'base_tree':BASE_TREE, 'original_shader_sha256':BASE_SHA,
            'candidate_shader_sha256':sha(current), 'outside_two_predicates_byte_identical':True,
            'predicate_hashes':predicate_hashes, 'original_solid_ids':sorted(SOLID),
            'original_liquid_ids':sorted(LIQUID), 'solid_masks':solid_masks, 'liquid_masks':liquid_masks,
            'explicit_truth_inputs':values, 'explicit_predicate_comparisons':len(values)*2,
            'all_material_ids_0_through255_checked':True,
            'mask_constructor_literals_at_most65535_and_exact_in_float32':True,
            'failed_large_literal_candidate':'ed6f59f642bdfc31a3c9e9b6e56746811209bfb8',
            'Godot_translation_requires_separate_actual_execution':True,
            'signed32_partition_proof':[
                '[-2**31,-1]: uint conversion is at least2**31; both low-ID guards fail, original enumerations and high solid range also fail.',
                '[0,37]: every value explicitly enumerated; bitsets are independently generated from the original literal ID sets.',
                '[38,131]: original solid high range remains literally unchanged; liquid upper guard fails.',
                '[132,2**31-1]: original solid upper bound and liquid upper guard both fail.'
            ], 'every_shift_masked_0_through31_independent_of_short_circuit':True,
            'all_float_colour_sampling_history_and_body_source_unchanged':True,
            'renderer_execution':False, 'performance_qualified':False, 'admission':False}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=ROOT)
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    report = prove(args.root.resolve())
    report['proof_reader_sha256'] = sha(Path(__file__).read_bytes())
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2, sort_keys=True) + '\n')
    print(json.dumps({key:report[key] for key in ['status','candidate_shader_sha256','explicit_predicate_comparisons']}))


if __name__ == '__main__':
    main()
