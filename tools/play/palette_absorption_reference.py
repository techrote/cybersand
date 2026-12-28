#!/usr/bin/env python3
"""Independent admitted absorption delta on the preserved original atlas shader.

The historical shader/atlas remain unchanged. This additional reference applies
the separately admitted contracts to the old full material finish: the Sand/Dust/
Gunpowder condition tint, the burn law of the 235-material expansion, where a
burning cell goes from a bright front to charred over its own fuel's span, and the
broken rock that replaced coursed Stone in COLLAPSE-THEATRE-24. The District
reference also models exposed Lava and parent-coloured debris. It is never
generated from a candidate image or shader.
"""
from __future__ import annotations

import hashlib
from pathlib import Path

BASELINE_SHA256 = '3d9ee3b04ce6eee03490ad2c4af1f487f208e9ff0db31e6d514127633c2e0fef'
PRE_DISTRICT_CANDIDATE_SHA256 = 'a4284bd2e3a8cb112620517b6e3edc5651649a653ef0922efd15810910116d63'
PRE_DISTRICT_REFERENCE_SHA256 = 'a65ad12357b3de5a15c5966e0bc6462987a93e9e87f503494b9189e5d3a52e9d'
CANDIDATE_SHA256 = '05fc00e3352d2879c24481faf194dfffab0330b9078089d912686daf6e3906c1'
# The reaction catalogue extends the state-look dispatch only above ID 317.
# The sealed 0..131 atlas must still match the same independent reference.
REACTION_CANDIDATE_SHA256 = 'b642c0cad45649f5717975d4874ca3adb8eec50658f0b0d865b9208accfe8476'
REGISTERED_CANDIDATE_SHA256 = frozenset((CANDIDATE_SHA256, REACTION_CANDIDATE_SHA256))
ABSORPTION_REFERENCE_SHA256 = '67f188032c8d220d178814d5295f38b2174c446c3f6fa51247d9a34b67446c9e'
ABSORBING = (2, 14, 26)
# Wood, timber, thatch and the combustible building materials.
BURNING = (7, 46, 47) + tuple(range(81, 98))
BROKEN = (13,)
DISTRICT = (8, 29)  # Lava cooling and Rust with parent provenance
MATERIALS = tuple(sorted(ABSORBING + BURNING + BROKEN + DISTRICT))

# Transcribed from the burn countdown of material_lifecycle.hpp fuel_profile():
# condition starts at the fuel's full span and falls to zero.
HISTORICAL_BURN_HEAD = 'vec4 apply_burn(vec4 colour, vec2 pixel, float condition) {'
HISTORICAL_BURN_CALL = 'apply_burn(colour, pixel, condition)'
BURN_CALLS = {'vec4 apply_building_finish(': ('id', 16), 'vec4 apply_structured_fill(': ('material_id', 2)}
# Timber and thatch grain carried their own copy of the historical law inline.
INLINE_BURN_CALLER = 'vec4 apply_material_flair('
INLINE_BURN_HEAD = '\t\tif (condition > 0.02) { // burn progress: ember cracks and char'
BURN_REFERENCE = '''float admission_burn_span(int id) {
\tif (id == 47 || id == 86 || id == 89 || id == 92 || id == 93 || id == 94) return 72.0;
\tif (id == 90 || id == 91 || id == 97) return 120.0;
\tif (id == 83 || id == 84 || id == 85 || id == 95 || id == 96) return 240.0;
\treturn 200.0;
}

vec4 apply_burn(vec4 colour, int id, vec2 pixel, float condition) {
\tif (condition <= 0.002) return colour;
\tfloat t = presentation_time();
\tfloat spent = 1.0 - clamp(condition * 255.0 / admission_burn_span(id), 0.0, 1.0);
\tfloat vein = abs(value_noise(pixel / 6.0) - 0.5) + abs(value_noise(pixel / 2.5 + vec2(13.0)) - 0.5) * 0.35;
\tfloat cracks = 1.0 - smoothstep(0.02, 0.11, vein);
\tfloat pulse = 0.55 + 0.45 * value_noise(pixel / 4.0 + vec2(t * 1.1, t * 0.5));
\tfloat front = 1.0 - smoothstep(0.08, 0.42, spent);
\tfloat charred = smoothstep(0.05, 0.55, spent);
\tvec3 char_colour = vec3(0.07, 0.05, 0.045) * (0.8 + cheap_hash(floor(pixel / 2.0)) * 0.4);
\tcolour.rgb = mix(colour.rgb, char_colour, 0.30 + charred * 0.58);
\tcolour.rgb = mix(colour.rgb, heat_ramp(0.34 + pulse * 0.50), max(cracks * pulse * (1.0 - spent * 0.55), front * (0.45 + 0.35 * pulse)));
\treturn colour;
}'''

