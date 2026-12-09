#!/usr/bin/env python3
"""Read owned, terminated Main EGL caches and attribute exact DXBC off-line.

The run command owns one separate post-cold Main process. It never edits a cache,
changes a compiler, or grants a cold startup pass. The C++ helper separately measures D3DCompile, device creation and
pixel-shader creation in its own process. Every compiler result must reproduce
the entire DXBC extracted from its actual producer's cache.
"""
from __future__ import annotations

import argparse
import ctypes
import gzip
import hashlib
import io
import json
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import time
from types import SimpleNamespace

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools/pubpres_playability_build"))
from process_owner import OwnedProcess, bounded_process

ANGLE = "aaebda1c5a40"
MAX_FILE = 16 * 1024 * 1024
MAX_EXPANDED = 32 * 1024 * 1024
MAX_TOTAL = 512 * 1024 * 1024
MAX_FILES = 512
MAX_TRIALS = 8
MAX_BINARY = 512 * 1024 * 1024
PROFILE_KEYS = ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME")
STAGES = {0: "pixel", 1: "vertex", 2: "geometry", 3: "hull", 4: "domain", 5: "compute"}
OUTPUT_STUB = b"@@ PIXEL OUTPUT @@"


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(data):
    return hashlib.sha256(data).hexdigest()


def identity(path, maximum=MAX_FILE):
    path = Path(path).resolve(strict=True)
    before = path.stat()
    require(path.is_file() and before.st_size <= maximum, "File is absent or exceeds capacity: " + str(path))
    digest, size = hashlib.sha256(), 0
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            size += len(block)
            require(size <= maximum, "File grew beyond capacity: " + str(path))
            digest.update(block)
    after = path.stat()
    require(size == before.st_size == after.st_size and before.st_mtime_ns == after.st_mtime_ns,
            "File changed during identity readback: " + str(path))
    return {"path": str(path), "bytes": size, "sha256": digest.hexdigest()}


def write_json(path, value):
    path.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n", encoding="utf-8")


class Reader:
    def __init__(self, data, offset):
        self.data, self.offset = data, offset

    def take(self, size):
        require(isinstance(size, int) and 0 <= size <= MAX_FILE and self.offset + size <= len(self.data), "Truncated or excessive ANGLE field")
        value = self.data[self.offset:self.offset + size]
        self.offset += size
        return value

    def integer(self, size=4):
        return int.from_bytes(self.take(size), "little")

    def count(self, maximum=256):
        value = self.integer(8)
        require(value <= maximum, "ANGLE vector capacity exceeded")
        return value

    def string(self):
        return self.take(self.count(MAX_FILE))


def dxbc(data):
    """Validate container/chunk bounds and preserve all bytes, not just SHEX."""
    require(32 <= len(data) <= MAX_FILE and data[:4] == b"DXBC", "DXBC header absent")
    require(int.from_bytes(data[20:24], "little") == 1, "DXBC version unsupported")
    require(int.from_bytes(data[24:28], "little") == len(data), "DXBC total length differs")
    count = int.from_bytes(data[28:32], "little")
    require(0 < count <= 64 and 32 + 4 * count <= len(data), "DXBC chunk table invalid")
    intervals, chunks = [], {}
    for index in range(count):
        offset = struct.unpack_from("<I", data, 32 + index * 4)[0]
        require(offset % 4 == 0 and offset >= 32 + 4 * count and offset + 8 <= len(data), "DXBC chunk offset invalid")
        tag = data[offset:offset + 4].decode("ascii")
        length = struct.unpack_from("<I", data, offset + 4)[0]
        end = offset + 8 + length
        require(end <= len(data) and tag not in chunks, "DXBC chunk length or duplicate invalid")
        require(all(end <= left or offset >= right for left, right in intervals), "DXBC chunks overlap")
        intervals.append((offset, end))
        payload = data[offset + 8:end]
        chunks[tag] = {"bytes": length, "sha256": sha(payload)}
        if tag in ("SHEX", "SHDR"):
            require(length >= 8 and length % 4 == 0, "Shader token stream invalid")
            version, words = struct.unpack_from("<II", payload)
            require(words * 4 == length and version >> 16 in STAGES, "Shader token count or stage invalid")
            chunks[tag].update(stage=STAGES[version >> 16], major=(version >> 4) & 15, minor=version & 15)
        if tag == "STAT" and length >= 4:
            chunks[tag]["instructions"] = struct.unpack_from("<I", payload)[0]
    programs = [value for key, value in chunks.items() if key in ("SHEX", "SHDR")]
    require(len(programs) == 1, "DXBC must contain one executable token stream")
    return {"bytes": len(data), "sha256": sha(data), "stage": programs[0]["stage"], "chunks": chunks}


