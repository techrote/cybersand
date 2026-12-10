#!/usr/bin/env python3
"""Exact B-source, ANGLE-only coordinate banks for pure value_noise calls.

This is an unselected experiment. The complete old source reconstructs exactly;
native GL preprocesses to the original B token stream. Every selected ID keeps
its original eligible noise-call population and each call's coordinate arithmetic.
"""
from __future__ import annotations

import argparse
import hashlib
import importlib.util
import json
from pathlib import Path
import re
import subprocess

BASE = 'cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f'
BASE_TREE = '907bb921f42375afae6b2b909019b5682c7a3ecc'
BASE_SHA = '884200e385a08a6d89e54e55fe48f970ff5cfa7d30e3df7e317d080c77abc673'
SHADER = 'godot/shaders/material_palette.gdshader'
EXPECTED_BUILDING = {82:5,83:3,87:2,88:2,91:2,93:1,94:1,95:2,97:1,98:2,
    99:2,102:3,103:1,105:1,107:1,108:1,109:2,111:1,114:1,115:1,116:1,
    117:1,118:2,119:1,123:1,124:2,125:1,126:1,127:1,128:1,131:1}
EXPECTED_FLAIR = {1:1,4:3,5:3,11:1,17:1,27:1,28:1,29:2,30:1,31:1,
                  32:1,33:1,35:1,38:1,47:1,48:4}
TIME_CASES = {4,5,30,35}


def require(value, message):
    if not value:
        raise ValueError(message)


def sha(value):
    return hashlib.sha256(value.encode()).hexdigest()


def masked(text):
    return re.sub(r'//[^\n]*|/\*.*?\*/',
        lambda match: ''.join('\n' if c == '\n' else ' ' for c in match[0]), text, flags=re.S)


def tokens(text):
    return re.findall(r'[A-Za-z_]\w*|(?:\d+\.\d*|\.\d+|\d+)(?:[eE][+-]?\d+)?|[^\s]', masked(text))


def close(text, start, opening='{', closing='}'):
    require(text[start] == opening, 'Delimiter start differs')
    depth, end = 1, start + 1
    while depth and end < len(text):
        depth += (text[end] == opening) - (text[end] == closing)
        end += 1
    require(depth == 0, 'Unclosed original delimiter')
    return end


def function(text, name):
    signature = 'vec4 ' + name + '('
    require(text.count(signature) == 1, 'Missing or duplicate original function')
    start = text.index(signature)
    begin = text.index('{', start)
    return start, begin, close(masked(text), begin)


def conditions(body):
    clean = masked(body)
    scopes = []
    for match in re.finditer(r'\bif\s*\(', clean):
        begin = clean.index('(', match.start())
        end = close(clean, begin, '(', ')')
        expression = body[begin + 1:end - 1]
        statement = end
        while clean[statement].isspace():
            statement += 1
        finish = close(clean, statement) if clean[statement] == '{' else clean.index(';', statement) + 1
        scopes.append((statement, finish, expression))
        after = finish
        while after < len(clean) and clean[after].isspace():
            after += 1
        if clean[after:after + 4] == 'else':
            other = after + 4
            while clean[other].isspace():
                other += 1
            if clean[other] == '{':
                scopes.append((other, close(clean, other), '!(' + expression + ')'))
    return scopes


def case_bodies(body, kind):
    clean = masked(body)
    result = []
    for match in re.finditer(r'(?:case\s+\d+\s*:\s*)+\{', clean):
        begin = match.end() - 1
        end = close(clean, begin)
        if re.search(r'\bswitch\s*\(', clean[begin:end]):
            continue
        ids = [int(value) for value in re.findall(r'case\s+(\d+)', match[0])]
        if kind == 'building' and min(ids) < 81:
            continue
        result.append((ids, begin, end))
    flattened = [identity for ids, _, _ in result for identity in ids]
    require(len(flattened) == len(set(flattened)), 'Original material/flair cases overlap')
    return result


