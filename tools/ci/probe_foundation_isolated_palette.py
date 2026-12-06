#!/usr/bin/env python3
"""Separately identified diagnostic overlay on the unchanged selected Q product."""
from pathlib import Path
import hashlib
import os
import sys

import probe_foundation_display_split as diagnostic

SOURCE = "72cbe312f2dbb7b979719e94571031677084a03c"
TREE = "20031bcbbbc5c121ded42e81a6935e904ae58772"
INSTRUMENTS = (
    "godot/tests/probe_foundation_palette_hotpath.gd",
    "tools/ci/probe_foundation_display_split.py",
    "tools/ci/probe_foundation_isolated_palette.py",
)


def main():
    out = Path(sys.argv[sys.argv.index("--output") + 1]).resolve()
    out.mkdir(parents=True, exist_ok=True)
    path = out / "instrumentation.json"
    root = diagnostic.ROOT
    report = {"schema": "cybersand.foundation.isolated-palette-overlay.v1", "status": "running",
              "application_source": SOURCE, "application_tree": TREE,
              "instrument_source": os.environ["FOUNDATION_INSTRUMENT_SOURCE"],
              "instrument_inputs": {}, "instrument_drift": [],
              "superseded_attempt": {"run": 47630455034, "job": 146026995560,
                                     "disposition": "failed combined 180-second smoke; retained unchanged"},
              "scope": "Unchanged Q production files and exact Q source-built runtime, with separately authenticated diagnostic-only script and driver. Two original smoke arms each retain 180 seconds and exact fixed-frame equality; full 14 rows retain 1200 seconds. Displayed/headless route diagnostics retain their original predicates. This is not a new-source full campaign or owner-platform qualification."}
    diagnostic.runner.write_json(path, report)
    try:
        instrument_root = Path(os.environ["FOUNDATION_INSTRUMENT_ROOT"]).resolve()
        with diagnostic.windows.metadata_budget():
            git = diagnostic.windows.git
            if git(root, "rev-parse", "HEAD").decode().strip() != SOURCE or git(root, "rev-parse", "HEAD^{tree}").decode().strip() != TREE:
                raise RuntimeError("Selected Q application identity changed")
            if git(instrument_root, "rev-parse", "HEAD").decode().strip() != report["instrument_source"]:
                raise RuntimeError("Diagnostic checkout identity changed")
            report["instrument_tree"] = git(instrument_root, "rev-parse", "HEAD^{tree}").decode().strip()
            changed = set(git(root, "diff", "--name-only", "HEAD").decode().splitlines())
            allowed = set(INSTRUMENTS) | {diagnostic.windows.NATIVE, diagnostic.windows.RAPIER}
            if changed - allowed:
                raise RuntimeError("Unexpected application changes: " + repr(sorted(changed - allowed)))
            for relative in INSTRUMENTS:
                expected = git(instrument_root, "show", "HEAD:" + relative)
                actual = (root / relative).read_bytes()
                if actual != expected:
                    raise RuntimeError("Diagnostic overlay differs from its committed source: " + relative)
                report["instrument_inputs"][relative] = hashlib.sha256(actual).hexdigest()
        diagnostic.runner.write_json(path, report)
        if diagnostic.main() != 0:
            raise RuntimeError("Isolated palette or unchanged route diagnostics failed; raw evidence retained")
        report["status"] = "passed"
    except Exception as error:
        report["status"] = "failed"
        report["error"] = repr(error)
        print(repr(error), file=sys.stderr)
    finally:
        report["instrument_drift"] = [relative for relative, digest in report["instrument_inputs"].items()
                                      if diagnostic.runner.sha256(root / relative) != digest]
        if report["instrument_drift"]:
            report["status"] = "failed"
        diagnostic.runner.write_json(path, report)
    return int(report["status"] != "passed")


if __name__ == "__main__":
    raise SystemExit(main())