def palette_program(data, offset, template):
    """Pinned x64 ProgramExecutableD3D tail, not a search-based wrapper guess.

    Fragment follows Vertex/TessControl/TessEvaluation/Geometry and precedes
    Compute. BinaryStream promotes 32-bit fields to32 and size_t to64. The three
    workaround bools are serialized as raw struct bytes. Unsupported layouts
    refuse off-line reconstruction; their source/cache identity remains retained.
    """
    reader = Reader(data, offset + len(template))
    require(reader.take(3) == b"\0\0\0", "Nondefault fragment compiler workarounds")
    require(reader.string() == b"" and reader.take(3) == b"\0\0\0", "Unexpected compute shader")
    frag_depth = reader.integer()
    flags = [reader.integer() for _ in range(6)]
    require(frag_depth == 0 and flags[0] == 0 and all(flag in (0, 1) for flag in flags), "Depth/sample-mask output unsupported")
    require(reader.count() == 1, "Only actual single output-key layout supported")
    value_type, name, source = reader.integer(), reader.string(), reader.string()
    # PixelShaderOutputVariable declares both coordinates as size_t, including
    # when their value is zero. The pinned x64 archive therefore stores8 each.
    location, index = reader.integer(8), reader.integer(8)
    require(value_type == 0x8B52 and name == source == b"out_frag_color" and location == index == 0,
            "Actual palette output key differs from pinned single float4")
    reader.string()  # Geometry preamble, preserved in raw cache identity.
    vertices = []
    for _ in range(reader.count(64)):
        inputs = [reader.integer() for _ in range(reader.count(64))]
        binary = reader.take(reader.count(MAX_FILE))
        parsed = dxbc(binary)
        require(parsed["stage"] == "vertex", "Vertex executable stage mismatch")
        vertices.append({"inputs": inputs, "binary": binary, "identity": parsed})
    pixels = []
    for _ in range(reader.count(64)):
        outputs = [reader.integer() for _ in range(reader.count(16))]
        require(outputs == [0x8CE0], "Pixel output signature is not actual COLOR_ATTACHMENT0")
        require(reader.count() == 0, "Image2D dynamic binding is unsupported")
        binary = reader.take(reader.count(MAX_FILE))
        parsed = dxbc(binary)
        require(parsed["stage"] == "pixel", "Pixel executable stage mismatch")
        pixels.append({"outputs": outputs, "binary": binary, "identity": parsed})
    require(vertices and pixels, "Program has no complete vertex/pixel executables")
    require(template.count(OUTPUT_STUB) == 1, "Output substitution marker is absent or ambiguous")
    output = (b"struct PS_OUTPUT\n{\n    float4 out_frag_color : SV_TARGET0;\n};\n\n"
              b"PS_OUTPUT generateOutput()\n{\n    PS_OUTPUT output;\n"
              b"    output.out_frag_color = out_frag_color;\n    return output;\n}\n")
    reconstructed = template.replace(OUTPUT_STUB, output)
    require(b"@@" not in reconstructed, "Other dynamic HLSL stubs remain unresolved")
    return {"template": template, "reconstructed": reconstructed, "vertices": vertices, "pixels": pixels,
            "fragment_workarounds": [False, False, False], "fragment_flags": flags}


def extract_cache(data):
    programs = []
    for match in re.finditer(rb"struct PS_INPUT\n", data):
        offset = match.start()
        if offset < 8:
            continue
        length = struct.unpack_from("<Q", data, offset - 8)[0]
        if length > MAX_FILE or offset + length > len(data):
            continue
        template = data[offset:offset + length]
        if b"f_m_material_colour" not in template:
            continue
        programs.append(palette_program(data, offset, template))
    require(len(programs) <= 1, "Multiple palette templates in one cache entry")
    return programs


def require_committed_paths(git, required):
    """Retain exact path membership without twelve serial Git process starts."""
    registered = git("ls-files", "--", *required).splitlines()
    require(len(registered) == len(required) and sorted(registered) == sorted(required),
            "Diagnostic source must be committed")


def source_identity(expected):
    def git(*arguments):
        return subprocess.check_output(["git", *arguments], cwd=ROOT, timeout=30).decode().strip()
    require(re.fullmatch(r"[0-9a-f]{40}", expected) is not None, "Exact40-character source required")
    require(git("rev-parse", "HEAD") == expected, "Source differs from expected HEAD")
    scopes = ["godot/scripts", "godot/shaders", "godot/main.tscn", "godot/project.godot",
              "tools/admission_003/material_domain", "tools/play/palette_windows_compiler.py",
              "tools/ci", "tools/pubpres_playability_build/process_owner.py", "tools/rapier_production",
              "tools/admission_003/completion_002/qualification"]
    require(git("diff", "HEAD", "--", *scopes) == "", "Uncommitted shader or diagnostic source")
    required = ["tools/admission_003/material_domain/angle_program_probe.py",
                "tools/admission_003/material_domain/angle_program_probe.cpp",
                "tools/play/palette_windows_compiler.py", "tools/pubpres_playability_build/process_owner.py",
                "tools/ci/run_windows_godot_regressions.py", "tools/ci/run_godot_regressions.py",
                "tools/ci/execution_policy.py", "tools/ci/native_candidate_identity.py",
                "tools/ci/check_repository.py", "tools/rapier_production/runtime_publication.py",
                "tools/admission_003/completion_002/qualification/isolated_cli.py",
                "tools/admission_003/completion_002/qualification/owner_cache_custody.py"]
    require_committed_paths(git, required)
    return {"commit": expected, "tree": git("rev-parse", "HEAD^{tree}"),
            "diagnostic_inputs": {path: identity(ROOT / path) for path in required}}


def build_owned_processes(owner):
    """Bounded, read-only census of the compiler's Job before owned cleanup.

    A compiler may finish while its own build helper still exists. This is not
    an application/process admission exemption: only the separate helper
    BUILD uses this census and the explicit cleanup receipt below.
    """
    result = {"scope": "owned build Job only; image path is not an in-memory image hash",
              "maximum_processes": 64, "processes": [], "complete": False}
    if os.name != "nt":
        result["unavailable"] = "Windows Job census unavailable on this supplemental platform"
        return result
    from ctypes import wintypes as w
    class ProcessList(ctypes.Structure):
        _fields_ = [("assigned", w.DWORD), ("listed", w.DWORD), ("pids", ctypes.c_size_t * 64)]
    kernel = owner.k
    kernel.QueryFullProcessImageNameW.argtypes = [w.HANDLE, w.DWORD, w.LPWSTR, ctypes.POINTER(w.DWORD)]
    kernel.QueryFullProcessImageNameW.restype = w.BOOL
    kernel.GetExitCodeProcess.argtypes, kernel.GetExitCodeProcess.restype = [w.HANDLE, ctypes.POINTER(w.DWORD)], w.BOOL
    kernel.IsProcessInJob.argtypes, kernel.IsProcessInJob.restype = [w.HANDLE, w.HANDLE, ctypes.POINTER(w.BOOL)], w.BOOL
    value = ProcessList()
    if not kernel.QueryInformationJobObject(owner.job, 3, ctypes.byref(value), ctypes.sizeof(value), None):
        result["error"] = {"operation": "QueryInformationJobObject", "winerror": ctypes.get_last_error()}
        return result
    result.update(assigned=int(value.assigned), listed=int(value.listed))
    if value.listed > 64 or value.assigned > 64:
        result["error"] = "Owned build process capacity exceeded"
        return result
    for pid in value.pids[:value.listed]:
        row = {"pid": int(pid)}
        result["processes"].append(row)
        handle = kernel.OpenProcess(0x1000, False, pid)  # QUERY_LIMITED_INFORMATION
        if not handle:
            row["error"] = {"operation": "OpenProcess", "winerror": ctypes.get_last_error()}
            continue
        try:
            member = w.BOOL()
            if not kernel.IsProcessInJob(handle, owner.job, ctypes.byref(member)) or not member.value:
                row["error"] = {"operation": "IsProcessInJob", "winerror": ctypes.get_last_error()}
                continue
            row["owned_job_member"] = True
            code = w.DWORD()
            if kernel.GetExitCodeProcess(handle, ctypes.byref(code)):
                row["exit_code"] = int(code.value)
            else:
                row["exit_code_error"] = ctypes.get_last_error()
            path, count = ctypes.create_unicode_buffer(32768), w.DWORD(32768)
            if kernel.QueryFullProcessImageNameW(handle, 0, path, ctypes.byref(count)):
                row["image_path"] = path.value
            else:
                row["image_path_error"] = ctypes.get_last_error()
        finally:
            kernel.CloseHandle(handle)
    result["complete"] = all(row.get("owned_job_member") is True and "image_path" in row
                             and "exit_code" in row for row in result["processes"])
    return result