def rewrite_function(original, kind):
    name = 'apply_building_finish' if kind == 'building' else 'apply_material_flair'
    selector = 'id' if kind == 'building' else 'flair'
    start, begin, end = function(original, name)
    body = original[begin:end]
    clean = masked(body)
    immutable_body = clean
    if kind == 'building':
        for declaration in ('float along = g.along;', 'float across = g.across_world;'):
            require(immutable_body.count(declaration) == 1, 'Original geometry alias differs')
            immutable_body = immutable_body.replace(declaration, '', 1)
    require(not re.search(r'\b(?:pixel|along|across|condition|material_id|flair|id)\s*(?:\+=|-=|\*=|/=|=(?!=))',
                         immutable_body[1:]), 'Original immutable coordinate/selector parameter was modified')
    groups, excluded, replacements = [], [], []
    prefix = 'CYBER_NOISE_BANK_' + kind.upper()
    time_macro = prefix + '_TIME'
    require(prefix not in original, 'Noise-bank name already exists')
    for ids, case_begin, case_end in case_bodies(body, kind):
        source = body[case_begin:case_end]
        current = masked(source)
        guards = conditions(source)
        selected = []
        for hit in re.finditer(r'\bvalue_noise\s*\(', current):
            opening = current.index('(', hit.start())
            finish = close(current, opening, '(', ')')
            argument = source[opening + 1:finish - 1]
            identifiers = set(re.findall(r'\b[A-Za-z_]\w*\b', argument))
            allowed = {'pixel','along','across','vec2','floor','x','y'}
            if kind == 'flair':
                allowed |= {'t','presentation_time'}
            eligible = identifiers <= allowed
            row = {'ids':ids, 'original_call':source[hit.start():finish], 'argument':argument,
                   'nested_conditions':[condition for left,right,condition in guards if left < hit.start() < right],
                   'original_line':original[:begin + case_begin + hit.start()].count('\n') + 1}
            if not eligible:
                excluded.append(row)
                continue
            expected_guard = (['condition > 0.02'] if kind == 'flair' and ids[0] in {4,5}
                else ['material_id == 27 && condition > 0.02'] if kind == 'flair' and ids == [33] else [])
            require(row['nested_conditions'] == expected_guard, 'Original noise eligibility differs')
            slot = len(selected)
            macro = prefix + '_' + '_'.join(map(str, ids)) + '_' + str(slot)
            row.update(slot=slot, macro=macro)
            replacements.append((case_begin + hit.start(), case_begin + finish, macro, row['original_call']))
            selected.append(row)
        if not selected:
            continue
        require(all(row['nested_conditions'] == selected[0]['nested_conditions'] for row in selected),
                'One case has unequal selected-call eligibility')
        moved_time = kind == 'flair' and ids[0] in TIME_CASES
        if moved_time:
            declaration = 'float t = presentation_time();'
            require(ids == [ids[0]] and source.count(declaration) == 1, 'Original pure time declaration differs')
            position = source.index(declaration) + len('float t = ')
            replacements.append((case_begin + position, case_begin + position + len('presentation_time()'),
                                 time_macro, 'presentation_time()'))
        require(not any('t' in set(re.findall(r'\b[A-Za-z_]\w*\b', row['argument'])) for row in selected)
                or moved_time, 'Branch-local time was not retained')
        groups.append({'ids':ids, 'calls':selected, 'moved_time':moved_time})
    actual = {identity:len(group['calls']) for group in groups for identity in group['ids']}
    require(actual == (EXPECTED_BUILDING if kind == 'building' else EXPECTED_FLAIR), 'Complete eligible case population differs')
    require(len(excluded) == (3 if kind == 'building' else 0), 'Dependent literal noise population differs')
    slots = max(actual.values())
    require(slots == (5 if kind == 'building' else 4), 'Bounded coordinate slot population differs')
    altered = body
    for left,right,replacement,_ in sorted(replacements, reverse=True):
        altered = altered[:left] + replacement + altered[right:]
    definitions = []
    for group in groups:
        for row in group['calls']:
            definitions.extend(['#ifdef CYBER_BOUNDED_CROSSFADE', '#define ' + row['macro'] + ' shared_' + kind + '_noise_' + str(row['slot']),
                '#else', '#define ' + row['macro'] + ' ' + row['original_call'], '#endif'])
    if kind == 'flair':
        definitions.extend(['#ifdef CYBER_BOUNDED_CROSSFADE', '#define ' + time_macro + ' shared_flair_noise_time',
                            '#else', '#define ' + time_macro + ' presentation_time()', '#endif'])
    prelude = ['#ifdef CYBER_BOUNDED_CROSSFADE',
        '\t// Exact original coordinate expressions and eligibility; pure noise kernel shared by ordinal.']
    for slot in range(slots):
        stem = 'shared_' + kind + '_noise_' + str(slot)
        prelude += ['\tvec2 ' + stem + '_point = vec2(0.0);', '\tbool ' + stem + '_active = false;',
                    '\tfloat ' + stem + ' = 0.0;']
    if kind == 'flair':
        prelude.append('\tfloat shared_flair_noise_time = 0.0;')
    prelude.append('\tswitch (' + selector + ') {')
    for group in groups:
        for identity in group['ids']:
            prelude.append('\t\tcase ' + str(identity) + ':')
        prelude.append('\t\t{')
        guard = group['calls'][0]['nested_conditions']
        indent = '\t\t\t'
        if guard:
            prelude.append(indent + 'if (' + guard[0] + ') {')
            indent += '\t'
        if group['moved_time']:
            prelude += [indent + 'float t = presentation_time();', indent + 'shared_flair_noise_time = t;']
        for row in group['calls']:
            stem = 'shared_' + kind + '_noise_' + str(row['slot'])
            prelude += [indent + stem + '_point = ' + row['argument'] + ';', indent + stem + '_active = true;']
        if guard:
            prelude.append('\t\t\t}')
        prelude += ['\t\t\tbreak;', '\t\t}']
    prelude += ['\t\tdefault: break;', '\t}']
    for slot in range(slots):
        stem = 'shared_' + kind + '_noise_' + str(slot)
        prelude.append('\tif (' + stem + '_active) ' + stem + ' = value_noise(' + stem + '_point);')
    prelude += ['#endif', '']
    prelude_text = '\n'.join(prelude)
    anchor = ('\t// ---- woods, fibres and combustible polymers (81-97) ----' if kind == 'building'
              else '\t#ifdef CYBER_BOUNDED_CROSSFADE\n\t// Exact integer buckets bound this existing flair switch only.')
    require(altered.count(anchor) == 1, 'Original bank placement anchor differs')
    altered = altered.replace(anchor, prelude_text + anchor, 1)
    restored = altered.replace(prelude_text, '', 1)
    for _,_,replacement,literal_call in sorted(replacements, key=lambda item:len(item[2]), reverse=True):
        restored = restored.replace(replacement, literal_call)
    require(restored == body, 'Original complete function body did not reconstruct exactly')
    definitions_text = '\n'.join(definitions) + '\n'
    names = sorted({replacement for _,_,replacement,_ in replacements})
    undef = '\n' + '\n'.join('#undef ' + name for name in names) + '\n'
    result = original[:start] + definitions_text + original[start:begin] + altered + undef + original[end:]
    proof = {'function':name, 'source_body_sha256':sha(body), 'coordinate_slots':slots,
        'eligible_source_calls':sum(len(group['calls']) for group in groups),
        'eligible_emitted_calls_before':sum(actual.values()), 'literal_dependent_source_calls':excluded,
        'per_ID_call_counts':actual, 'groups':groups, 'whole_original_function_reconstructs':True,
        'coordinate_and_noise_arithmetic':'Original exact expressions and unchanged value_noise helper; independent pure evaluations are moved before the original branch arithmetic.',
        'nested_guards':'Original exact predicate expressions; inactive slots never call value_noise',
        'original_time_getter_calls_moved':4 if kind == 'flair' else 0}
    return result, proof