# Independently transcribed from the admitted material-primitives contract:
# amount occupies bits0..5, liquid slot bits6..7; half capacity saturates tint.
# It acts after the original complete finish and before original interpolation.
REFERENCE_HELPER = '''vec4 admission_absorption_reference(vec4 value, int id, float state) {
\tif ((id == 2 || id == 14 || id == 26) && state > 0.002) {
\t\tint packed = int(round(state * 255.0));
\t\tfloat wet = float(packed & 63) / 63.0;
\t\tvec3 tint = vec3(0.46, 0.47, 0.54);
\t\tif (id == 2 && (packed >> 6) == 1) tint = vec3(0.60, 0.57, 0.53);
\t\tif (id == 14) tint = vec3(0.55, 0.42, 0.34);
\t\tif (id == 26) tint = vec3(0.62, 0.66, 0.78);
\t\tvalue.rgb *= mix(vec3(1.0), tint, clamp(wet * 2.0, 0.0, 1.0));
\t}
\treturn value;
}

'''
# Transcribed from the owner's direction that Stone is rubble, never masonry. Grey
# from 0.25 to 0.56 by grain, lump and, when coarse, a broad cloud; a few cells sit
# in shadow. State 2, one 255th each, is a collapse's own debris: finer lumps, more
# grain, one cell in eleven brick red. The colour given to it does not matter.
STONE_REFERENCE = '''vec4 admission_stone_reference(vec4 value, vec2 pixel, float state) {
\tfloat grain = cheap_hash(pixel + vec2(17.0, 5.0));
\tvec3 dark = vec3(0.25, 0.24, 0.235), pale = vec3(0.56, 0.545, 0.52);
\tif (int(round(state * 255.0)) == 2) {
\t\tfloat small = cheap_hash(floor((pixel + vec2(1.0, 0.0)) / 3.0) + vec2(41.0, 9.0));
\t\tvec3 debris = mix(dark, pale, grain * 0.55 + small * 0.45);
\t\tdebris = mix(debris, vec3(0.42, 0.23, 0.17), step(0.91, grain) * 0.8);
\t\tvalue.rgb = debris * (1.0 - step(grain, 0.10) * 0.45);
\t\treturn value;
\t}
\tfloat large = cheap_hash(floor((pixel + vec2(1.0, 0.0)) / 5.0) + vec2(41.0, 9.0));
\tfloat cloud = value_noise(pixel / 9.0 + vec2(3.0, 11.0));
\tvalue.rgb = mix(dark, pale, grain * 0.22 + large * 0.38 + cloud * 0.40) * (1.0 - step(grain, 0.05) * 0.45);
\treturn value;
}

'''
STONE_SEAM = '\tfloat condition\n) {\n\tif (flair == 0) return colour;\n'
RETURN_SEAM = '\treturn apply_neighbour_relief(colour, material_id, neighbours);\n}'
REFERENCE_RETURN = ('\tcolour = apply_neighbour_relief(colour, material_id, neighbours);\n'
                    '\treturn admission_absorption_reference(colour, material_id, condition);\n}')


def function_span(code: str, head: str) -> tuple[int, int]:
    if code.count(head) != 1:
        raise ValueError('Historical burn source seams changed')
    start = code.index(head)
    end = code.index('{', start) + 1
    depth = 1
    while depth:
        depth += {'{': 1, '}': -1}.get(code[end], 0)
        end += 1
    return start, end