def diagnostic_build_process(command, *, cwd, stdout, timeout=180, record=None):
    """Keep compiler exit and build-helper teardown separate, never synthesize0.

    Build tools can outlive a completed compiler. We retain those identities,
    retire only this Job, and require its verified empty closure. The actual
    engine and D3D API trials continue to use the unchanged natural-exit owner.
    """
    report = {} if record is None else record
    report.update(watchdog_seconds=timeout, compiler_returncode=None,
                  timed_out=False, compiler_completed_before_watchdog=False,
                  tree_closed=False, owned_build_helpers_cleaned=False)
    started = time.perf_counter()
    with OwnedProcess(command, cwd=cwd, stdout=stdout, stderr=subprocess.STDOUT) as owner:
        report["compiler_pid"] = owner.process.pid
        try:
            remaining = timeout - (time.perf_counter() - started)
            if remaining <= 0:
                raise subprocess.TimeoutExpired(command, timeout)
            report["compiler_returncode"] = owner.process.wait(timeout=remaining)
            report["compiler_terminal_observed_seconds"] = time.perf_counter() - started
            report["timed_out"] = report["compiler_terminal_observed_seconds"] >= timeout
            report["compiler_completed_before_watchdog"] = report["compiler_returncode"] == 0 and not report["timed_out"]
        except subprocess.TimeoutExpired:
            report["timed_out"] = True
            report["compiler_terminal_observed_seconds"] = time.perf_counter() - started
        finally:
            # Stop a still-live compiler on timeout OR cancellation before the
            # bounded census. It cannot extend the live compiler's180s clock.
            # Never use taskkill or terminate helpers outside this owned Job.
            if owner.process.poll() is None:
                if os.name == "nt":
                    terminate_job_now(owner, 124 if report["timed_out"] else 125)
                else:
                    owner.process.kill()
            try:
                report["before_cleanup"] = build_owned_processes(owner)
            except Exception as error:
                report["before_cleanup"] = {"complete": False, "error": repr(error)}
            report["owned_build_helpers_cleaned"] = owner.close()
            report["tree_closed"] = owner.closed
            report["cleanup_finished_seconds"] = time.perf_counter() - started
    return report


def validate_built_helper(path):
    """Check the actual linked artifact, not just the presence of an output."""
    record = identity(path)
    with Path(path).open("rb") as stream:
        header = stream.read(64)
        require(len(header) == 64 and header[:2] == b"MZ", "Built helper lacks a DOS/PE header")
        pe_offset = int.from_bytes(header[60:64], "little")
        require(64 <= pe_offset <= record["bytes"] - 26, "Built helper PE offset is invalid")
        stream.seek(pe_offset)
        pe = stream.read(26)
        require(pe[:4] == b"PE\0\0" and int.from_bytes(pe[4:6], "little") == 0x8664
                and int.from_bytes(pe[24:26], "little") == 0x20b, "Built helper is not an x64 PE32+ executable")
    require(identity(path) == record, "Built helper changed during validation")
    return record


def build(args):
    require(os.name == "nt", "Actual Windows SDK developer environment required")
    source = source_identity(args.expected_source)
    compiler = shutil.which("cl.exe")
    require(compiler is not None, "cl.exe unavailable; initialize the installed Windows SDK developer environment")
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    executable = out / "angle_program_probe.exe"
    cpp = Path(__file__).with_suffix(".cpp")
    command = [compiler, "/nologo", "/Bv", "/std:c++17", "/EHsc", "/O2", "/W4", "/utf-8",
               "/DUNICODE", "/D_UNICODE", "/Fe:" + str(executable), "/Fo:" + str(out / "angle_program_probe.obj"),
               str(cpp), "/link", "d3d11.lib", "dxgi.lib"]
    report = {"schema": "cybersand.angle-probe-build.v2", "source": source, "cpp": identity(cpp),
              "compiler": identity(compiler), "command": command, "status": "running",
              "scope": "Separate diagnostic helper build; root compiler must naturally return0 before180s; owned build helpers may be retired with an explicit receipt",
              "application_admission": False, "api_trial_admission": False,
              "sdk_environment": {key: os.environ.get(key, "") for key in
                  ("VCToolsVersion", "WindowsSDKVersion", "VSCMD_ARG_TGT_ARCH")}}
    write_json(out / "build.json", report)
    try:
        report["process"] = {}
        with (out / "build.log").open("wb") as log:
            process = diagnostic_build_process(command, cwd=out, stdout=log, timeout=180, record=report["process"])
        report.update(process=process, returncode=process["compiler_returncode"],
                      timeout=process["timed_out"], log=identity(out / "build.log"))
        require(process["compiler_completed_before_watchdog"] and process["tree_closed"],
                "Diagnostic compiler did not naturally succeed before its watchdog or its owned tree did not close")
        require(not process["owned_build_helpers_cleaned"] or process["before_cleanup"].get("complete") is True,
                "Owned build helper cleanup lacked a complete bounded process identity census")
        report["executable"] = validate_built_helper(executable)
        require(source_identity(args.expected_source) == source, "Diagnostic source changed during build")
        report["status"] = "built"
    except BaseException as error:
        report.update(status="failed", error=repr(error))
        write_json(out / "build.json", report)
        if not isinstance(error, Exception):
            raise  # Uncertain ownership/cancellation is terminal, never retried.
    write_json(out / "build.json", report)
    print(json.dumps({"status": report["status"], "receipt": str(out / "build.json")}))
    return int(report["status"] != "built")


