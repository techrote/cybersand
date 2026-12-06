#!/usr/bin/env python3
"""Execute the delivered CMD template in real Windows short/spaced paths.

This is a launcher argument/CWD control. Its PowerShell target records received
arguments; it does not simulate Godot or qualify a portable application.
"""
from __future__ import annotations

import argparse
import json
import os
from pathlib import Path
import sys

sys.dont_write_bytecode = True
ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))
import package_mainline_feature as package
import qualify_portable as portable

SOURCE = "a" * 40
PROBE = r"""param([string]$ExpectedSource,[string]$Mode,[string]$Action,[string]$EvidenceRoot)
$ErrorActionPreference='Stop'
if ($Action -ne 'Smoke') { throw 'Wrong action reached CMD target' }
New-Item -ItemType Directory -Path $EvidenceRoot -ErrorAction Stop | Out-Null
@{source=$ExpectedSource;mode=$Mode;action=$Action;evidence_root=$EvidenceRoot;
  script_root=$PSScriptRoot;cwd=(Get-Location).Path} |
  ConvertTo-Json -Depth 5 | Set-Content -LiteralPath (Join-Path $EvidenceRoot 'forwarded.json') -Encoding UTF8
exit 0
"""


def run(args):
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    report = {"schema": "mainline-feature-windows-cmd-control-v1", "status": "running", "completed": False,
              "scope": "Actual Windows delivered CMD-template forwarding only; no Godot/application qualification",
              "expected_paths": ["short", "spaced"], "results": [], "errors": []}
    try:
        if sys.platform != "win32":
            report["status"] = "unsupported"
            raise RuntimeError("Actual Windows execution is required; this control cannot pass on Linux")
        roots = (("short", args.short_root.resolve()), ("spaced", args.spaced_root.resolve()))
        package.require(" " not in str(roots[0][1]) and len(str(roots[0][1])) <= 80
                        and " " in str(roots[1][1]), "Supply genuinely short and spaced Windows paths")
        package.require(not roots[0][1].is_relative_to(roots[1][1])
                        and not roots[1][1].is_relative_to(roots[0][1]), "Control roots overlap")
        for label, root in roots:
            root.mkdir(parents=True, exist_ok=False)
            location = output / label
            location.mkdir()
            unrelated = location / "unrelated working directory"
            unrelated.mkdir()
            package.require(not unrelated.is_relative_to(root), "Control CWD must be unrelated to the CMD directory")
            launcher = root / "Open CyberSand.cmd"
            launcher.write_text(package.windows_launcher_cmd(SOURCE, "scalar"), encoding="utf-8", newline="\r\n")
            (root / "Run-CyberSand.ps1").write_text(PROBE, encoding="utf-8", newline="\r\n")
            evidence = location / "forwarded evidence"
            environment = os.environ.copy()
            # Reproduce the CI defect as a required negative control. The old
            # list element gets C argv backslash escaping by subprocess.
            old_evidence = location / "old broken evidence"
            old = '""' + str(launcher) + '" -Action Smoke -EvidenceRoot "' + str(old_evidence) + '""'
            old_command = [environment.get("ComSpec", "cmd.exe"), "/d", "/s", "/c", old]
            refused = False
            try:
                portable.process(old_command, location / "old-command-negative", cwd=unrelated,
                                 env=environment, timeout=30)
            except ValueError:
                refused = True
            old_record = portable.read(location / "old-command-negative/process.json")
            package.require(refused and old_record["exit_code"] != 0 and not old_record["timed_out"]
                            and not old_evidence.exists(), "The malformed-quoting negative control did not reproduce")
            command = portable.launcher_command(launcher, evidence)
            observed = portable.process(command, location / "correct-command", cwd=unrelated,
                                        env=environment, timeout=60)
            receipt = portable.read(evidence / "forwarded.json")
            package.require(receipt.get("source") == SOURCE and receipt.get("mode") == "scalar"
                            and receipt.get("action") == "Smoke", "CMD changed fixed source/mode/action arguments")
            for key, expected in (("script_root", root), ("evidence_root", evidence), ("cwd", unrelated)):
                package.require(os.path.normcase(str(Path(receipt[key]).resolve())) ==
                                os.path.normcase(str(expected.resolve())), "CMD changed path argument: " + key)
            entry = {"label": label, "status": "passed", "root": str(root), "unrelated_cwd": str(unrelated),
                     "cmd_sha256": package.sha(launcher), "probe_sha256": package.sha(root / "Run-CyberSand.ps1"),
                     "old_command_refused": True, "old_process": old_record, "process": observed,
                     "receipt": receipt, "receipt_sha256": package.sha(evidence / "forwarded.json")}
            report["results"].append(entry)
            package.write(output / "control.json", report)
        package.require(len(report["results"]) == 2, "Both Windows paths must execute")
        report.update(status="passed", completed=True)
    except Exception as error:
        if report["status"] != "unsupported":
            report["status"] = "failed"
        report["errors"].append(str(error))
    package.write(output / "control.json", report)
    print("MAINLINE_FEATURE_WINDOWS_CMD_CONTROL " + json.dumps(report), flush=True)
    return 0 if report["completed"] else 2 if report["status"] == "unsupported" else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--short-root", type=Path, required=True)
    parser.add_argument("--spaced-root", type=Path, required=True)
    return run(parser.parse_args())


if __name__ == "__main__":
    raise SystemExit(main())