def burn_source(code: str) -> str:
    """Replace the one burn law and tell each of its original callers which fuel is burning."""
    for head, (name, count) in BURN_CALLS.items():
        start, end = function_span(code, head)
        if code.count(HISTORICAL_BURN_CALL, start, end) != count:
            raise ValueError('Historical burn callers changed')
        code = code[:start] + code[start:end].replace(
            HISTORICAL_BURN_CALL, 'apply_burn(colour, ' + name + ', pixel, condition)') + code[end:]
    start, end = function_span(code, INLINE_BURN_CALLER)
    body = code[start:end]
    if body.count(INLINE_BURN_HEAD) != 2 or code.count(INLINE_BURN_HEAD) != 2:
        raise ValueError('Historical inline burn copies changed')
    while INLINE_BURN_HEAD in body:
        first = body.index(INLINE_BURN_HEAD)
        last = body.index('\n\t\t}\n', first) + len('\n\t\t}\n')
        body = body[:first] + '\t\tcolour = apply_burn(colour, material_id, pixel, condition);\n' + body[last:]
    code = code[:start] + body + code[end:]
    if HISTORICAL_BURN_CALL in code:
        raise ValueError('An unregistered historical burn caller remains')
    start, end = function_span(code, HISTORICAL_BURN_HEAD)
    return code[:start] + BURN_REFERENCE + code[end:]


def pre_district_source(original: bytes) -> bytes:
    if hashlib.sha256(original).hexdigest() != BASELINE_SHA256:
        raise ValueError('Absorption reference requires the exact unchanged historical shader')
    code = burn_source(original.decode('utf-8'))
    if code.count('vec4 material_colour(') != 1 or code.count(RETURN_SEAM) != 1:
        raise ValueError('Historical complete-finish source seams changed')
    if code.count(INLINE_BURN_CALLER) != 1 or code.count(STONE_SEAM) != 1:
        raise ValueError('Historical Stone source seams changed')
    code = code.replace(STONE_SEAM, STONE_SEAM.replace('\tif (flair', '\tif (material_id == 13) return admission_stone_reference(colour, pixel, condition);\n\tif (flair'))
    code = code.replace(INLINE_BURN_CALLER, STONE_REFERENCE + INLINE_BURN_CALLER)
    return code.replace('vec4 material_colour(', REFERENCE_HELPER + 'vec4 material_colour(', 1).replace(
        RETURN_SEAM, REFERENCE_RETURN, 1).encode('utf-8')


# The atlas contains only IDs 0..131. Its 8-bit state is independently
# interpreted as elapsed cooling for Lava and the source stock for debris.
# State 2 keeps the original iron flecks. States 3..255 except the reserved
# slot can carry provenance. Keep the two family weights as per-material
# selections (Stone/Ash and Rust/filings). Pre-folding the weights
# changes rounding on three raw samples under Mesa. The other family members
# sit outside this historical atlas and have separate full-roster coverage.
DISTRICT_REFERENCE = '''vec4 admission_district_reference(vec4 value, int id, vec2 point, float state) {
\tint source_id = int(round(255.0 * state));
\tif (id == 8 && source_id > 0) {
\t\tfloat patch_noise = value_noise(0.35 * point);
\t\tfloat cold = smoothstep(0.10, 0.63, state + 0.12 * (patch_noise - 0.5));
\t\tvalue.rgb = mix(value.rgb, vec3(0.27, 0.12, 0.10), 0.92 * cold);
\t}
\tif ((id == 13 || id == 134 || id == 29 || id == 235) && source_id > 2 && source_id != 10) {
\t\tfloat speck = cheap_hash(point + vec2(49.0, 13.0));
\t\tfloat row = (float(source_id) + 0.5) / material_lut_size.y;
\t\tvec3 parent = textureLod(material_lut, vec2(speck, row), 0.0).rgb;
\t\tif (id == 13 || id == 134) {
\t\t\tvec3 chips = parent * (0.79 + 0.48 * speck);
\t\t\tvalue.rgb = mix(value.rgb, chips, id == 134 ? 0.81 : 0.64);
\t\t} else {
\t\t\tif (source_id == 63 || source_id == 67) parent = vec3(0.49, 0.55, 0.60);
\t\t\tvec3 metal = mix(value.rgb, parent, id == 235 ? 0.88 : 0.68);
\t\t\tvalue.rgb = metal * (0.66 + 0.60 * speck);
\t\t}
\t}
\treturn value;
}

'''


