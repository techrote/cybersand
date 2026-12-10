#!/usr/bin/env python3
"""Bounded WPR CPU attribution of one original complete compiler call.

Separate diagnostic only: retain the original compiler/helper/flags/input and
180-second process owner. Do not attach a debugger, change heap behavior, mutate
shader source, seed caches, or assign startup/performance acceptance credit.
Only a unique named WPR session created here may be stopped or cancelled.
Offline symbol and NuGet work happen outside the profiled child lifetime.
"""
from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import sys
import time
from types import SimpleNamespace

import run_specimens as matrix
from run_specimens import probe, strict_json, ROOT, write_json
from specimens import COMPILER_SHA256, DXBC_SHA256, INPUT_SHA256, require, sha

HERE = Path(__file__).resolve().parent
MAX_TRACE = 512 * 1024 * 1024


def source_identity(expected):
    value = matrix.source_identity(expected, [])
    for path in sorted((HERE / "profile_reader").glob("*")):
        require(path.is_file(), "Unexpected profile reader source directory")
        relative = path.relative_to(ROOT).as_posix()
        require(path.read_bytes() == subprocess.check_output(["git", "show", expected + ":" + relative], cwd=ROOT, timeout=30),
                "Profile decoder input is not committed: " + relative)
        value["specimen_inputs"][relative] = probe.identity(path)
    return value


def command_record(command, directory, name, timeout, environment=None):
    log = directory / (name + ".log")
    started = time.perf_counter()
    with log.open("wb") as stream:
        code, timed_out = probe.bounded_process(command, cwd=directory, stdout=stream, env=environment, timeout=timeout)
    return {"command": [str(x) for x in command], "returncode": code, "timeout": timed_out,
            "watchdog_seconds": timeout, "seconds": time.perf_counter() - started, "log": probe.identity(log)}


