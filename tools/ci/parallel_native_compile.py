#!/usr/bin/env python3
"""Compile an unchanged native extension command with at most two C++ drivers.

Only the explicit, non-LTO source block is split. Each translation unit retains
the original compiler flags, and the final link retains source/object order,
archive order and link flags. Objects live in a fresh temporary directory and
are never reused. The caller still owns final runtime publication/verification.
"""
from __future__ import annotations

import argparse
import ctypes
import hashlib
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import tempfile
import time

import run_timed_command as command_owner


def digest(path: Path) -> str:
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def plan(command: list[str], directory: Path) -> dict:
    """Refuse ambiguous driver modes rather than silently changing semantics."""
    if len(command) < 5 or command[-2] != "-o" or command.count("-o") != 1:
        raise ValueError("Expected one final '-o OUTPUT' pair")
    indices = [index for index, value in enumerate(command)
               if index and not value.startswith("-") and value.endswith(".cpp")]
    if not indices or indices != list(range(indices[0], indices[-1] + 1)):
        raise ValueError("Expected one contiguous nonempty C++ source block")
    sources = command[indices[0]:indices[-1] + 1]
    if len(set(Path(source).resolve() for source in sources)) != len(sources):
        raise ValueError("Duplicate translation unit")
    if any(not Path(source).is_file() for source in sources):
        raise ValueError("A required translation unit is missing")
    prefix = command[:indices[0]]
    tail = command[indices[-1] + 1:]
    # Match the explicit pinned-builder contract. New flags need review; in
    # particular LTO, response files, language overrides and shared auxiliary
    # outputs cannot silently enter a split build.
    supported_flags = {"-std=c++20", "-O3", "-DNDEBUG", "-DWINDOWS_ENABLED", "-fPIC", "-shared",
                       "-pthread", "-fno-math-errno", "-Wno-c++11-narrowing"}
    if any(value not in supported_flags and not value.startswith(("-I", "-ffile-prefix-map="))
           for value in prefix[1:]):
        raise ValueError("Unsupported compiler flag for the pinned split-build contract")
    supported_link_flags = {"-Wl,--build-id=sha1", "-Wl,--no-undefined", "-static", "-static-libgcc", "-static-libstdc++"}
    if any(value not in supported_link_flags and not value.endswith(".a") for value in tail[:-2]):
        raise ValueError("Unsupported archive/link suffix for the pinned split-build contract")
    if any(value.endswith(".a") and not Path(value).is_file() for value in tail[:-2]):
        raise ValueError("A required static archive is missing")
    objects = [directory / f"{index:03d}-{Path(source).stem}.o"
               for index, source in enumerate(sources)]
    return {
        "original_command": command,
        "sources": sources,
        "source_sha256": {source: digest(Path(source)) for source in sources},
        "archives_sha256": {value: digest(Path(value)) for value in tail[:-2] if value.endswith(".a")},
        "compiles": [[*prefix, "-c", source, "-o", str(obj)] for source, obj in zip(sources, objects)],
        "link": [*prefix, *map(str, objects), *tail],
        "output": command[-1],
    }


