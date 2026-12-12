#!/usr/bin/env python3
"""Build an explicitly diagnostic DLL by a sealed, temporary wait-header patch."""
from __future__ import annotations
import argparse
import hashlib
import json
import os
import re
import signal
import shutil
from pathlib import Path
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[4]
HERE = Path(__file__).resolve().parent
HEADER = "godot/native_extension/worker_poll_wait.hpp"
ORIGINAL_SHA256 = "397a336b05e51c98b56cd39ea504887ab77e01f302995c95c10c03a98868328b"
sys.path.insert(0, str(HERE.parent / "qualification"))
from coverage_inventory import digest, require
from owner_batch import source_identity
import owned_call
sys.path.insert(0,str(ROOT/"tools/ci"))
import execution_policy


def cancel(signum, frame):
    raise owned_call.ProcessCancelled("Diagnostic source operation cancelled")


def observer_inputs(root, files):
    # This receipt crosses the Linux producer / Windows consumer boundary.
    # Content bytes remain exact; only repository-relative path separators are
    # canonical, as they are in the Git tree and original artifact manifests.
    return {path.relative_to(root).as_posix(): digest(path) for path in files if path.is_file()}


def helper_command(compiler, output):
    # Match tools/build_native_extension_windows.sh: the clean Windows host
    # supplies its system CRT, not the cross compiler's libc++/libunwind DLLs.
    return [compiler, "-std=c++20", "-O3", "-pthread", "-static",
            str(ROOT / "native/bench/worker_poll_wait.cpp"), "-o", str(output)]


def helper_imports(raw):
    names = re.findall(r"^\s*DLL Name:\s*([A-Za-z0-9_.+-]+)\s*$", raw, re.MULTILINE)
    require(names and len(names) == raw.count("DLL Name:"), "Helper import table missing or malformed")
    system = {"kernel32.dll", "kernelbase.dll", "ntdll.dll", "ucrtbase.dll", "msvcrt.dll",
              "advapi32.dll", "bcrypt.dll", "user32.dll"}
    require(all(name.lower() in system or re.fullmatch(r"api-ms-win-crt-[a-z0-9-]+\.dll", name.lower())
                for name in names), "Helper requires non-system loader dependencies: " + ", ".join(names))
    require(len({name.lower() for name in names}) == len(names), "Duplicate helper imports")
    return names


def patched_header(raw):
    require(hashlib.sha256(raw).hexdigest() == ORIGINAL_SHA256, "Original polling implementation changed; re-review diagnostic patch")
    text = raw.decode()
    replacements = [
        ("#include <thread>\n", '#include <thread>\n#include "../../tools/admission_003/completion_002/cadence/poll_observer.hpp"\n'),
        ("                                        TIMER_ALL_ACCESS)) {}",
         "                                        TIMER_ALL_ACCESS)) {\n        cybersand::poll_diagnostic::created(handle_ != nullptr, handle_ ? 0 : GetLastError());\n    }"),
        ("        if (handle_ != nullptr) CloseHandle(handle_);",
         "        if (handle_ != nullptr) {\n            const bool ok = CloseHandle(handle_) != 0;\n            cybersand::poll_diagnostic::closed(ok, ok ? 0 : GetLastError());\n        }"),
        ("        return SetWaitableTimer(handle_, &due, 0, nullptr, nullptr, FALSE) != 0 &&\n               WaitForSingleObject(handle_, INFINITE) == WAIT_OBJECT_0;",
         "        const bool armed = SetWaitableTimer(handle_, &due, 0, nullptr, nullptr, FALSE) != 0;\n"
         "        cybersand::poll_diagnostic::armed(armed, armed ? 0 : GetLastError());\n"
         "        if (!armed) return false;\n"
         "        const DWORD waited = WaitForSingleObject(handle_, INFINITE);\n"
         "        cybersand::poll_diagnostic::waited(waited, waited == WAIT_FAILED ? GetLastError() : 0, waited == WAIT_OBJECT_0);\n"
         "        return waited == WAIT_OBJECT_0;"),
        ("    usec = std::min(usec, kMaximumWorkerPollDelayUsec);",
         "    usec = std::min(usec, kMaximumWorkerPollDelayUsec);\n    cybersand::poll_diagnostic::Observation observation(usec);"),
        ("    if (timer.wait(usec)) return;",
         "    if (timer.wait(usec)) { cybersand::poll_diagnostic::high_resolution(); return; }"),
        ("    std::this_thread::sleep_for(std::chrono::microseconds(usec));",
         "    cybersand::poll_diagnostic::fallback();\n    std::this_thread::sleep_for(std::chrono::microseconds(usec));")]
    for before, after in replacements:
        require(text.count(before) == 1, "Diagnostic patch hunk is ambiguous")
        text = text.replace(before, after)
    return text.encode()


