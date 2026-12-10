#!/usr/bin/env python3
"""Bounded independent production-header controls; Linux development compiler.

The Windows source branch uses explicit API stubs. Neither those controls nor
Linux sanitizer outcomes establish real Windows scheduling behavior.
"""
from __future__ import annotations
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import signal
import subprocess
import time


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def run(command, output, label, *, environment=None, timeout):
    before = time.monotonic()
    process = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
        env=environment, start_new_session=True)
    timed_out = False
    try:
        data, _ = process.communicate(timeout=timeout)
    except subprocess.TimeoutExpired:
        timed_out = True
        os.killpg(process.pid, signal.SIGKILL)
        data, _ = process.communicate(timeout=10)
    log = output / (label + ".log"); log.write_bytes(data)
    return {"command": command, "pid": process.pid, "returncode": process.returncode,
        "timed_out": timed_out, "wall_seconds": time.monotonic()-before,
        "timeout_seconds": timeout, "log": log.name, "log_sha256": sha(log)}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--production-header", type=Path, required=True)
    parser.add_argument("--expected-header-sha256", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--compiler", default="g++-14")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[3]
    header = args.production_header.resolve()
    if os.name != "posix" or header.name != "worker_owner_priority_scope.hpp" or sha(header) != args.expected_header_sha256:
        raise ValueError("Exact production header or Linux execution boundary mismatch")
    output = args.output.resolve(); output.mkdir(parents=True, exist_ok=False)
    sources = [root / "native/tests/test_worker_owner_policy_portable.cpp",
        root / "native/tests/test_worker_owner_policy_win32.cpp",
        root / "native/tests/support/worker_owner_policy_win32/windows.h", Path(__file__).resolve(), header]
    receipt = {"schema": "cybersand.006b.owner-policy-native-qualification.v1", "status": "RUNNING",
        "scope": "Production header on Linux; Windows API contract stub and real portable branch; no Windows kernel or Godot binary credit",
        "host": {"platform": platform.platform(), "machine": platform.machine()},
        "source_commit": subprocess.check_output(["git", "-C", str(root), "rev-parse", "HEAD"], text=True).strip(),
        "production_header": str(header), "production_header_sha256": sha(header),
        "inputs": [{"path": str(p), "sha256": sha(p)} for p in sources],
        "compiler": subprocess.check_output([args.compiler, "--version"], text=True).splitlines()[0],
        "pinned_release_producer": False, "leak_sanitizer": False,
        "worker_populations": list(range(1, 33)), "runs": []}
    settings = {"normal": [], "asan-ubsan": ["-fsanitize=address,undefined", "-fno-omit-frame-pointer"],
                "tsan": ["-fsanitize=thread", "-fno-omit-frame-pointer", "-fPIE", "-pie"]}
    try:
        for mode, flags in settings.items():
            for target in ("portable", "win32"):
                if sha(header) != args.expected_header_sha256:
                    raise ValueError("Production header changed during compilation")
                binary = output / (target + "-" + mode)
                command = [args.compiler, "-std=c++20", "-O1", "-g", "-pthread", "-Wall", "-Wextra", "-Werror"] + flags + [
                    "-I", str(header.parent), "-I", str(root / "native/tests/support/worker_owner_policy_win32"),
                    str(root / ("native/tests/test_worker_owner_policy_" + target + ".cpp")), "-o", str(binary)]
                row = {"mode": mode, "target": target, "build": run(command, output, target+"-"+mode+"-build", timeout=180)}
                receipt["runs"].append(row)
                if row["build"]["returncode"] != 0 or row["build"]["timed_out"]:
                    raise ValueError("Qualification compile did not finish successfully")
                row["binary_sha256"] = sha(binary)
                environment = os.environ.copy()
                policy = {"ASAN_OPTIONS": "detect_leaks=0:strict_string_checks=1", "UBSAN_OPTIONS": "halt_on_error=1",
                          "TSAN_OPTIONS": "halt_on_error=1"}
                environment.update(policy); row["sanitizer_environment"] = policy
                row["execution"] = run([str(binary)], output, target+"-"+mode+"-run", environment=environment, timeout=60)
                text = (output / row["execution"]["log"]).read_text()
                match = re.fullmatch(r"PASS worker owner policy (?:portable|Windows API controls): (\d+) checks; populations 1\.\.32; [^\n]+\n", text)
                if row["execution"]["returncode"] != 0 or row["execution"]["timed_out"] or not match:
                    raise ValueError("Qualification control failed, timed out, or lacked exact success output")
                row["checks"] = int(match[1])
                if sha(binary) != row["binary_sha256"] or sha(header) != args.expected_header_sha256:
                    raise ValueError("Qualification executable or production source changed")
                (output / "qualification.json").write_text(json.dumps(receipt, indent=2, sort_keys=True)+"\n")
        if any(sha(item["path"]) != item["sha256"] for item in receipt["inputs"]):
            raise ValueError("A qualified source input changed during execution")
        receipt.update(status="PASS", total_checks=sum(row["checks"] for row in receipt["runs"]),
            all_exits_natural=True, application_acceptance=False, real_windows_execution=False)
    except Exception as error:
        receipt.update(status="FAIL", error=repr(error))
    (output / "qualification.json").write_text(json.dumps(receipt, indent=2, sort_keys=True)+"\n")
    print(json.dumps({"status": receipt["status"], "checks": receipt.get("total_checks"), "receipt": str(output/"qualification.json")}))
    return int(receipt["status"] != "PASS")


if __name__ == "__main__":
    raise SystemExit(main())
