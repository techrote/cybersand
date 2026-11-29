"""Mission-scoped reuse of the accepted complete native build-custody reader.

The PUBPRES implementation and its historical admission remain unchanged. This
module loads a private copy of its generic native reader, gives the resulting
qualification overlay its own explicit identity, and retains all original
source, dependency, toolchain and byte-equivalence checks.
"""
from __future__ import annotations

import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
MISSION = 'OBJECTSHARD-M4-MAINLINE-CONVERGENCE-001'
ACCEPTED_MAIN = 'ac17b84c269614e161a387eca255b3d8d199de12'
OWNER_REFERENCE = 'ccdfbfbe2ba12da2cdb6487efbf74bb3df303b0b'
QUALIFIED_M4 = 'ba6d8de45bd4d38717d92bdece7153bff115c0f0'
SCHEMA = 'objectshard-mainline-native-overlay-v1'

_spec = importlib.util.spec_from_file_location(
    '_objectshard_accepted_native_custody', ROOT / 'tools/pubpres_mainline/common.py')
_reader = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_reader)
_reader.MISSION = MISSION
_reader.ACCEPTED_MAIN = ACCEPTED_MAIN
_reader.OWNER_REFERENCE = OWNER_REFERENCE
_reader.SCHEMA = SCHEMA

for _name in ('HEX40', 'HEX64', 'NATIVE', 'MANIFEST', 'RAPIER', 'SELECTORS', 'OVERRIDE',
              'require', 'digest', 'canonical', 'write_json', 'git', 'source_identity',
              'platform_name', 'runtime_record', 'derived_manifest', 'install_runtime',
              'observed_runtime', 'selected_environment'):
    globals()[_name] = getattr(_reader, _name)


def admit_source(source: Path) -> dict:
    """Require both frozen intake histories; do not infer physical acceptance."""
    identity = source_identity(source)
    for ancestor in (ACCEPTED_MAIN, OWNER_REFERENCE, QUALIFIED_M4):
        git(source, 'merge-base', '--is-ancestor', ancestor, identity['source_commit'])
    for name in ('godot/scripts/object_shard_m4_runtime.gd',
                 'godot/scripts/object_shard_m4_workbench_port.gd',
                 'godot/shaders/material_palette.gdshader',
                 'godot/scripts/persistent_areas_main.gd'):
        # A missing retained feature is an admission failure, not evidence that
        # a test may be silently omitted from this combined programme.
        git(source, 'cat-file', '-e', identity['source_commit'] + ':' + name)
    return {**identity, 'accepted_main': ACCEPTED_MAIN, 'm4_intake': OWNER_REFERENCE,
            'qualified_m4_reference': QUALIFIED_M4,
            'physical_owner_acceptance': 'not transferred; owner pending',
            'objectshard_default_enabled': False, 'rigid_body_capacity': 16}