def observe(args):
    """One existing bounded reader, entered only after the returned-world receipt.

    The caller does not hold the engine open or extend its original watchdog. A
    naturally exited engine is an unavailable observation, never a guessed DLL.
    """
    require(os.name == "nt", "Actual Windows required for loaded compiler identity")
    authentication_started = time.perf_counter()
    source = source_identity(args.expected_source)
    source_authentication_seconds = time.perf_counter() - authentication_started
    ready = json.loads(args.producer_receipt.read_text(encoding="utf-8"))
    require(ready.get("source") == args.expected_source and ready.get("first_requested_world_drawn") is True
            and ready.get("workbench_installed") is True and type(ready.get("process_id")) is int,
            "Actual installed-world return and source-bound engine PID required before observation")
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    engine_identity_started = time.perf_counter()
    engine_identity = identity(ready["executable_path"], MAX_BINARY)
    engine_identity_seconds = time.perf_counter() - engine_identity_started
    report = {"schema": "cybersand.angle-compiler-after-world.v1", "source": source,
              "producer_receipt": identity(args.producer_receipt), "producer_pid": ready["process_id"],
              "engine": engine_identity, "status": "running",
              "source_authentication_seconds": source_authentication_seconds,
              "engine_identity_seconds": engine_identity_seconds,
              "scope": "One read-only loaded-module observation entered after installed-world return; no compiler timing, lifetime extension or cold claim"}
    write_json(out / "compiler.json", report)
    try:
        sys.path.insert(0, str(ROOT / "tools/play"))
        from palette_windows_compiler import observe_loaded_compiler
        began = time.perf_counter()
        observed = observe_loaded_compiler(ready["process_id"])
        report.update(observation=observed, observation_elapsed_seconds=time.perf_counter()-began)
        require(observed.get("helper_joined") is True, "Compiler observer helper not joined")
        if observed.get("status") == "unavailable":
            report["status"] = "unavailable"
        else:
            require(observed.get("status") == "observed" and observed.get("requested_pid") == ready["process_id"],
                    "Compiler observation does not match source-bound engine PID")
            require(Path(observed["process"]["image_path"]).resolve() == Path(ready["executable_path"]).resolve(),
                    "Observed live process is not the producer executable")
            report["status"] = "observed"
        require(identity(args.producer_receipt) == report["producer_receipt"], "Producer receipt changed during observation")
    except Exception as error:
        report.update(status="failed", error=repr(error))
    write_json(out / "compiler.json", report)
    print(json.dumps({"status": report["status"], "receipt": str(out / "compiler.json")}))
    return 0 if report["status"] == "observed" else 3


def cache_inventory(root):
    root = Path(root).resolve(strict=True)
    require(root.is_dir(), "Owned profile root is absent")
    entries, size = [], 0
    for path in sorted(root.rglob("*.cache")):
        if path.parent.name != "EGL":
            continue
        require(not path.is_symlink() and path.resolve().is_relative_to(root), "Cache escaped owned directory")
        require(len(entries) < MAX_FILES, "Cache population exceeded bound")
        item = identity(path)
        size += item["bytes"]
        require(size <= MAX_TOTAL, "Total compressed cache exceeded bound")
        entries.append({**item, "relative_path": path.relative_to(root).as_posix()})
    return entries


def sealed_producer(path, expected_source):
    """Accept only this orchestrator's completed, fresh-profile owned process."""
    value = json.loads(Path(path).read_text(encoding="utf-8"))
    require(value.get("schema") == "cybersand.angle-main-producer.v1"
            and value.get("source") == expected_source and value.get("status") == "completed",
            "Completed exact-source diagnostic producer required")
    process = value.get("process", {})
    require(process.get("returncode") == 0 and process.get("timed_out") is False
            and process.get("completed_before_watchdog") is True
            and process.get("tree_closed") is True and process.get("had_survivors") is False
            and process.get("ready_pid_in_owned_job") is True,
            "Natural successful producer shutdown and complete process ownership required")
    require(value.get("observed_angle_revision") == ANGLE, "Producer did not observe the pinned ANGLE revision")
    log_path = Path(process["log"]["path"])
    require(log_path.resolve() == Path(path).resolve().parent / "main.log"
            and identity(log_path) == process["log"], "Producer engine log changed")
    require(set(re.findall(r"ANGLE[^\r\n]*git hash: ([0-9a-f]+)", log_path.read_text(encoding="utf-8", errors="replace"))) == {ANGLE},
            "Actual engine log does not identify exactly the pinned ANGLE revision")
    root = Path(value["profile_root"]).resolve(strict=True)
    require(root == Path(path).resolve().parent / "profiles" and value.get("profiles_initially_empty") is True,
            "Producer profiles are not this manifest's isolated initially empty directory")
    require(set(value["profiles"]) == set(PROFILE_KEYS)
            and all(Path(value["profiles"][key]).resolve(strict=True) == root / key for key in PROFILE_KEYS),
            "All seven profile paths must match the owned producer")
    ready_path = Path(value["producer_receipt"]["path"])
    require(ready_path.resolve() == Path(path).resolve().parent / "installed-world.json"
            and identity(ready_path) == value["producer_receipt"], "Producer readiness receipt is unbound or changed")
    ready = json.loads(ready_path.read_text(encoding="utf-8"))
    require(ready.get("source") == expected_source["commit"] and ready.get("workbench_installed") is True
            and ready.get("first_requested_world_drawn") is True
            and ready.get("process_id") == process.get("ready_pid"), "Actual producer readiness differs")
    require(identity(ready["executable_path"], MAX_BINARY) == value["engine_executable"], "Producer engine changed")
    require(cache_inventory(root) == value["cache_after"], "Producer cache inventory changed after lifecycle seal")
    return value, ready, root