def build(args):
    tree = subprocess.check_output(["git", "rev-parse", "HEAD^{tree}"], cwd=ROOT).decode().strip()
    source_identity(ROOT, args.expected_source, tree)
    require(os.name != "nt", "Use the existing pinned Linux-hosted cross-build toolchain")
    out = args.output.resolve(); out.mkdir(parents=True, exist_ok=False)
    header = ROOT / HEADER; original = header.read_bytes(); patched = patched_header(original)
    tool_inputs = observer_inputs(ROOT, HERE.glob("*"))
    report = {"schema":"cybersand.poll-diagnostic-build.v1", "diagnostic_only":True,
        "production_native_candidate":False, "source":args.expected_source, "tree":tree,
        "original_header_sha256":digest(header), "patched_header_sha256":hashlib.sha256(patched).hexdigest(),
        "observer_inputs":tool_inputs, "status":"building", "original_header_restored":False}
    receipt = out / "diagnostic-provenance.json"
    def save(): receipt.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    save()
    environment = os.environ.copy()
    dll = out / "cybersand_native.windows.x86_64.dll"
    environment["CYBERSAND_NATIVE_OUTPUT"] = str(dll)
    report["build_command"] = ["bash", str(ROOT / "tools/build_native_extension_windows.sh")]
    prior_term=signal.signal(signal.SIGTERM,cancel)
    try:
        header.write_bytes(patched)
        process = owned_call.execute(report["build_command"],cwd=ROOT,env=environment,log=out/"build.log",
            timeout=execution_policy.watchdog_seconds("native_compile_seconds"))
        report["build_process"]=process
        require(process["returncode"]==0 and not process["timed_out"] and not process["had_survivors"], "Pinned diagnostic native build failed")
        compiler = os.environ.get("WINDOWS_CXX", os.environ.get("MINGW_CXX", "x86_64-w64-mingw32-g++"))
        command = helper_command(compiler, out / "poll-observer-benchmark.exe")
        helper=owned_call.execute(command,cwd=ROOT,env=environment,log=out/"benchmark-build.log",timeout=180)
        report["benchmark_process"]=helper
        require(helper["returncode"]==0 and not helper["timed_out"] and not helper["had_survivors"], "Diagnostic helper build failed")
        inspector = shutil.which("objdump")
        require(inspector is not None, "Read-only PE import inspector unavailable")
        import_log = out / "benchmark-imports.log"
        inspection = owned_call.execute([inspector, "-p", str(out / "poll-observer-benchmark.exe")],
            cwd=ROOT, env=environment, log=import_log, timeout=30)
        report["benchmark_import_process"] = inspection
        require(inspection["returncode"] == 0 and not inspection["timed_out"] and not inspection["had_survivors"],
                "Helper import inspection failed")
        imports = helper_imports(import_log.read_text())
        report.update(status="built", compiler_command=command,
            dll={"file":dll.name,"sha256":digest(dll),"bytes":dll.stat().st_size},
            benchmark={"file":"poll-observer-benchmark.exe","sha256":digest(out / "poll-observer-benchmark.exe"),
                "imports":imports,"import_log":"benchmark-imports.log","import_log_sha256":digest(import_log)})
    except Exception as error:
        report.update(status="failed", error=type(error).__name__ + ": " + str(error))
    except BaseException as error:
        report.update(status="cancelled",error=type(error).__name__+": "+str(error))
        raise
    finally:
        try:
            uncertain=any(json.loads(path.read_text()).get("cleanup_uncertain",False) for path in out.glob("*.process.json"))
            report["cleanup_uncertain"]=uncertain
            require(not uncertain,"Compiler ownership uncertain; retain patched bytes for explicit recovery after retirement")
            require(header.read_bytes() in (original,patched), "Diagnostic source changed unexpectedly; refusing blind restore")
            if header.read_bytes()==patched: header.write_bytes(original)
            report["original_header_restored"] = header.read_bytes() == original
            source_identity(ROOT, args.expected_source, tree)
        finally:
            save()
            signal.signal(signal.SIGTERM,prior_term)
    return 0 if report["status"] == "built" else 1


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--expected-source", required=True)
    parser.add_argument("--output", type=Path, required=True)
    raise SystemExit(build(parser.parse_args()))
