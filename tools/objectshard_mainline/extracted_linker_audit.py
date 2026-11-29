"""Mission identity adapter for the unchanged accepted linker evidence reader.

All original compiler argv, complete source snapshots, executable hashes,
portable LLD closure, licence and successful extracted-execution checks remain
in the shared reader. Its historical defaults are not modified globally.
"""
from __future__ import annotations
import importlib.util
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
_spec = importlib.util.spec_from_file_location(
    '_objectshard_mainline_linker_evidence', ROOT / 'tools/pubpres_mainline/extracted_linker_audit.py')
_reader = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(_reader)
_reader.SCHEMA = 'objectshard-mainline-extracted-linker-audit-v1'
_reader.MANIFEST = 'OBJECTSHARD-MAINLINE-EVALUATOR.json'
_reader.MANIFEST_SCHEMA = 'objectshard-mainline-windows-evaluator-v1'
_reader.EXTRACTED_SCHEMA = 'objectshard-mainline-extracted-evaluator-v1'
_reader.QUALIFICATION_MANIFEST = 'objectshard-mainline-qualification.json'
_reader.QUALIFICATION_SCHEMA = 'objectshard-mainline-cross-feature-v1'
audit = _reader.audit

if __name__ == '__main__':
    raise SystemExit(_reader.main())