def extract(args):
    source = source_identity(args.expected_source)
    lifecycle, producer, root = sealed_producer(args.producer_manifest, source)
    out = args.output.resolve()
    require(not out.is_relative_to(root), "Extraction output must be outside the read-only producer profiles")
    out.mkdir(parents=True, exist_ok=False)
    report = {"schema": "cybersand.angle-program-extract.v1", "source": source,
              "angle_source": ANGLE, "status": "running", "entries": [], "programs": [],
              "scope": "Read-only sealed owned producer cache after natural exit. Separate post-cold diagnostic, never startup qualification."}
    receipt = out / "extraction.json"
    write_json(receipt, report)
    try:
        report["producer_manifest"] = identity(args.producer_manifest)
        report["producer_receipt"] = lifecycle["producer_receipt"]
        report["producer_installed_world"] = producer
        expanded_total = 0
        for owned_entry in lifecycle["cache_after"]:
            path = Path(owned_entry["path"])
            before = identity(path)
            with gzip.GzipFile(fileobj=io.BytesIO(path.read_bytes())) as compressed:
                raw = compressed.read(MAX_EXPANDED + 1)
            require(len(raw) <= MAX_EXPANDED, "Expanded cache exceeded bound")
            expanded_total += len(raw)
            require(expanded_total <= MAX_TOTAL, "Total expanded cache exceeded bound")
            entry = {**before, "relative_path": path.relative_to(root).as_posix(),
                     "expanded_bytes": len(raw), "expanded_sha256": sha(raw)}
            report["entries"].append(entry)
            for program in extract_cache(raw):
                directory = out / ("program-" + str(len(report["programs"])).zfill(3))
                directory.mkdir()
                template, reconstructed = directory / "template.hlsl", directory / "input.hlsl"
                template.write_bytes(program["template"])
                reconstructed.write_bytes(program["reconstructed"])
                row = {"cache": entry, "template": identity(template), "input": identity(reconstructed),
                       "vertices": [], "pixels": [], "fragment_flags": program["fragment_flags"]}
                for kind in ("vertices", "pixels"):
                    for index, item in enumerate(program[kind]):
                        binary = directory / (kind + "-" + str(index) + ".dxbc")
                        binary.write_bytes(item["binary"])
                        row[kind].append({**item["identity"], "file": str(binary),
                                          "layout": item.get("inputs", item.get("outputs"))})
                report["programs"].append(row)
            require(identity(path) == before, "Producer cache changed during readback")
            write_json(receipt, report)
        require(cache_inventory(root) == lifecycle["cache_after"], "Producer cache population changed during extraction")
        require(report["programs"], "No complete palette program in owned cache")
        report.update(status="extracted", palette_program_count=len(report["programs"]),
            unique_pixel_dxbc=len({item["sha256"] for program in report["programs"] for item in program["pixels"]}))
    except Exception as error:
        report.update(status="failed", error=repr(error))
    write_json(receipt, report)
    print(json.dumps({"status": report["status"], "programs": len(report["programs"]), "receipt": str(receipt)}))
    return int(report["status"] != "extracted")