class CompilationOwner:
    """One subreaper owns the entire bounded pool, including detached children.

    Reuse the native watchdog's namespace check and creation-identity tracking.
    Per-driver subreapers in this process would conflate simultaneous siblings.
    """
    def __init__(self):
        if not sys.platform.startswith("linux"):
            raise RuntimeError("Pinned native extension compilation requires a Linux process owner")
        table = command_owner.process_table()
        if any(row["parent"] == os.getpid() for row in table.values()):
            raise RuntimeError("Native compile owner must start without preexisting child processes")
        self.identities = {}
        self.terminated = {}
        self.previous_subreaper = ctypes.c_int(0)
        self.libc = ctypes.CDLL(None, use_errno=True)
        if (self.libc.prctl(37, ctypes.byref(self.previous_subreaper), 0, 0, 0)
                or self.libc.prctl(36, 1, 0, 0, 0)):
            raise OSError(ctypes.get_errno(), "Cannot establish compiler child-subreaper ownership")

    def observe(self) -> dict:
        return command_owner.observe_descendants(os.getpid(), self.identities)

    def unexpected(self, active_pids: set[int]) -> dict:
        live = self.observe()
        allowed = active_pids & live.keys()
        while True:
            additions = {pid for pid, row in live.items()
                         if row["parent"] in allowed or row["group"] in active_pids}
            if additions.issubset(allowed):
                break
            allowed |= additions
        return {pid: row for pid, row in live.items() if pid not in allowed}

    def retire(self, processes: list[subprocess.Popen]) -> None:
        deadline = time.monotonic() + command_owner.execution_policy.watchdog_seconds("terminate_grace_seconds")
        driver_pids = {process.pid for process in processes}
        while True:
            live = self.observe()
            self.terminated.update(live)
            for pid, row in live.items():
                try:
                    if command_owner.process_table().get(pid, {}).get("start") == row["start"]:
                        os.kill(pid, signal.SIGKILL)
                except ProcessLookupError:
                    pass
            for process in processes:
                process.poll()
            for pid in self.identities.keys() - driver_pids:
                try:
                    os.waitpid(pid, os.WNOHANG)
                except (ChildProcessError, ProcessLookupError):
                    pass
            if not self.observe() and all(process.poll() is not None for process in processes):
                return
            if time.monotonic() >= deadline:
                raise RuntimeError("Compiler descendants did not retire within the shared cleanup allowance")
            time.sleep(.01)

    def close(self):
        self.libc.prctl(36, self.previous_subreaper.value, 0, 0, 0)