def reference_source(original: bytes) -> bytes:
    historical = pre_district_source(original)
    if hashlib.sha256(historical).hexdigest() != PRE_DISTRICT_REFERENCE_SHA256:
        raise ValueError('Prior complete historical reference changed')
    code = historical.decode('utf-8')
    code = code.replace('if (int(round(state * 255.0)) == 2) {',
                        'if (int(round(state * 255.0)) >= 2) {', 1)
    code = code.replace('debris = mix(debris,', 'if (int(round(state * 255.0)) == 2) debris = mix(debris,', 1)
    code = code.replace('vec4 material_colour(', DISTRICT_REFERENCE + 'vec4 material_colour(', 1)
    return code.replace(REFERENCE_RETURN, REFERENCE_RETURN.replace(
        '\treturn admission_absorption_reference',
        '\tcolour = admission_district_reference(colour, material_id, world_pixel, condition);\n'
        '\treturn admission_absorption_reference'), 1).encode('utf-8')


def verify_historical_delta(baseline: Path, candidate: Path) -> dict:
    """Keep every original raw pixel outside the admitted IDs exact."""
    import numpy as np
    import compare_pace003_palette_atlas as atlas
    old, current = atlas.load(baseline), atlas.load(candidate)
    if old['shader_sha256'] != BASELINE_SHA256 or current['shader_sha256'] not in REGISTERED_CANDIDATE_SHA256:
        raise ValueError('Unregistered absorption differential shader identity')
    changed_ids = set()
    frames = []
    for left, right in zip(old['frames'], current['frames']):
        raw_left = (baseline / left['raw_filename']).read_bytes()
        raw_right = (candidate / right['raw_filename']).read_bytes()
        if left['raw_format'] != right['raw_format'] or len(raw_left) != len(raw_right):
            raise ValueError('Historical absorption differential format changed')
        stride = len(raw_left) // (640 * 360)
        a = np.frombuffer(raw_left, dtype='u1').reshape(360, 640, stride)
        b = np.frombuffer(raw_right, dtype='u1').reshape(360, 640, stride)
        different = np.any(a != b, axis=2)
        y, x = np.nonzero(different)
        ids = set((y // 40 * 16 + x // 40).tolist())
        if not ids.issubset(MATERIALS):
            raise ValueError('Historical byte delta escaped admitted absorption, burn, cooling and debris materials')
        changed_ids.update(ids)
        frames.append({'index': left['index'], 'raw_changed_pixels': int(different.sum()), 'material_ids': sorted(ids)})
    if changed_ids != set(MATERIALS):
        raise ValueError('Historical shader was not a positive untinted adverse control for every absorbing, burning and broken material')
    return {'status': 'passed', 'material_ids': list(MATERIALS), 'frames': frames,
            'scope': 'Unchanged original raw pixels outside the admitted absorption, burn, cooling and debris materials; complete changed pixels have a separate byte-exact reference obligation'}


def compare(baseline: Path, reference: Path, candidate: Path) -> dict:
    import compare_pace003_palette_atlas as atlas
    historical = atlas.compare(baseline, candidate)
    reference_record = atlas.load(reference)
    if reference_record['shader_sha256'] != ABSORPTION_REFERENCE_SHA256:
        raise ValueError('Unregistered independent absorption reference shader')
    expected = atlas.compare(reference, candidate)
    if historical['passed'] or not expected['passed']:
        raise ValueError('Absorption reference requires exact complete pixels and rejection of the untinted historical control')
    support = verify_historical_delta(baseline, candidate)
    return {'schema': 'palette-absorption-native-parity-v1', 'passed': True,
            'historical_comparison': historical, 'independent_absorption_reference': expected,
            'historical_delta_support': support,
            'scope': 'All original 132 IDs and 16 frames retained, actual full candidate byte-exact against independent admitted absorption reference; original untinted failure preserved'}