def probe(args):
    require(os.name == "nt", "Actual Windows required for D3D API execution")
    source = source_identity(args.expected_source)
    extraction = json.loads(args.extraction.read_text(encoding="utf-8"))
    require(extraction.get("status") == "extracted" and extraction.get("source") == source, "Extraction source identity differs")
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    built = json.loads(args.build_receipt.read_text(encoding="utf-8"))
    observed = json.loads(args.compiler_observation.read_text(encoding="utf-8"))
    require(built.get("status") == "built" and built.get("source") == source, "Probe build is not source bound")
    require(observed.get("status") == "observed" and observed.get("source") == source
            and observed.get("producer_receipt") == extraction.get("producer_receipt"), "Actual producer compiler observation absent or mismatched")
    probe_path = Path(built["executable"]["path"])
    compiler_path = Path(observed["observation"]["module"]["path"])
    probe_id, compiler = identity(probe_path), identity(compiler_path)
    require(probe_id == built["executable"] and compiler["sha256"] == observed["observation"]["module"]["sha256"],
            "Probe or actual observed compiler hash differs")
    report = {"schema": "cybersand.angle-program-stages.v1", "source": source,
              "extraction": identity(args.extraction), "probe": probe_id, "compiler": compiler,
              "driver_type": args.driver_type, "status": "running", "trials": [],
              "engine_adapter_join": "unjoined: engine name and diagnostic DXGI LUID are separately observed; no same-adapter timing claim",
              "scope": "Separate post-cold own-process APIs, not engine intervals or GPU times. Compiler byte identity required. Adapter must be joined explicitly; cache coldness unknown."}
    report["requested_trials"] = sum(len(program["pixels"]) for program in extraction["programs"]) * args.repetitions
    report["maximum_trials"] = MAX_TRIALS
    report["maximum_api_watchdog_seconds"] = MAX_TRIALS * 180
    receipt = out / "stages.json"
    write_json(receipt, report)
    try:
        require(0 < report["requested_trials"] <= MAX_TRIALS,
                "Complete API trial population exceeds bounded capacity; no partial or truncated attribution")
        for program_index, program in enumerate(extraction["programs"]):
            source_path = Path(program["input"]["path"])
            require(identity(source_path) == program["input"], "Reconstructed HLSL changed")
            for pixel_index, expected in enumerate(program["pixels"]):
                expected_path = Path(expected["file"])
                require(identity(expected_path)["sha256"] == expected["sha256"], "Actual cached DXBC changed")
                for repetition in range(args.repetitions):
                    directory = out / f"program-{program_index}-pixel-{pixel_index}-trial-{repetition}"
                    directory.mkdir()
                    output = directory / "compiled.dxbc"
                    command = [str(probe_path), str(source_path), str(expected_path), str(output),
                               str(compiler_path), args.driver_type]
                    trial = {"command": command, "watchdog_seconds": 180, "program": program_index,
                             "pixel": pixel_index, "repetition": repetition}
                    began = time.perf_counter()
                    with (directory / "stdout.jsonl").open("wb") as log:
                        code, timed_out = bounded_process(command, cwd=directory, stdout=log, timeout=180)
                    trial.update(returncode=code, timeout=timed_out, elapsed_seconds=time.perf_counter()-began,
                                 log=identity(directory / "stdout.jsonl"))
                    report["trials"].append(trial)
                    write_json(receipt, report)
                    events = [json.loads(line) for line in (directory / "stdout.jsonl").read_text(encoding="utf-8").splitlines()]
                    trial["events"] = events
                    require(code == 0 and not timed_out, "API helper did not naturally succeed")
                    phases = [event for event in events if event.get("event") == "phase_end"]
                    require([event["phase"] for event in phases] == ["D3DCompile", "D3D11CreateDevice", "CreatePixelShader"]
                            and all(event["hresult"] == 0 for event in phases), "API phase set did not succeed")
                    configuration = [event for event in events if event.get("event") == "configuration"]
                    require(len(configuration) == 1 and Path(configuration[0]["loaded_compiler"]).resolve() == compiler_path.resolve(),
                            "Actual loaded compiler differs")
                    require(identity(output)["sha256"] == expected["sha256"], "Entire compiled/cache DXBC differs")
                    trial["compiled"] = identity(output)
                    require(identity(probe_path) == probe_id and identity(compiler_path) == compiler
                            and identity(source_path) == program["input"], "API input changed during execution")
                    write_json(receipt, report)
        require(source_identity(args.expected_source) == source, "Source changed during execution")
        report["status"] = "observed"
    except Exception as error:
        report.update(status="failed", error=repr(error))
    write_json(receipt, report)
    print(json.dumps({"status": report["status"], "trials": len(report["trials"]), "receipt": str(receipt)}))
    return int(report["status"] != "observed")


def ready_process_is_owned(owner, pid):
    """The console wrapper and actual engine must belong to our Windows Job."""
    from ctypes import wintypes as w
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    kernel.OpenProcess.argtypes, kernel.OpenProcess.restype = [w.DWORD, w.BOOL, w.DWORD], w.HANDLE
    kernel.IsProcessInJob.argtypes, kernel.IsProcessInJob.restype = [w.HANDLE, w.HANDLE, ctypes.POINTER(w.BOOL)], w.BOOL
    kernel.CloseHandle.argtypes, kernel.CloseHandle.restype = [w.HANDLE], w.BOOL
    handle = kernel.OpenProcess(0x1000, False, pid)  # QUERY_LIMITED_INFORMATION
    require(bool(handle), "Returned-world producer already exited or cannot be identified")
    try:
        result = w.BOOL()
        require(bool(kernel.IsProcessInJob(handle, owner.job, ctypes.byref(result))), "Cannot query producer Job membership")
        return bool(result.value)
    finally:
        kernel.CloseHandle(handle)


def terminate_job_now(owner, code):
    """Issue termination immediately; joining is deferred until both clocks stop."""
    require(bool(owner.k.TerminateJobObject(owner.job, code)), "Owned Windows Job could not be terminated at its deadline")


def poll_observer(owner, record, elapsed):
    """No waits or source work here; an exited but unobserved late child fails."""
    if record.get("terminal_observed") or record.get("timed_out"): return
    if elapsed >= record["watchdog_seconds"]:
        record["timed_out"] = True
        record["deadline_observed_seconds"] = elapsed
        if owner.process.poll() is None: terminate_job_now(owner, 124)
    elif owner.process.poll() is not None:
        record["terminal_observed"] = True
        record["terminal_observed_seconds"] = elapsed


def diagnostic_runtime(windows, *, native_candidate=None, published_runtime=False):
    """Authenticate one explicit runtime route without relabelling its build.

    Publication validation is a source/runtime custody observation. Its earlier
    application qualification is not inherited by this separate diagnostic.
    The original fresh-candidate route remains unchanged.
    """
    require((native_candidate is not None) != bool(published_runtime),
            "Exactly one explicit native candidate or committed publication is required")
    if native_candidate is not None:
        return windows.verify_retained_runtime(ROOT, native_candidate=native_candidate.resolve()), None
    sys.path.insert(0, str(ROOT / "tools/rapier_production"))
    import runtime_publication as publication
    runtime = windows.verify_retained_runtime(ROOT)
    custody = {}
    for kind in ("native", "backend"):
        path = publication.PROVENANCE[kind]["windows"]
        raw = (ROOT / path).read_bytes()
        require(windows.git(ROOT, "show", "HEAD:" + path) == raw,
                "Committed publication provenance changed: " + path)
        verified = publication.verify_provenance(ROOT, json.loads(raw), "windows", kind)
        require(verified["materialization"] == "materialized and hash-verified",
                "Published diagnostic runtime bytes were not authenticated")
        custody[kind] = verified
    return runtime, custody


