#!/usr/bin/env python3
"""Independent admitted absorption delta on the preserved original atlas shader.

The historical shader/atlas remain unchanged. This additional reference applies
only the separately admitted Sand/Dust/Gunpowder condition contract to the old
full material finish. It is never generated from a candidate image or shader.
"""
from __future__ import annotations

import hashlib
from pathlib import Path

BASELINE_SHA256 = '3d9ee3b04ce6eee03490ad2c4af1f487f208e9ff0db31e6d514127633c2e0fef'
CANDIDATE_SHA256 = '919002df8afc79f7b4ed6f0d8139e84e51a18f7a05ecaf7f5867bcc9fd919396'
ABSORPTION_REFERENCE_SHA256 = 'b9b336954c947b238aad879543d755b52545e1df73c6b1a49554ea5c2ac8dbae'
MATERIALS = (2, 14, 26)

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
RETURN_SEAM = '\treturn apply_neighbour_relief(colour, material_id, neighbours);\n}'
REFERENCE_RETURN = ('\tcolour = apply_neighbour_relief(colour, material_id, neighbours);\n'
                    '\treturn admission_absorption_reference(colour, material_id, condition);\n}')


def reference_source(original: bytes) -> bytes:
    if hashlib.sha256(original).hexdigest() != BASELINE_SHA256:
        raise ValueError('Absorption reference requires the exact unchanged historical shader')
    code = original.decode('utf-8')
    if code.count('vec4 material_colour(') != 1 or code.count(RETURN_SEAM) != 1:
        raise ValueError('Historical complete-finish source seams changed')
    return code.replace('vec4 material_colour(', REFERENCE_HELPER + 'vec4 material_colour(', 1).replace(
        RETURN_SEAM, REFERENCE_RETURN, 1).encode('utf-8')


def verify_historical_delta(baseline: Path, candidate: Path) -> dict:
    """Keep every original raw pixel outside the three admitted IDs exact."""
    import numpy as np
    import compare_pace003_palette_atlas as atlas
    old, current = atlas.load(baseline), atlas.load(candidate)
    if old['shader_sha256'] != BASELINE_SHA256 or current['shader_sha256'] != CANDIDATE_SHA256:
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
            raise ValueError('Historical byte delta escaped admitted absorption materials')
        changed_ids.update(ids)
        frames.append({'index': left['index'], 'raw_changed_pixels': int(different.sum()), 'material_ids': sorted(ids)})
    if changed_ids != set(MATERIALS):
        raise ValueError('Historical shader was not a positive untinted adverse control for every absorbing material')
    return {'status': 'passed', 'material_ids': list(MATERIALS), 'frames': frames,
            'scope': 'Unchanged original raw pixels outside the admitted three-material semantic delta; complete tinted pixels have a separate byte-exact reference obligation'}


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
            'scope': 'All original132 IDs and16 frames retained, actual full candidate byte-exact against independent admitted absorption reference; original untinted failure preserved'}
