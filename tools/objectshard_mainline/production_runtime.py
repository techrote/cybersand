#!/usr/bin/env python3
"""Reuse the guarded four-path publisher for this one integration branch only.

The original M4 publisher remains bound to its predecessor. This adapter keeps
the same exact source lease, native/build ledgers, actual target execution,
one-parent runtime commit and four-path index checks on the new scoped branch.
"""
import importlib.util
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
spec = importlib.util.spec_from_file_location(
    '_objectshard_predecessor_publisher', ROOT / 'tools/objectshard/production_runtime.py')
original = importlib.util.module_from_spec(spec)
spec.loader.exec_module(original)
engine = original.engine
old = {engine.WORKFLOW, engine.REQUEST, engine.EVIDENCE}
engine.BRANCH = 'integration/objectshard-m4-convergence-20261129'
engine.WORKFLOW = '.github/workflows/objectshard-m4-mainline.yml'
engine.REQUEST = 'tools/objectshard_mainline/production_runtime_request.json'
engine.EVIDENCE = 'docs/audits/objectshard-m4-mainline-convergence-20261129/README.md'
engine.REQUEST_VALUE = {
    'schema': 'objectshard-mainline-production-request-v1',
    'family': 'objectshard-m4',
    'variant': 'accepted-main-convergence',
    'scope': 'linux-windows-source-matched-native-runtime',
    'intent': 'publish-source-matched-runtimes',
}
engine.BUNDLE_PREFIX = 'objectshard-mainline-production-attempt-' + os.environ.get('GITHUB_RUN_ATTEMPT', '1')
engine.BUILD_EXACT = (engine.BUILD_EXACT - old) | {
    engine.WORKFLOW, engine.REQUEST, engine.EVIDENCE,
    '.github/objectshard-mainline-run.json',
    # The M/P/C builder records these exact inputs in its original receipt.
    # Retain their custody in the published runtime's own build ledger too.
    'tools/pubpres_playability_build/build_runtime.py',
    'tools/pubpres_playability_build/dependency_custody.py',
    'tools/pubpres_playability_build/process_owner.py',
    'tools/pubpres_mainline/verify_runtimes.py',
    'tools/ci/execution_telemetry.py', 'tools/ci/readonly_git.py',
    *(p.relative_to(ROOT).as_posix() for p in (ROOT / 'tools/objectshard_mainline').iterdir()
      if p.is_file() and p.suffix in {'.py', '.ps1', '.json'}),
}

if __name__ == '__main__':
    raise SystemExit(engine.main())