def transform(original):
    require(sha(original) == BASE_SHA, 'Only exact published B canonical shader is admitted')
    building, building_proof = rewrite_function(original, 'building')
    candidate, flair_proof = rewrite_function(building, 'flair')
    return candidate, [building_proof, flair_proof]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', type=Path, default=Path(__file__).resolve().parents[3])
    parser.add_argument('--apply', action='store_true')
    parser.add_argument('--output', type=Path, required=True)
    args = parser.parse_args()
    root = args.root.resolve(strict=True)
    original = subprocess.check_output(['git','-C',str(root),'show',BASE + ':' + SHADER]).decode()
    candidate, proof = transform(original)
    helper = root / 'tools/admission_003/completion_004/performance/verify_bucketed_switches.py'
    spec = importlib.util.spec_from_file_location('original_variant_seals', helper)
    guard = importlib.util.module_from_spec(spec); spec.loader.exec_module(guard)
    before, after = guard.hashes(original), guard.hashes(candidate)
    if args.apply:
        (root / SHADER).write_text(candidate)
    require((root / SHADER).read_text() == candidate, 'Shader differs from proved experiment')
    for name in guard.REGISTRIES:
        value = subprocess.check_output(['git','-C',str(root),'show',BASE + ':' + name]).decode()
        for key in before:
            value = value.replace(before[key], after[key])
        if args.apply:
            (root / name).write_text(value)
        require((root / name).read_text() == value, 'Exact source-bound variant registry differs')
    result = {'schema':'cybersand.completion005.noise-bank-source.v1','status':'PASS source construction only',
        'base_source':BASE,'base_tree':BASE_TREE,'source_hashes':after,'functions':proof,
        'native_GL_requirement':'Must independently preprocess exactly to B; no native endpoint arithmetic change',
        'selected_eight_ID_dispatch_preserved':True,'actual_emitted_compiler':'NOT RUN','strict_numerical':'NOT RUN',
        'Main60':'NOT RUN','application_admission':False}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    args.output.write_text(json.dumps(result,indent=2)+'\n')
    print(json.dumps({'status':result['status'],'source_hashes':after,
        'source_calls':[row['eligible_source_calls'] for row in proof], 'shared_slots':[row['coordinate_slots'] for row in proof]}))


if __name__ == '__main__':
    main()
