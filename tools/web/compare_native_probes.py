#!/usr/bin/env python3
"""Compare actual Current/Wave authority across retained browser/native probes.

Reports must contain completed, successful private native probes. This gate
compares every observed tick, not screenshots, tick-rate estimates or source
labels. It does not establish ordinary UI, visual, performance or owner
acceptance. With --require-browser-matrix, both profiles on Linux Chromium and
Windows Firefox must be represented by source-matched reports.
"""
from __future__ import annotations

import argparse
import hashlib
import json
from pathlib import Path
import re
import sys


EXPECTED_MATRIX = {
    ("chromium", "linux", "compat"), ("chromium", "linux", "threaded"),
    ("firefox", "win32", "compat"), ("firefox", "win32", "threaded"),
}
STATE_FIELDS = ("hashes", "physical_hashes", "moves", "ticks", "hash_payload")


def digest(value: object) -> str:
    return hashlib.sha256(json.dumps(value, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def compare(paths: list[Path], require_browser_matrix: bool = False) -> dict:
    failures: list[str] = []
    inputs: list[dict] = []
    baselines: dict[bool, dict] = {}
    sample_counts = {False: 0, True: 0}
    browser_sources: list[tuple] = []
    matrix: set[tuple[str, str, str]] = set()

    def require(ok: bool, message: str) -> None:
        if not ok:
            failures.append(message)

    require(len(paths) >= 2, "At least two independent reports are required")
    for path in paths:
        label = str(path)
        try:
            data = path.read_bytes()
            report = json.loads(data)
            probe = report.get("native_probe", report.get("result", {}))
            if not isinstance(probe, dict):
                raise ValueError("Native probe is not an object")
            require(probe.get("schema") == "cybersand-web-native-probe-v1", label + ": unknown native probe schema")
            require(probe.get("terminal") is True and probe.get("ok") is True,
                    label + ": native probe did not complete successfully")
            require(probe.get("failures") == [] and bool(probe.get("checks"))
                    and all(check.get("passed") is True for check in probe.get("checks", [])),
                    label + ": missing or failed native assertions")
            require(probe.get("rapier", {}).get("ok") is True, label + ": Rapier prerequisite failed or missing")
            info = report.get("build_info") or {}
            profile = info.get("profile", "native")
            descriptor = {"path":label, "report_sha256":hashlib.sha256(data).hexdigest(),
                          "browser":report.get("browser"), "host":report.get("host"),
                          "profile":profile, "runtime":report.get("runtime"),
                          "source_inputs":report.get("source_inputs"),
                          "build_info":info, "native_probe_checks":len(probe.get("checks", []))}
            inputs.append(descriptor)
            if probe.get("web") is True:
                require(profile in ("compat", "threaded"), label + ": missing Web runtime profile")
                require(probe.get("threaded") == (profile == "threaded"), label + ": runtime thread profile mismatch")
                native_inputs = info.get("water_runtime", {}).get("native_inputs", {})
                require(bool(native_inputs), label + ": missing actual native compiler-input inventory")
                require(bool(re.fullmatch(r"[0-9a-f]{40}", str(info.get("source_commit", "")))),
                        label + ": missing exact source commit")
                browser_sources.append((info.get("source_commit"), info.get("source_tree"),
                                        digest(native_inputs), info.get("godot"), info.get("emscripten")))
                matrix.add((str(report.get("browser")), str((report.get("host") or {}).get("platform")), str(profile)))
            else:
                require(probe.get("web") is False and bool(report.get("runtime")),
                        label + ": native prerequisite report needs an explicit runtime identity")

            samples = probe.get("samples", [])
            require(isinstance(samples, list) and len(samples) >= 4, label + ": incomplete worker/law samples")
            per_law = {False: [], True: []}
            for index, sample in enumerate(samples):
                case = f"{label}: sample {index}"
                wave = sample.get("wave")
                if not isinstance(wave, bool):
                    failures.append(case + ": missing actual requested Water law")
                    continue
                ticks = sample.get("ticks", 0)
                hashes = sample.get("hashes", [])
                physical = sample.get("physical_hashes", [])
                require(sample.get("ok") is True and sample.get("wave_enabled") is wave,
                        case + ": native law admission or progression failed")
                require(isinstance(ticks, int) and ticks >= 24 and len(hashes) == ticks and len(physical) == ticks,
                        case + ": insufficient or incomplete per-tick observations")
                require(all(isinstance(item, str) and re.fullmatch(r"[0-9a-f]{64}", item) for item in hashes),
                        case + ": invalid copied-state SHA-256")
                require(all(isinstance(item, str) and re.fullmatch(r"[0-9a-f]{16}", item) for item in physical),
                        case + ": invalid canonical native physical hash")
                require(isinstance(sample.get("moves"), int) and sample["moves"] > 0,
                        case + ": no actual native material movement")
                require(sample.get("hash_payload") == ("material-grid" if wave else "CYSD1-cell-state"),
                        case + ": unexpected authoritative copied payload")
                require(sample.get("global_setting_unchanged") is True, case + ": process worker setting changed")
                workers = sample.get("actual_workers", 0)
                require(isinstance(workers, int) and workers >= 1, case + ": missing actual native worker count")
                if profile == "compat":
                    require(workers == 1, case + ": compatibility profile claims multiple native workers")
                per_law[wave].append(workers)
                authority = {field:sample.get(field) for field in STATE_FIELDS}
                if wave not in baselines:
                    baselines[wave] = authority
                else:
                    for field in STATE_FIELDS:
                        require(authority[field] == baselines[wave][field],
                                case + (": Wave " if wave else ": Current ") + field + " differs across actual runtimes")
                sample_counts[wave] += 1
            for wave, workers in per_law.items():
                require(len(workers) >= 2 and 1 in workers, label + ": missing serial/repeated law baseline")
                if probe.get("threaded") is True:
                    require(any(value > 1 for value in workers), label + ": threaded law sample never used multiple workers")
        except (OSError, ValueError, TypeError, KeyError, AttributeError) as exc:
            failures.append(label + ": invalid report: " + str(exc))

    require(len({row["report_sha256"] for row in inputs}) >= 2,
            "At least two distinct execution reports are required")
    if browser_sources:
        require(all(item == browser_sources[0] for item in browser_sources),
                "Browser reports have different exact source/compiler inputs or toolchain identities")
    if require_browser_matrix:
        require(EXPECTED_MATRIX.issubset(matrix), "Missing Linux Chromium / Windows Firefox compatibility/threaded matrix")
    return {"schema":"cybersand-cross-runtime-native-parity-v1", "passed":not failures,
            "scope":"Actual private native Current/Wave authority; no ordinary UI, rendering, performance or owner acceptance",
            "require_browser_matrix":require_browser_matrix, "failures":failures, "inputs":inputs,
            "browser_matrix":[list(row) for row in sorted(matrix)],
            "laws":[{"law":"Wave" if wave else "Current", "samples":sample_counts[wave],
                     "authority_sha256":digest(baselines[wave]), "authority":baselines[wave]}
                    for wave in (False, True) if wave in baselines]}


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("reports", nargs="+", type=Path)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--require-browser-matrix", action="store_true")
    args = parser.parse_args()
    report = compare(args.reports, args.require_browser_matrix)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({"passed":report["passed"], "reports":len(report["inputs"]),
                      "laws":[{"law":row["law"],"samples":row["samples"]} for row in report["laws"]],
                      "failures":report["failures"], "output":str(args.output)}, indent=2))
    return 0 if report["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