def session_text(record):
    raw = Path(record["log"]["path"]).read_bytes()
    # The hosted Windows image is English. Refuse unrecognized status text; an
    # unsupported CLI must never be treated as permission to stop another trace.
    encoding = "utf-16" if raw.startswith((b"\xff\xfe", b"\xfe\xff")) else (
        "utf-16-le" if len(raw) > 4 and raw[1::2].count(0) > len(raw) // 4 else "utf-8-sig")
    text = raw.decode(encoding, errors="replace").lower()
    return text


def session_absent(record):
    text = session_text(record)
    return not record["timeout"] and ("not recording" in text or "no trace profiles running" in text)


def session_active(record):
    return not record["timeout"] and not session_absent(record) and "recording is in progress" in session_text(record)


def acquire_original(out, archive):
    if archive:
        raw = archive.read_bytes()
    else:
        client = matrix.GitHub(os.environ["GITHUB_TOKEN"], timeout=300)
        metadata = client.json(f"/repos/techrote/cybersand/actions/artifacts/{matrix.ARTIFACT}")
        require(metadata.get("id") == matrix.ARTIFACT and metadata.get("name") == matrix.ARTIFACT_NAME
                and metadata.get("size_in_bytes") == matrix.ARCHIVE_BYTES and metadata.get("expired") is False
                and metadata.get("digest") == "sha256:" + matrix.ARCHIVE_SHA256
                and metadata.get("workflow_run", {}).get("head_sha") == matrix.Q
                and metadata.get("workflow_run", {}).get("id") == matrix.RUN,
                "Original program provider identity differs")
        write_json(out / "original-provider.json", metadata)
        raw = client.request(f"/repos/techrote/cybersand/actions/artifacts/{matrix.ARTIFACT}/zip", limit=2 * 1024 * 1024)
    require(len(raw) == matrix.ARCHIVE_BYTES and sha(raw) == matrix.ARCHIVE_SHA256,
            "Original program archive differs")
    (out / "original-artifact.zip").write_bytes(raw)
    matrix.extract(raw, out / "original")
    original = out / "original/completion-002-program-off/extracted/program-000"
    hlsl, dxbc = original / "input.hlsl", original / "pixels-0.dxbc"
    require(sha(hlsl.read_bytes()) == INPUT_SHA256 and sha(dxbc.read_bytes()) == DXBC_SHA256,
            "Original complete input/output bytes differ")
    return hlsl, dxbc


def package_inventory(directory):
    packages = []
    for package in sorted(directory.rglob("*.nupkg")):
        raw = package.read_bytes()
        expected = package.with_name(package.name + ".sha512")
        require(expected.is_file() and expected.read_text().strip() == base64.b64encode(hashlib.sha512(raw).digest()).decode(),
                "NuGet package content hash differs: " + package.name)
        packages.append({"relative": package.relative_to(directory).as_posix(), **probe.identity(package, MAX_TRACE),
                         "nuget_sha512": expected.read_text().strip()})
    require(any("microsoft.diagnostics.tracing.traceevent/3.1.21/" in row["relative"] for row in packages),
            "Exact Microsoft TraceEvent package missing")
    return packages


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--original-archive", type=Path)
    args = parser.parse_args(argv)
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.shader-compiler-006a.wpr-profile.v1", "status": "running", "errors": [],
        "scope": __doc__, "performance_credit": False, "application_admission": False, "numerical_credit": False,
        "cpu_profile": "WPR CPU.Verbose file recording; original system interval unchanged",
        "host": {"platform": platform.platform(), "processor": platform.processor(), "cpu_count": os.cpu_count(),
                 "runner": {k: os.environ.get(k) for k in ("RUNNER_NAME", "ImageOS", "ImageVersion", "GITHUB_RUN_ID", "GITHUB_RUN_ATTEMPT")}},
        "commands": [], "session_start_attempted": False, "session_owned": False}
    save = lambda: write_json(out / "compiler-profile.json", report)
    save()
    wpr = None
    session = "CYBERSAND006A-" + os.environ.get("GITHUB_RUN_ID", "local") + "-" + str(os.getpid())
    started = time.monotonic()
    try:
        require(os.name == "nt", "Actual Windows WPR execution required")
        report["source"] = source_identity(args.expected_source)
        wpr = Path(os.environ["SystemRoot"]) / "System32/wpr.exe"
        require(wpr.is_file(), "WPR.exe is unavailable on the actual host")
        dotnet = shutil.which("dotnet")
        require(dotnet is not None, "Offline profile reader requires the hosted .NET SDK")
        report["wpr"] = probe.identity(wpr)
        report["available_tools"] = {name: shutil.which(name) for name in ("wpr", "xperf", "wpaexporter", "dotnet")}
        report["session"] = session
        source = out / "reader-source"
        shutil.copytree(HERE / "profile_reader", source)
        packages, binary = out / "nuget-packages", out / "reader-bin"
        environment = dict(os.environ, DOTNET_CLI_TELEMETRY_OPTOUT="1", DOTNET_NOLOGO="1",
                           DOTNET_CLI_USE_MSBUILD_SERVER="0", MSBUILDDISABLENODEREUSE="1")
        for name, command in (
            ("dotnet-info", [dotnet, "--info"]),
            ("reader-restore", [dotnet, "restore", str(source / "ProfileReader.csproj"), "--configfile", str(source / "NuGet.Config"),
                                "--packages", str(packages), "--use-lock-file", "--disable-parallel", "/nr:false"]),
            ("reader-build", [dotnet, "build", str(source / "ProfileReader.csproj"), "--no-restore", "-c", "Release",
                              "-o", str(binary), "/nr:false", "/p:UseSharedCompilation=false"]),
        ):
            record = command_record(command, out, name, 300, environment)
            report["commands"].append(record)
            save()
            require(record["returncode"] == 0 and not record["timeout"], "Profile reader preparation failed: " + name)
        report["nuget_packages"] = package_inventory(packages)
        report["nuget_lock"] = probe.identity(source / "packages.lock.json")
        report["reader_binaries"] = {p.relative_to(binary).as_posix(): probe.identity(p, MAX_TRACE)
                                     for p in sorted(binary.rglob("*")) if p.is_file()}
        hlsl, dxbc = acquire_original(out, args.original_archive)
        compiler = Path(os.environ["SystemRoot"]) / "System32/D3DCompiler_47.dll"
        report["compiler"] = probe.identity(compiler)
        require(report["compiler"]["sha256"] == COMPILER_SHA256, "Original compiler module differs")
        require(probe.build(SimpleNamespace(expected_source=args.expected_source, output=out / "build")) == 0,
                "Original helper build failed")
        build = strict_json((out / "build/build.json").read_bytes())
        helper = Path(build["executable"]["path"])
        report["helper"] = probe.identity(helper)
        report["input"] = probe.identity(hlsl)
        report["expected_dxbc"] = probe.identity(dxbc)
        report["commands"].append(command_record([str(wpr), "-profiles"], out, "wpr-profiles", 30))
        report["commands"].append(command_record([str(wpr), "-profiledetails", "CPU"], out, "wpr-cpu-details", 30))
        report["commands"].append(command_record([str(wpr), "-profint"], out, "wpr-interval", 30))
        before = command_record([str(wpr), "-status", "-instancename", session], out, "wpr-status-before", 30)
        report["commands"].append(before)
        require(session_absent(before), "Named WPR session is not verifiably absent; no trace is altered")
        report["session_start_attempted"] = True
        begin = command_record([str(wpr), "-start", "CPU", "-filemode", "-recordtempto", str(out),
                                "-instancename", session], out, "wpr-start", 30)
        report["commands"].append(begin)
        save()
        require(begin["returncode"] == 0 and not begin["timeout"], "WPR CPU profile could not start; raw refusal retained")
        report["session_owned"] = True
        command = [str(helper), str(hlsl), str(dxbc), str(out / "profiled.dxbc"), str(compiler), "WARP"]
        report["profiled_command"] = command
        report["profiled_watchdog_seconds"] = 180
        began = time.perf_counter()
        with (out / "compiler-stdout.jsonl").open("wb") as stream:
            with probe.OwnedProcess(command, cwd=out, stdout=stream, stderr=subprocess.STDOUT) as owner:
                deadline = time.monotonic() + 180
                report["owned_pid"] = owner.process.pid
                save()
                try:
                    code = owner.process.wait(timeout=max(0.0, deadline - time.monotonic()))
                    timed_out = False
                except subprocess.TimeoutExpired:
                    code, timed_out = 124, True
                survivors = owner.close()
        report["profiled_child"] = {"returncode": code, "timeout": timed_out, "survivors_before_teardown": survivors,
                                      "owner_closed": owner.closed, "seconds": time.perf_counter() - began}
    except Exception as error:
        report["errors"].append(type(error).__name__ + ": " + str(error))
    finally:
        # Successful start proves acquisition. A failed start can still leave
        # a partial recording, so observe our previously absent unique instance
        # before acquiring cleanup ownership. Unknown state never authorizes a
        # stop/cancel. No default or pre-existing instance is touched.
        if wpr is not None and report["session_start_attempted"]:
            if not report["session_owned"]:
                partial = command_record([str(wpr), "-status", "-instancename", session], out, "wpr-status-failed-start", 30)
                report["commands"].append(partial)
                if session_active(partial):
                    report["session_owned"] = True
                    report["partial_start_acquisition"] = "Recording observed under this unique previously absent instance after our start attempt"
                elif not session_absent(partial):
                    report["errors"].append("Failed WPR start left unknown named-session state; cleanup not authorized by observation")
            if report["session_owned"]:
                stopped = command_record([str(wpr), "-stop", str(out / "compiler-cpu.etl"), "CYBERSAND006A exact complete FXC diagnostic",
                                          "-skipPdbGen", "-instancename", session], out, "wpr-stop", 60)
                report["commands"].append(stopped)
                if stopped["returncode"] != 0 or stopped["timeout"]:
                    report["errors"].append("Owned WPR stop failed; only this named session may be cancelled")
                    report["commands"].append(command_record([str(wpr), "-cancel", "-instancename", session], out, "wpr-owned-cancel", 30))
            after = command_record([str(wpr), "-status", "-instancename", session], out, "wpr-status-after", 30)
            report["commands"].append(after)
            report["session_closed"] = session_absent(after)
            if not report["session_closed"]:
                report["errors"].append("Owned WPR session closure is unverified")
        save()
    try:
        require(not report["errors"], "Profile collection failed or is incomplete")
        child = report["profiled_child"]
        require(child["returncode"] == 0 and not child["timeout"] and not child["survivors_before_teardown"]
                and child["owner_closed"] and report.get("session_closed"), "Profiled compiler did not complete naturally")
        events = [strict_json(line) for line in (out / "compiler-stdout.jsonl").read_bytes().splitlines()]
        configurations = [e for e in events if e.get("event") == "configuration"]
        identities = [e for e in events if e.get("event") == "entire_dxbc_identity"]
        phases = [e for e in events if e.get("event") == "phase_end" and e.get("phase") == "D3DCompile"]
        require(len(configurations) == len(identities) == len(phases) == 1, "Original helper event population differs")
        config = configurations[0]
        require(config["flags1"] == 49152 and config["flags2"] == 0 and config["entry"] == "main" and config["target"] == "ps_5_0"
                and config["loop_flatten_macro"] == "1" and Path(config["loaded_compiler"]).resolve() == compiler.resolve(),
                "Actual profiled compiler configuration differs")
        require(identities[0]["equal"] is True and sha((out / "profiled.dxbc").read_bytes()) == DXBC_SHA256,
                "Profiled compile did not reproduce whole original DXBC")
        report["profiled_api_events"] = events
        report["raw_trace"] = probe.identity(out / "compiler-cpu.etl", MAX_TRACE)
        report["profiled_dxbc"] = probe.identity(out / "profiled.dxbc")
        for mode, timeout in (("raw", 180), ("symbols", 300)):
            decode = [dotnet, str(binary / "ProfileReader.dll"), str(out / "compiler-cpu.etl"), str(report["owned_pid"]),
                      helper.name, str(compiler), str(out / "decoded"), str(out / "symbols"), mode]
            record = command_record(decode, out, "decode-" + mode, timeout, environment)
            report["commands"].append(record)
            save()
            require(record["returncode"] == 0 and not record["timeout"], "Offline " + mode + " profile decoding failed")
        require(probe.identity(compiler) == report["compiler"] and probe.identity(helper) == report["helper"]
                and probe.identity(hlsl) == report["input"] and probe.identity(dxbc) == report["expected_dxbc"],
                "Compiler/helper/program bytes changed during profile")
        require(source_identity(args.expected_source) == report["source"], "Profiler source changed during execution")
        report["retained_decoding"] = {p.relative_to(out).as_posix(): probe.identity(p, MAX_TRACE)
                                        for folder in (out / "decoded", out / "symbols")
                                        for p in sorted(folder.rglob("*")) if p.is_file()}
        report["status"] = "OBSERVED sampled original compiler stacks; coverage and symbols require independent review"
    except Exception as error:
        report["errors"].append(type(error).__name__ + ": " + str(error))
        report["status"] = "INCOMPLETE profiling diagnostic; no performance or acceptance credit"
    report["seconds"] = time.monotonic() - started
    save()
    print(json.dumps({"status": report["status"], "errors": report["errors"]}))
    return int(bool(report["errors"]))


if __name__ == "__main__":
    raise SystemExit(main())