def run(args):
    """One post-cold ordinary Main, then readback and separate API attribution.

    There is no import, warmup, selector toggle, forced draw or extra lifetime in
    an original cold case. The caller runs this only after that case terminates.
    This diagnostic process has its own 180-frame exit and 180-second watchdog.
    """
    require(os.name == "nt", "Actual Windows required for post-cold ANGLE attribution")
    published_runtime = getattr(args, "published_runtime", False)
    out = args.output.resolve()
    out.mkdir(parents=True, exist_ok=False)
    sys.path.insert(0, str(ROOT / "tools/ci"))
    import run_windows_godot_regressions as windows
    import run_godot_regressions as runner
    report = {"schema": "cybersand.angle-main-producer.v1", "status": "running",
              "scope": "Separate post-cold diagnostic Main; fresh profiles do not establish cold global shader caches",
              "full_qualification": False, "cold_acceptance": False, "physical_acceptance": False,
              "material_domain_requested": args.material_domain, "process": {}, "stages": {}}
    receipt = out / "producer.json"
    write_json(receipt, report)
    try:
        with windows.metadata_budget():
            source = source_identity(args.expected_source)
            report["source"] = source
            report["runtime"], report["publication_custody"] = diagnostic_runtime(windows,
                native_candidate=args.native_candidate, published_runtime=published_runtime)
            report["runtime_mode"] = "committed-publication" if published_runtime else "fresh-candidate"
            report["historical_application_qualification_inherited"] = False
            godot, report["engine"] = windows.prepare_godot(args.godot_archive.resolve())
        executable = godot.with_name("Godot_v4.7-stable_win64.exe")
        report["engine_executable"] = identity(executable, MAX_BINARY)
        root = out / "profiles"
        root.mkdir()
        profiles = {}
        for key in PROFILE_KEYS:
            directory = root / key
            directory.mkdir()
            require(not any(directory.iterdir()), "New producer profile is not empty")
            profiles[key] = str(directory)
        report.update(profile_root=str(root), profiles=profiles, profiles_initially_empty=True, cache_before=[])
        ready_path = out / "installed-world.json"
        environment = {key: value for key, value in os.environ.items()
                       if not key.startswith(("CYBERSAND_", "ARCHITECTURE_", "MEGAFLORA_", "ANGLE_"))}
        environment.update(profiles)
        environment.update(CYBERSAND_SOURCE_REVISION=args.expected_source, CYBERSAND_CI_WATCHDOG_SCALE="1",
            CYBERSAND_LAUNCH_READY_RECEIPT=str(ready_path), CYBERSAND_LAUNCH_QUIT_AFTER_READY="0",
            CYBERSAND_PALETTE_MATERIAL_DOMAIN="1" if args.material_domain == "on" else "0",
            GODOT_SILENCE_ROOT_WARNING="1",
            **runner.native_qualification_environment(report["runtime"]["cybersand_runtime"]["sha256"], args.expected_source))
        command = [str(godot), "--path", str(ROOT / "godot"), "--rendering-method", "gl_compatibility",
                   "--rendering-driver", "opengl3_angle", "--audio-driver", "Dummy", "--quit-after", "180",
                   "--", "--workbench", "--rapier-production-owned"]
        process = report["process"]
        process.update(command=command, watchdog_seconds=180, engine_quit_after_frames=180,
                       timed_out=False, ready_pid_in_owned_job=False, tree_closed=False)
        write_json(receipt, report)
        started = time.perf_counter()
        observed = False
        observation_owner, observation_log = None, None
        observation_process = {"watchdog_seconds": 40, "timed_out": False, "cancelled_after_producer_exit": False}
        observation_started = 0.0
        with (out / "main.log").open("wb") as log:
            with OwnedProcess(command, cwd=ROOT, env=environment, stdout=log, stderr=subprocess.STDOUT) as owner:
                process["console_pid"] = owner.process.pid
                try:
                    while True:
                        elapsed = time.perf_counter() - started
                        if elapsed >= 180:
                            process["timed_out"] = True
                            if owner.process.poll() is None: terminate_job_now(owner, 124)
                            break
                        if owner.process.poll() is not None: break
                        if observation_owner is not None:
                            poll_observer(observation_owner, observation_process, time.perf_counter() - observation_started)
                        if not observed and ready_path.is_file():
                            try:
                                ready = json.loads(ready_path.read_text(encoding="utf-8"))
                            except (ValueError, OSError):
                                ready = {}
                            if ready.get("first_requested_world_drawn") is True:
                                observed = True
                                require(ready.get("source") == args.expected_source
                                        and ready.get("rendering_driver") == "opengl3_angle"
                                        and Path(ready["executable_path"]).resolve() == executable.resolve(),
                                        "Ready receipt is not the expected source/engine/ANGLE producer")
                                process["ready_pid"] = ready["process_id"]
                                process["ready_pid_in_owned_job"] = ready_process_is_owned(owner, ready["process_id"])
                                require(process["ready_pid_in_owned_job"], "Ready PID is outside the owned process tree")
                                process["ready_observed_seconds"] = elapsed
                                # The ENTIRE source/hash/module reader runs in a
                                # separately owned child. Parent keeps polling
                                # both clocks; no blocking metadata or helper
                                # join may postpone engine deadline enforcement.
                                if 180 - elapsed > 40:
                                    observation_command = [sys.executable, "-B", str(Path(__file__).resolve()), "observe",
                                        "--expected-source", args.expected_source, "--producer-receipt", str(ready_path),
                                        "--output", str(out / "compiler")]
                                    observation_log = (out / "compiler-observer.log").open("wb")
                                    observation_started = time.perf_counter()
                                    observation_owner = OwnedProcess(observation_command, cwd=ROOT,
                                        stdout=observation_log, stderr=subprocess.STDOUT)
                                    observation_process.update(command=observation_command,
                                        pid=observation_owner.process.pid, started_after_producer_seconds=elapsed)
                                else:
                                    report["stages"]["observe"] = 3
                                    report["observation_unavailable"] = "Insufficient remaining diagnostic watchdog; no lifetime extension"
                                write_json(receipt, report)
                        time.sleep(0.05)
                    process["returncode"] = owner.process.poll()
                    process["elapsed_seconds"] = time.perf_counter() - started
                    process["completed_before_watchdog"] = process["returncode"] == 0 \
                        and process["elapsed_seconds"] < 180 and not process["timed_out"]
                finally:
                    # Terminate both live trees before any potentially blocking
                    # cleanup. The observer never keeps the engine alive. Close
                    # nested owners in reverse order to restore signal handlers.
                    if owner.process.poll() is None: terminate_job_now(owner, 124)
                    try:
                        if observation_owner is not None:
                            poll_observer(observation_owner, observation_process, time.perf_counter() - observation_started)
                            if observation_owner.process.poll() is None:
                                observation_process["cancelled_after_producer_exit"] = True
                                terminate_job_now(observation_owner, 125)
                            observation_process["had_survivors"] = observation_owner.close()
                            observation_process["tree_closed"] = observation_owner.closed
                            observation_process["returncode"] = observation_owner.process.returncode
                            observation_process["elapsed_seconds"] = time.perf_counter() - observation_started
                            report["compiler_observer_process"] = observation_process
                            report["stages"]["observe"] = 0 if observation_process["returncode"] == 0 \
                                and not observation_process["had_survivors"] and not observation_process["timed_out"] \
                                and observation_process.get("terminal_observed") is True \
                                and not observation_process["cancelled_after_producer_exit"] else 3
                    finally:
                        if observation_log is not None: observation_log.close()
                        process["had_survivors"] = owner.close()
                        process["tree_closed"] = owner.closed
                        process["returncode_after_join"] = owner.process.returncode
        process["log"] = identity(out / "main.log")
        revisions = set(re.findall(r"ANGLE[^\r\n]*git hash: ([0-9a-f]+)",
                                  (out / "main.log").read_text(encoding="utf-8", errors="replace")))
        require(revisions == {ANGLE}, "Producer log does not identify exactly the pinned ANGLE revision")
        report["observed_angle_revision"] = ANGLE
        require(process["completed_before_watchdog"] and not process["had_survivors"],
                "Separate diagnostic Main did not naturally finish with a clean process tree")
        require(observed and process["ready_pid_in_owned_job"], "No owned installed-world return observed before natural exit")
        report["producer_receipt"] = identity(ready_path)
        report["cache_after"] = cache_inventory(root)
        with windows.metadata_budget():
            current_runtime, current_custody = diagnostic_runtime(windows,
                native_candidate=args.native_candidate, published_runtime=published_runtime)
            require(current_runtime == report["runtime"] and current_custody == report["publication_custody"],
                    "Native or Rapier runtime changed during producer execution")
        require(source_identity(args.expected_source) == source, "Source changed during producer execution")
        report["status"] = "completed"
        write_json(receipt, report)
        report["stages"]["extract"] = extract(SimpleNamespace(expected_source=args.expected_source,
            producer_manifest=receipt, output=out / "extracted"))
        # No compiler work occurs while this diagnostic engine is alive.
        if report["stages"]["extract"] == 0 and report["stages"].get("observe") == 0:
            report["stages"]["build"] = build(SimpleNamespace(expected_source=args.expected_source, output=out / "build"))
            if report["stages"]["build"] == 0:
                report["stages"]["probe"] = probe(SimpleNamespace(expected_source=args.expected_source,
                    extraction=out / "extracted/extraction.json", build_receipt=out / "build/build.json",
                    compiler_observation=out / "compiler/compiler.json", driver_type=args.driver_type,
                    repetitions=args.repetitions, output=out / "api"))
        # Keep the producer lifecycle receipt immutable after extraction custody.
        write_json(out / "run.json", {"schema": "cybersand.angle-program-run.v1", "source": source,
            "producer_manifest": identity(receipt), "stages": report["stages"],
            "status": "observed" if report["stages"].get("probe") == 0 else "incomplete"})
        return 0 if report["stages"].get("probe") == 0 else 3
    except Exception as error:
        if report.get("status") == "completed":
            # Downstream attribution cannot rewrite a completed producer whose
            # immutable lifecycle hash has already been consumed by extraction.
            write_json(out / "run.json", {"schema": "cybersand.angle-program-run.v1",
                "producer_manifest": identity(receipt), "status": "failed", "error": repr(error),
                "stages": report["stages"]})
            return 1
        report.update(status="failed", error=repr(error))
        write_json(receipt, report)
        print(json.dumps({"status": "failed", "receipt": str(receipt), "error": repr(error)}))
        return 1


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_subparsers(dest="mode", required=True)
    extract_parser = modes.add_parser("extract")
    extract_parser.add_argument("--producer-manifest", type=Path, required=True)
    build_parser = modes.add_parser("build")
    observe_parser = modes.add_parser("observe")
    observe_parser.add_argument("--producer-receipt", type=Path, required=True)
    probe_parser = modes.add_parser("probe")
    probe_parser.add_argument("--extraction", type=Path, required=True)
    probe_parser.add_argument("--build-receipt", type=Path, required=True)
    probe_parser.add_argument("--compiler-observation", type=Path, required=True)
    probe_parser.add_argument("--driver-type", choices=("WARP", "HARDWARE"), required=True)
    probe_parser.add_argument("--repetitions", type=int, choices=(1, 2, 3), default=1)
    run_parser = modes.add_parser("run")
    run_parser.add_argument("--godot-archive", type=Path, required=True)
    runtime = run_parser.add_mutually_exclusive_group(required=True)
    runtime.add_argument("--native-candidate", type=Path)
    runtime.add_argument("--published-runtime", action="store_true",
                         help="Authenticate the committed native/backend publication without new application credit")
    run_parser.add_argument("--material-domain", choices=("on", "off"), required=True)
    run_parser.add_argument("--driver-type", choices=("WARP", "HARDWARE"), required=True)
    run_parser.add_argument("--repetitions", type=int, choices=(1, 2, 3), default=1)
    for sub in (extract_parser, build_parser, observe_parser, probe_parser, run_parser):
        sub.add_argument("--expected-source", required=True)
        sub.add_argument("--output", type=Path, required=True)
    args = parser.parse_args(argv)
    return {"extract": extract, "build": build, "observe": observe, "probe": probe, "run": run}[args.mode](args)


if __name__ == "__main__":
    raise SystemExit(main())
