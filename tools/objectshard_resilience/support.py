"""Strict shared readers for the explicitly scoped M4 resilience evaluator.

This reuses native/source/dependency custody, never broad qualification credit.
The original mainline campaign and its admission predicates are unchanged.
"""
from __future__ import annotations

import importlib.util
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[2]
_original_path = sys.path[:]
sys.path.insert(0, str(ROOT / 'tools/objectshard_mainline'))
_spec = importlib.util.spec_from_file_location('_resilience_mainline_package', ROOT / 'tools/objectshard_mainline/package.py')
legacy = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(legacy)
sys.path[:] = _original_path
common, lab, base = legacy.common, legacy.lab, legacy.base
require, digest, canonical, write_json = common.require, common.digest, common.canonical, common.write_json


def focused_driver():
    """Keep this driver distinct from the retained native reader's run_focus."""
    name = '_objectshard_resilience_focused_driver'
    path = ROOT / 'tools/objectshard_resilience/run_focus.py'
    if name not in sys.modules:
        spec = importlib.util.spec_from_file_location(name, path)
        module = importlib.util.module_from_spec(spec)
        sys.modules[name] = module
        try:
            spec.loader.exec_module(module)
        except BaseException:
            del sys.modules[name]
            raise
    module = sys.modules[name]
    require(Path(module.__file__).resolve() == path, 'Focused driver came from another source')
    return module

BASE_SOURCE = '7c247eb927c474c33d4fb7fd9e16697e3b959f67'
BASE_TREE = '0ec5027547e506010ce4da909b4dcbeb4a87a594'
BASE_ARCHIVE_SHA256 = '3b7ca40720429c3e9e78c738e93086b5103dbd48fde0c083a36b91126a31cb6c'
BASE_MANIFEST_SHA256 = 'cbed5b36e9d7525622ecdfbef9d5df081a86b7a689f9fa8fa31b4eb879555c6c'
MANIFEST = 'OBJECTSHARD-RESILIENCE-EVALUATOR.json'
SCHEMA = 'objectshard-m4-resilience-evaluator-v1'
MISSION = 'M4-RESILIENCE-001'
ENGINE_SHA256 = {'linux': {'f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75'},
                 'windows': set(base.GODOT_EXECUTABLE_SHA256.values())}

# Distinct from full admission: actual motion, both reconstructed witnesses,
# editor barriers, exact physical ownership, and Structures-off control.
CASES = {
    'test_object_shard_m4_constraint_bridge': 'objectshard-m4-constraint-bridge-v1',
    'test_object_shard_m4_motion_recovery': 'objectshard-m4-motion-recovery-protocol-v1',
    'test_object_shard_m4_completed_sample': 'objectshard-m4-completed-sample-v1',
    'test_object_shard_m4_resilience_fire': 'objectshard-m4-resilience-fire-v1',
    'test_object_shard_m4_resilience': 'objectshard-m4-resilience-workbench-v1',
    'test_object_shard_m4_coupled_recovery': 'objectshard-m4-coupled-recovery-v1',
    'test_object_shard_m4_small_fragment_chain': 'objectshard-m4-small-fragment-native-chain-v1',
    'test_object_shard_m4_sparse_parent_motion': 'objectshard-m4-sparse-parent-motion-v1',
    'test_object_shard_m4_same_world_physical_chain': 'objectshard-m4-sameworld-rapier-physical-chain-v1',
    'test_object_shard_m4_disabled_input': 'objectshard-m4-disabled-input-v1',
}
