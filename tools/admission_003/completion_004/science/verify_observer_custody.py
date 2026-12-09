#!/usr/bin/env python3
"""Reject adverse identities using copies of actual recorded observer inputs."""
from __future__ import annotations

import argparse
import json
from pathlib import Path
import shutil
import tempfile

import run_spill_policy_trajectory as observer


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--evidence", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    results = []

    def refuses(name, operation):
        try:
            operation()
        except RuntimeError as error:
            results.append({"case": name, "rejected": True, "reason": str(error)})
        else:
            raise RuntimeError("adverse custody accepted: "+name)

    # Copy, never hard-link: all deliberate corruptions are confined to this
    # temporary directory. Original run receipts and raw evidence stay intact.
    with tempfile.TemporaryDirectory(prefix="completion004-observer-custody-") as temporary:
        root = Path(temporary)
        shutil.copy2(args.evidence/"source-manifest.json", root/"source-manifest.json")
        for area in ("sources", "instrumented"):
            shutil.copytree(args.evidence/area/"P", root/area/"P")
        (root/"instrumentation").mkdir()
        shutil.copy2(args.evidence/"instrumentation/P.json", root/"instrumentation/P.json")
        (root/"build/P").mkdir(parents=True)
        for name in ("build.json", "observer"):
            shutil.copy2(args.evidence/"build/P"/name, root/"build/P"/name)
        shutil.copytree(args.evidence/"runs/P-base", root/"runs/P-base")
        binding = observer.validate_build(root, "P")
        rows = observer.rows(root, "P", "base")
        results.append({"case": "unaltered_exact_build_and_4812_rows", "accepted": len(rows)==4812})

        executable = root/"build/P/observer"
        original = executable.read_bytes()
        executable.write_bytes(bytes([original[0]^1])+original[1:])
        refuses("changed_executable_before_launch", lambda: observer.run(root, "P", "base"))
        executable.write_bytes(original)

        original_header = root/"sources/P/native/include/cybersand/world.hpp"
        original = original_header.read_bytes()
        original_header.write_bytes(original+b"\n// deliberate custody corruption\n")
        refuses("changed_original_header", lambda: observer.validate_build(root, "P"))
        original_header.write_bytes(original)

        extra = root/"instrumented/P/native/include/cybersand/extraneous.hpp"
        extra.write_text("// deliberate unregistered compile input\n")
        refuses("extraneous_instrumented_header", lambda: observer.validate_build(root, "P"))
        refuses("instrumentation_refuses_extraneous_header", lambda: observer.instrument(root, "P"))
        extra.unlink()

        refuses("export_refuses_existing_source", lambda: observer.export(root, root))
        refuses("historical_family_mismatch", lambda: observer.run(root, "base", "stream"))

        run = root/"runs/P-base"
        # Deliberately recompute the altered output's own receipt hash. The
        # registration guard must still reject its substituted case identity.
        stdout = run/"trajectory.stdout"
        original_stdout = stdout.read_bytes()
        original_receipt = (run/"run.json").read_bytes()
        changed = original_stdout.replace(b'"case":"base-s0-sub1-w1"', b'"case":"unregistered-case"', 1)
        stdout.write_bytes(changed)
        receipt = json.loads(original_receipt)
        receipt["stdout_sha256"] = observer.sha(changed)
        observer.save(run/"run.json", receipt)
        refuses("rehashed_wrong_case_registration", lambda: observer.rows(root, "P", "base"))
        stdout.write_bytes(original_stdout)
        (run/"run.json").write_bytes(original_receipt)

        witness = next((run/"raw").iterdir())
        original = witness.read_bytes()
        witness.write_bytes(bytes([original[0]^1])+original[1:])
        refuses("changed_raw_physical_witness", lambda: observer.rows(root, "P", "base"))
        witness.write_bytes(original)
        if observer.validate_build(root, "P") != binding or len(observer.rows(root, "P", "base")) != 4812:
            raise RuntimeError("restored evidence did not requalify")

    result = {"schema": "cybersand.completion004.observer-custody-adversaries.v1",
              "scope": "Real evidence copies; no native execution and no original evidence mutation.",
              "runner_sha256": observer.sha(Path(observer.__file__).read_bytes()),
              "results": results, "all_adverse_identities_rejected": True}
    observer.save(args.output, result)
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
