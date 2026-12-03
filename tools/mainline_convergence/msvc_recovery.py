#!/usr/bin/env python3
"""Capture real exits and complete evidence for the frozen MSVC x64 source."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import platform
import re
import struct
import subprocess
import sys
import time

SOURCE = "20f7486413eae49c62dc81b59a6f006b1daac6d9"
CASE = "LCB-003 prepared initial pressure gas capacity"
CASES, HASHES = 197, 43592


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git(root, *args):
    return subprocess.check_output(["git", "-C", str(root), *args], text=True).strip()


def exit_code(raw):
    unsigned = None if raw is None else raw & 0xffffffff
    return {"raw": raw, "unsigned": unsigned,
            "signed": None if unsigned is None else unsigned - 0x100000000 if unsigned >= 0x80000000 else unsigned,
            "hex": None if unsigned is None else f"0x{unsigned:08X}"}


def inspect(text, code, names, hashes):
    passed = re.findall(r"^\[pass\] (.+)$", text, re.M)
    done = re.findall(r"^(\d+) tests passed$", text, re.M)
    oracle = re.findall(r"^physical hash oracle: (\d+) production hashes compared with the per-byte oracle in this run, (\d+) differences$", text, re.M)
    errors = []
    if code != 0:
        errors.append("process did not return zero")
    if passed != names:
        errors.append("ordered case inventory is incomplete or different")
    if done != [str(len(names))]:
        errors.append("exact test completion marker missing or different")
    if re.search(r"^\[fail\]", text, re.M):
        errors.append("explicit test failure")
    if hashes is not None and oracle != [(str(hashes), "0")]:
        errors.append("exact hash completion marker missing or different")
    return {"passed": not errors, "errors": errors, "case_count": len(passed),
            "cases": passed, "completion": done, "oracle": oracle}


def self_test(names):
    good = "\n".join("[pass] " + n for n in names) + "\n197 tests passed\n"
    good += "physical hash oracle: 43592 production hashes compared with the per-byte oracle in this run, 0 differences\n"
    controls = [(good, 0, True), (good, 1, False), (good, -1073741571, False),
                (good, 3221225725, False), ("\n".join("[pass] " + n for n in names[:152]), 0, False),
                (good.replace("[pass] " + names[-1], "[pass] " + names[0]), 0, False),
                (good.replace("197 tests passed\n", ""), 0, False),
                (good.replace("43592 production", "43591 production"), 0, False),
                (good.replace(", 0 differences", ", 1 differences"), 0, False),
                (good.split("physical hash oracle:")[0], 0, False),
                (good + "[fail] injected control\n", 0, False)]
    for text, code, expected in controls:
        assert inspect(text, code, names, HASHES)["passed"] == expected
    assert exit_code(3221225725)["signed"] == -1073741571
    assert exit_code(-1073741571)["hex"] == "0xC00000FD"
    assert inspect("[pass] " + CASE + "\n1 tests passed\n", 0, [CASE], None)["passed"]
    assert not inspect("[pass] " + CASE + "\n1 tests passed\n", -1, [CASE], None)["passed"]
    return len(controls) + 4


def compile_prefix(text):
    lines = text.splitlines()
    boundaries = [i for i, line in enumerate(lines) if line.strip().lower() == r"build\tests.exe"]
    if len(boundaries) != 1:
        raise ValueError("original test execution boundary not unique")
    lines = lines[:boundaries[0]]
    commands = [line for line in lines if line.strip().lower().startswith("cl ")]
    if len(commands) != 1 or "/Od /Zi /DCYBERSAND_PHYSICAL_HASH_ORACLE" not in commands[0] or "/Fe:build\\tests.exe" not in commands[0]:
        raise ValueError("original test compile command changed")
    # Compile arguments and source order are literal. Only status handling changes.
    lines = [s.replace("if errorlevel 1 exit /b 1", 'if not "%errorlevel%"=="0" exit /b %errorlevel%')
              .replace("if errorlevel 1 (", 'if not "%errorlevel%"=="0" (') for s in lines]
    return "\r\n".join(lines + ["endlocal & exit /b 0", ""])


def invoke(command, source, logfile, timeout):
    start = time.monotonic()
    code, error = None, None
    with logfile.open("wb") as output:
        try:
            code = subprocess.run(command, cwd=source, stdout=output, stderr=subprocess.STDOUT,
                                  timeout=timeout, check=False).returncode
        except (subprocess.TimeoutExpired, OSError) as exc:
            error = repr(exc)
    record = {"command": command, "cwd": str(source), "exit": exit_code(code),
              "error": error, "wall_seconds": time.monotonic() - start,
              "log": logfile.name, "log_sha256": sha(logfile)}
    text = logfile.read_text(encoding="utf-8", errors="replace").replace("\r\n", "\n")
    return record, text


def pe_identity(path):
    data = path.read_bytes()
    if data[:2] != b"MZ":
        raise ValueError("test executable is not PE")
    pe = struct.unpack_from("<I", data, 0x3c)[0]
    machine = struct.unpack_from("<H", data, pe + 4)[0]
    magic = struct.unpack_from("<H", data, pe + 24)[0]
    if data[pe:pe+4] != b"PE\0\0" or machine != 0x8664 or magic != 0x20b:
        raise ValueError("test executable is not x64 PE32+")
    reserve, commit = struct.unpack_from("<QQ", data, pe + 24 + 72)
    return {"sha256": sha(path), "bytes": len(data), "machine": hex(machine),
            "stack_reserve_bytes": reserve, "stack_commit_bytes": commit}


def execute(source, evidence, driver, receipt):
    if os.name != "nt":
        raise RuntimeError("actual Windows execution required")
    if git(source, "rev-parse", "HEAD") != SOURCE:
        raise ValueError("source differs from frozen primary")
    if git(source, "status", "--porcelain", "--untracked-files=no"):
        raise ValueError("tracked source modifications")
    if os.environ.get("CL") or os.environ.get("_CL_"):
        raise ValueError("implicit CL/_CL_ options would alter the frozen build")
    text = (source / "native/tests/test_world.cpp").read_text(encoding="utf-8")
    parts = text.split("const Test tests[] = {")
    if len(parts) != 2:
        raise ValueError("test inventory boundary not unique")
    block = parts[1].split("\n    };", 1)[0]
    names = re.findall(r'\{"([^"]+)",\s*[A-Za-z_]\w*\}', block)
    if len(names) != CASES or len(set(names)) != CASES or names[152] != CASE:
        raise ValueError("frozen 197-case inventory or case153 changed")
    receipt.update({"source_commit": SOURCE, "source_tree": git(source, "rev-parse", "HEAD^{tree}"),
                    "driver_commit": git(driver, "rev-parse", "HEAD"),
                    "driver_tree": git(driver, "rev-parse", "HEAD^{tree}"),
                    "reducer_self_tests": self_test(names), "inventory": names})
    paths = git(source, "ls-files", "native", "build_windows_msvc.bat").splitlines()
    ledger = {name: sha(source / name) for name in paths}
    ledger_path = evidence / "source-inputs.json"
    ledger_path.write_text(json.dumps(ledger, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    receipt["source_input_ledger_sha256"] = sha(ledger_path)
    receipt["source_input_count"] = len(ledger)
    receipt["compiler_environment"] = {name: os.environ.get(name) for name in ["VCToolsVersion", "VSCMD_VER", "VSCMD_ARG_HOST_ARCH", "VSCMD_ARG_TGT_ARCH", "CL", "_CL_"]}
    receipt["compiler_identity"], _ = invoke(["cl"], source, evidence / "compiler.txt", 60)
    receipt["driver_inputs"] = {p: sha(driver / p) for p in [
        "tools/mainline_convergence/msvc_recovery.py",
        ".github/workflows/mainline-convergence-msvc-recovery.yml"]}
    original = source / "build_windows_msvc.bat"
    receipt["original_batch_sha256"] = sha(original)
    batch = evidence / "compile-frozen-tests.bat"
    batch.write_bytes(compile_prefix(original.read_text(encoding="utf-8")).encode("utf-8"))
    receipt["compile_prefix_sha256"] = sha(batch)
    built, _ = invoke(["cmd.exe", "/d", "/c", str(batch)], source, evidence / "compile.log", 3600)
    receipt["build"] = built
    if built["exit"]["raw"] != 0:
        raise RuntimeError("unchanged test compilation did not return zero")
    binary = source / "build/tests.exe"
    receipt["test_executable"] = pe_identity(binary)
    isolated, text = invoke([str(binary), CASE], source, evidence / "case-153.log", 1800)
    receipt["isolated"] = isolated | inspect(text, isolated["exit"]["raw"], [CASE], None)
    receipt["isolated"]["pressure_summary"] = re.findall(r"^PRESSURE_SETUP_CAPACITY: .+$", text, re.M)
    # Preserve an independent full-process observation even when case153 failed.
    full, text = invoke([str(binary)], source, evidence / "full-native.log", 3600)
    receipt["full"] = full | inspect(text, full["exit"]["raw"], names, HASHES)
    if git(source, "status", "--porcelain", "--untracked-files=no"):
        raise ValueError("tracked source changed during execution")
    changed = [name for name, expected in ledger.items() if sha(source / name) != expected]
    if changed:
        raise ValueError("input bytes changed: " + ", ".join(changed))
    receipt["source_ledger_verified_after_execution"] = True
    receipt["status"] = "complete" if receipt["isolated"]["passed"] and receipt["full"]["passed"] else "incomplete"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--evidence", type=Path, required=True)
    args = parser.parse_args()
    evidence = args.evidence.resolve()
    evidence.mkdir(parents=True, exist_ok=True)
    receipt = {"schema": "mainline-msvc-recovery/v1", "status": "incomplete",
               "scope": "unchanged frozen MSVC x64 /Od /Zi; no stack adjustment",
               "original_run": 47003623589, "original_job": 143903862727,
               "original_green_label_observation": {"cases": 152, "required": CASES, "completion_trailers": False},
               "started_utc": datetime.now(timezone.utc).isoformat(), "platform": platform.platform(),
               "python": sys.version, "run_id": os.environ.get("GITHUB_RUN_ID"),
               "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"), "runner": os.environ.get("RUNNER_NAME")}
    try:
        execute(args.source.resolve(), evidence, Path(__file__).resolve().parents[2], receipt)
    except Exception as exc:
        receipt["error"] = repr(exc)
    receipt["finished_utc"] = datetime.now(timezone.utc).isoformat()
    (evidence / "receipt.json").write_text(json.dumps(receipt, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    concise = {k: v for k, v in receipt.items() if k not in {"inventory", "driver_inputs", "full", "isolated"}}
    for name in ("isolated", "full"):
        if name in receipt:
            concise[name] = {k: v for k, v in receipt[name].items() if k != "cases"}
    print(json.dumps(concise, indent=2, sort_keys=True), flush=True)
    return 0 if receipt["status"] == "complete" else 1


if __name__ == "__main__":
    raise SystemExit(main())
