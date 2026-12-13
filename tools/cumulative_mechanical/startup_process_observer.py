"""Bounded read-only observations alongside the unchanged cold-launch process.

Resource observations do not establish compiler causality or GPU performance.
The compiler query binds a sampled creation identity, an actual descendant of
our returned launcher PID, and the immutable package's exact engine file.
"""
from __future__ import annotations

import hashlib
import json
import os
from pathlib import Path
import re
import sys
import threading
import time

ROOT = Path(__file__).resolve().parents[2]
sys.path[:0] = [str(ROOT / "tools/ci"), str(ROOT / "tools/play")]
import strata_process_metrics as metrics
import palette_windows_compiler as compiler

MAX_LOG_TAIL = 128 * 1024
MAX_PHASES = 128
SAMPLER_JOIN_SECONDS = 2
COMPILER_JOIN_SECONDS = 45  # Existing helper: 30-second capture + 10-second cleanup.


def expected_engine(command: list[str]) -> dict | None:
    """Read the sealed identity already verified by the diagnostic caller."""
    launchers = [Path(arg) for arg in command if isinstance(arg, str) and arg.lower().endswith(".cmd")]
    if len(launchers) != 1:
        return None
    package = launchers[0].resolve().parent
    raw = (package / "physics-package.json").read_bytes()
    manifest = json.loads(raw)
    executable = package / "Godot_v4.7-stable_win64.exe"
    digest = manifest.get("engine", {}).get("runtime_sha256")
    if (not isinstance(digest, str) or not re.fullmatch(r"[0-9a-f]{64}", digest)
            or manifest.get("files_sha256", {}).get(executable.name) != digest):
        raise ValueError("Compiler observation engine differs from the sealed extraction")
    # Avoid rereading the large executable during startup and warming its cache.
    # The caller authenticates every immutable payload before and after launch.
    return {"path": str(executable), "sha256": digest,
            "source": manifest.get("source_commit"), "manifest_sha256": hashlib.sha256(raw).hexdigest(),
            "custody": "caller-verified sealed payload; executable is not reread by this sampler"}


def compiler_identity_matches(result: dict, row: dict, expected: dict) -> bool:
    process = result.get("process", {})
    return (result.get("status") == "observed"
            and result.get("requested_pid") == row["pid"]
            and process.get("created_100ns") == row["start_id"]
            and os.path.normcase(os.path.normpath(process.get("image_path", "")))
                == os.path.normcase(os.path.normpath(expected["path"])))