def execute(build: dict, jobs: int, evidence: Path) -> tuple[int, dict]:
    if jobs not in (1, 2, 4):
        raise ValueError("Native compilation supports the reviewed one, two or four driver bounds only")
    started = time.monotonic()
    records = []
    active = {}
    next_index = 0
    first_failure = None
    interrupted = None
    peak = 0
    surviving = {}
    cleanup_error = None
    previous_handlers = {}
    owner = CompilationOwner()

    def on_signal(number, _frame):
        nonlocal interrupted
        interrupted = number

    def record(index, process, stream, began, command, path, cancelled=False):
        stream.close()
        records.append({"phase": "compile" if index >= 0 else "link", "index": index,
                        "command": command, "returncode": process.returncode,
                        "elapsed_seconds": time.monotonic() - began,
                        "cancelled": cancelled,
                        "log": path.name, "log_sha256": digest(path)})
        print("Native " + (f"compile {index + 1}/{len(build['compiles'])}" if index >= 0 else "link")
              + f": exit {process.returncode}", flush=True)
        with path.open("rb") as content:
            for chunk in iter(lambda: content.read(65536), b""):
                sys.stdout.buffer.write(chunk)
        sys.stdout.flush()

    def launch(index, command, name):
        path = evidence / name
        stream = path.open("wb")
        began = time.monotonic()
        try:
            process = subprocess.Popen(command, stdout=stream, stderr=subprocess.STDOUT,
                                       start_new_session=True)
        except BaseException:
            stream.close()
            raise
        return process, stream, began, command, path

    try:
        for number in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
            previous_handlers[number] = signal.signal(number, on_signal)
        while next_index < len(build["compiles"]) or active:
            while (next_index < len(build["compiles"]) and len(active) < jobs
                   and first_failure is None and interrupted is None):
                active[next_index] = launch(next_index, build["compiles"][next_index],
                                            f"compile-{next_index:03d}.log")
                next_index += 1
                peak = max(peak, len(active))
            completed = [(index, row) for index, row in active.items() if row[0].poll() is not None]
            surviving = owner.unexpected({row[0].pid for row in active.values() if row[0].returncode is None})
            if surviving:
                first_failure = next((row[0].returncode for _, row in completed if row[0].returncode), 1)
                break
            for index, row in completed:
                process = row[0]
                record(index, *row)
                del active[index]
                if process.returncode and first_failure is None:
                    first_failure = process.returncode
                elif not process.returncode:
                    output = Path(row[3][-1])
                    if not output.is_file() or output.stat().st_size == 0:
                        raise ValueError("Successful compiler did not produce a nonempty object")
            if first_failure is not None or interrupted is not None:
                break
            if active:
                time.sleep(0.05)
        if first_failure is None and interrupted is None:
            if build["source_sha256"] != {source: digest(Path(source)) for source in build["sources"]}:
                raise ValueError("Translation unit changed during compilation")
            if build["archives_sha256"] != {archive: digest(Path(archive)) for archive in build["archives_sha256"]}:
                raise ValueError("Static archive changed during compilation")
            active[-1] = launch(-1, build["link"], "link.log")
            while active[-1][0].poll() is None and interrupted is None:
                owner.observe()
                time.sleep(0.05)
            if interrupted is None:
                surviving = owner.unexpected(set())
                if surviving:
                    first_failure = active[-1][0].returncode or 1
                else:
                    row = active.pop(-1)
                    record(-1, *row)
                    first_failure = row[0].returncode or None
    finally:
        try:
            owner.retire([row[0] for row in active.values()])
            for index, row in active.items():
                record(index, *row, cancelled=True)
        except (OSError, RuntimeError) as error:
            cleanup_error = str(error)
        finally:
            owner.close()
            for number, previous in previous_handlers.items():
                signal.signal(number, previous)
    result = first_failure if first_failure is not None else (128 + interrupted if interrupted else 0)
    if cleanup_error and result == 0:
        result = 1
    if result < 0:
        result = 128 - result
    output = Path(build["output"])
    if result == 0 and (not output.is_file() or output.stat().st_size == 0):
        raise ValueError("Successful linker did not produce a nonempty runtime")
    status = "cleanup_failed" if cleanup_error else ("teardown_failed" if surviving else ("passed" if result == 0 else "failed"))
    receipt = {"schema": "cybersand-native-compile-v1", "status": status,
               "returncode": result, "signal": interrupted, "jobs": jobs, "peak_compiler_processes": peak,
               "elapsed_seconds": time.monotonic() - started,
               "original_command": build["original_command"],
               "source_sha256": build["source_sha256"], "archives_sha256": build["archives_sha256"],
               "records": sorted(records, key=lambda row: (row["phase"] == "link", row["index"])),
               "surviving_descendants": command_owner.recorded_processes(surviving),
               "terminated_descendants": command_owner.recorded_processes(owner.terminated),
               "cleanup_error": cleanup_error,
               "complete": result == 0 and len(records) == len(build["compiles"]) + 1,
               "output_sha256": digest(output) if result == 0 and output.is_file() else None,
               "run_id": os.environ.get("GITHUB_RUN_ID"), "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
               "source_commit": os.environ.get("GITHUB_SHA"),
               "scope": "Fresh compilation only; no cached objects or test outcomes; caller verifies and publishes runtime"}
    return result, receipt


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--jobs", type=int, choices=(1, 2, 4), required=True)
    parser.add_argument("--evidence-dir", type=Path)
    parser.add_argument("command", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    command = args.command[1:] if args.command[:1] == ["--"] else args.command
    with tempfile.TemporaryDirectory(prefix="cybersand-native-compile-") as temporary:
        directory = Path(temporary)
        evidence = args.evidence_dir or directory / "evidence"
        try:
            build = plan(command, directory)
            evidence.mkdir(parents=True, exist_ok=False)
            (evidence / "compilation.json").write_text(json.dumps({
                "schema": "cybersand-native-compile-v1", "status": "incomplete", "complete": False,
                "original_command": command, "source_sha256": build["source_sha256"],
                "archives_sha256": build["archives_sha256"],
                "run_id": os.environ.get("GITHUB_RUN_ID"), "run_attempt": os.environ.get("GITHUB_RUN_ATTEMPT"),
                "source_commit": os.environ.get("GITHUB_SHA")}, indent=2) + "\n", encoding="utf-8")
            result, receipt = execute(build, args.jobs, evidence)
        except (ValueError, OSError, RuntimeError, subprocess.SubprocessError) as error:
            print("Native compile refused: " + str(error), file=sys.stderr)
            return 1
        (evidence / "compilation.json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
        return result


if __name__ == "__main__":
    raise SystemExit(main())