class StartupObserver:
    def __init__(self, command: list[str], log: Path, *, tree_factory=metrics.ProcessTree,
                 compiler_query=compiler.observe_loaded_compiler):
        self.command, self.log = command, log
        self.tree_factory, self.compiler_query = tree_factory, compiler_query
        self.stop = threading.Event()
        self.thread = self.compiler_thread = None
        self.resources = {"available": False, "reason": "process_not_started"}
        self.compiler_result = {"status": "unavailable", "reason": "no_authenticated_graphical_engine_observed"}
        self.compiler_started = False
        self.engine = None
        self.errors, self.phases, self.phase_keys = [], [], set()
        self.sampler_observer_seconds = 0.0
        self.finished = None

    def begin(self, pid: int, started: float) -> None:
        # Work runs on a separate thread; the original process wait does not
        # wait for any file hash or Windows query before starting its timeout.
        self.pid, self.started = pid, started
        self.thread = threading.Thread(target=self._sample, daemon=True,
                                       name="cumulative-startup-resources")
        self.thread.start()

    def _phases(self) -> None:
        try:
            with self.log.open("rb") as stream:
                size = stream.seek(0, 2)
                stream.seek(max(0, size - MAX_LOG_TAIL))
                raw = stream.read(MAX_LOG_TAIL)
            for line in raw.decode("utf-8", errors="replace").splitlines():
                if not line.startswith("WORKBENCH_LAUNCH_PROGRESS ") or line in self.phase_keys:
                    continue
                if len(self.phases) >= MAX_PHASES:
                    return
                try:
                    value = json.loads(line.split(" ", 1)[1])
                except ValueError:
                    continue
                if not isinstance(value, dict):
                    continue
                self.phase_keys.add(line)
                self.phases.append({"phase": value.get("phase"),
                    "engine_elapsed_msec": value.get("elapsed_msec"),
                    "observed_launch_seconds": time.monotonic() - self.started,
                    "observed_tree_cpu_seconds": self.resources.get("observed_cpu_seconds")})
        except OSError:
            pass

    def _compiler(self, row: dict) -> None:
        began = time.monotonic()
        try:
            result = self.compiler_query(row["pid"])
            bound = compiler_identity_matches(result, row, self.engine)
            self.compiler_result = {"observation": result, "engine_binding": self.engine,
                "sampled_identity": {"pid": row["pid"], "start_id": row["start_id"]},
                "identity_matches": bound,
                "status": "observed" if bound else "unavailable",
                "scope": "Loaded compiler file identity in this exact package-engine descendant; not proof that this DLL caused the elapsed startup interval"}
            if not bound:
                self.compiler_result["reason"] = "compiler_unavailable_or_process_identity_did_not_match"
        except Exception as error:
            self.compiler_result = {"status": "unavailable", "reason": type(error).__name__ + ": " + str(error)}
        finally:
            self.compiler_result["observer_wall_seconds"] = time.monotonic() - began

    def _sample(self) -> None:
        tree = None
        try:
            try:
                self.engine = expected_engine(self.command)
            except (OSError, ValueError, KeyError) as error:
                self.errors.append("engine_binding_unavailable:" + str(error))
            tree = self.tree_factory(self.pid, self.started)
            while not self.stop.is_set():
                began = time.monotonic()
                tree.sample()
                self.resources = tree.receipt()
                self._phases()
                if (not self.compiler_started and self.engine is not None and sys.platform == "win32"
                        and any(row["phase"] == "first_render_submission" for row in self.phases)):
                    current = self.resources.get("samples", [{}])[-1].get("processes", [])
                    engines = [row for row in current if row.get("image_name", "").casefold()
                               == Path(self.engine["path"]).name.casefold()]
                    if len(engines) == 1:
                        self.compiler_started = True
                        self.compiler_thread = threading.Thread(target=self._compiler,
                            args=(dict(engines[0]),), daemon=True, name="cumulative-startup-compiler")
                        self.compiler_thread.start()
                self.sampler_observer_seconds += time.monotonic() - began
                self.stop.wait(metrics.SAMPLE_SECONDS)
        except Exception as error:
            self.errors.append(type(error).__name__ + ": " + str(error))
        finally:
            if tree is not None:
                self.resources = tree.receipt()

    def finish(self) -> dict:
        if self.finished is not None:
            return self.finished
        began = time.monotonic()
        self.stop.set()
        if self.thread is not None:
            self.thread.join(SAMPLER_JOIN_SECONDS)
        if self.compiler_thread is not None:
            self.compiler_thread.join(COMPILER_JOIN_SECONDS)
        sampler_joined = self.thread is None or not self.thread.is_alive()
        compiler_joined = self.compiler_thread is None or not self.compiler_thread.is_alive()
        self.finished = {"schema": "cybersand.cumulative-admission.startup-process-observation.v1",
            "resources": self.resources, "compiler": self.compiler_result,
            "sampler_joined": sampler_joined, "compiler_observer_joined": compiler_joined,
            "phase_observations": self.phases, "phase_sampling_resolution_seconds": metrics.SAMPLE_SECONDS,
            "sampler_observer_wall_seconds": self.sampler_observer_seconds,
            "errors": self.errors, "finalization_seconds": time.monotonic() - began,
            "engine_process_contract_changed": False,
            "scope": "Diagnostic sampled CPU/RSS and loaded compiler identity only; no storage/allocation/GPU measurement, no physical-owner acceptance"}
        if not sampler_joined or not compiler_joined:
            self.finished["status"] = "incomplete_observer_retirement"
            if not sampler_joined:
                self.finished["resources"] = {"available": False, "reason": "sampler_did_not_retire"}
                self.finished["phase_observations"] = []
            if not compiler_joined:
                self.finished["compiler"] = {"status": "unavailable", "reason": "compiler_observer_did_not_retire"}
        else:
            self.finished["status"] = "observed" if self.resources.get("available") else "unavailable"
        return self.finished


def execute(qualify, label, command, out, timeout, marker=None, cwd=None):
    observer = StartupObserver(command, out / (label + ".log"))
    try:
        return qualify.execute(label, command, out, timeout, marker, cwd=cwd,
                               process_started=observer.begin)
    finally:
        report = observer.finish()
        report.update(process_label=label, observer_source=os.environ.get("GITHUB_SHA"),
                      original_process_timeout_seconds=timeout)
        for key, filename in (("process_log_sha256", label + ".log"),
                              ("process_receipt_sha256", label + ".process.json")):
            original = out / filename
            report[key] = hashlib.sha256(original.read_bytes()).hexdigest() if original.is_file() else None
        path = out / (label + ".resources.json")
        path.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n", encoding="utf-8")
