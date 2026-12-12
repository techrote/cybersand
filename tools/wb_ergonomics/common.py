"""Source and runtime custody for the presentation-only Workbench mission."""
from __future__ import annotations

import ctypes
import hashlib
import importlib.util
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import threading
import time

ROOT = Path(__file__).resolve().parents[2]
MISSION = "WB-ERGONOMICS-NETGRAPH-002"
BASE = "2e8d81dd9510657e537e52a6e9e493e9576bf89c"
BRANCH = "feat/wb-ergonomics-netgraph-001"
VERSION = "4.7.stable.official.5b4e0cb0f"
NATIVE = {
    "linux": "godot/addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so",
    "windows": "godot/addons/cybersand_native/bin/cybersand_native.windows.x86_64.dll",
}
RAPIER = {
    "linux": "godot/addons/godot-rapier2d/bin/libgodot_rapier.linux.x86_64-unknown-linux-gnu.so",
    "windows": "godot/addons/godot-rapier2d/bin/libgodot_rapier.windows.x86_64-pc-windows-msvc.dll",
}
NATIVE_MANIFEST = {p: "godot/addons/cybersand_native/runtime-provenance" +
                   (".linux" if p == "linux" else "") + ".json" for p in NATIVE}
LFS = re.compile(rb"version https://git-lfs.github.com/spec/v1\noid sha256:([0-9a-f]{64})\nsize ([0-9]+)\n")


def need(ok, message):
    if not ok:
        raise ValueError(message)


def digest(path):
    with Path(path).open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def write_json(path, value):
    path = Path(path)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, sort_keys=True, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def git(source, *arguments):
    return subprocess.check_output(["git", "-C", str(source), *arguments], timeout=300)


def platform():
    need(sys.platform in ("linux", "win32"), "This qualification supports Linux and Windows")
    return "windows" if os.name == "nt" else "linux"


def installed_identity():
    # Explicit opt-in only; a source checkout never falls back from Git.
    sys.path.insert(0, str(ROOT / "tools"))
    from wb_production import package_identity
    return package_identity


def identity(source=ROOT, *, installed=False):
    if installed:
        return installed_identity().source_identity(source)
    return {"source_commit": git(source, "rev-parse", "HEAD").decode().strip(),
            "source_tree": git(source, "rev-parse", "HEAD^{tree}").decode().strip()}


def runtime(source=ROOT, target=None, *, installed=False):
    """Retain original manifests; scripts do not mint a new native build claim."""
    target = target or platform()
    if installed:
        return installed_identity().runtime(source, target)
    manifests = [NATIVE_MANIFEST[target], "godot/addons/godot-rapier2d/runtime-provenance." + target + ".json"]
    records = {}
    for name in manifests:
        manifest = json.loads((source / name).read_bytes())
        for relative, expected in manifest["source_inputs"].items():
            actual = hashlib.sha256((source / relative).read_bytes().replace(b"\r\n", b"\n")).hexdigest()
            need(actual == expected, "Retained runtime input changed: " + relative)
        payload = source / manifest["artifact"]
        need(digest(payload) == manifest["sha256"] and payload.stat().st_size == manifest["size"],
             "Runtime is not the retained materialized binary: " + manifest["artifact"])
        pointer = LFS.fullmatch(git(source, "show", "HEAD:" + manifest["artifact"]))
        need(pointer and pointer[1].decode() == manifest["sha256"] and int(pointer[2]) == manifest["size"],
             "Runtime no longer matches its committed LFS identity")
        records[name] = {"manifest_sha256": digest(source / name), "artifact": manifest["artifact"],
                         "sha256": manifest["sha256"], "bytes": manifest["size"],
                         "build_commit": manifest.get("build_commit", manifest.get("source_commit")),
                         "unchanged_source_inputs": len(manifest["source_inputs"])}
    return records


def environment(source, profile, *, source_identity=None, base_environment=None):
    # Reuse the accepted-main stock/safe selectors. No experimental publication
    # policy is introduced and no inherited Claude/other experiment is adopted.
    spec = importlib.util.spec_from_file_location("wb_accepted_pubpres_environment", ROOT / "tools/pubpres_mainline/common.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    result = module.selected_environment(os.environ if base_environment is None else base_environment)
    for name in list(result):
        if name.startswith("CYBERSAND_WB_"):
            result.pop(name)
    result.update(PYTHONUTF8="1", PYTHONDONTWRITEBYTECODE="1", GODOT_SILENCE_ROOT_WARNING="1",
                  CYBERSAND_SOURCE_REVISION=(source_identity or identity(source))["source_commit"],
                  CYBERSAND_PLAYABILITY_OWNER_RECORDING="0", XDG_DATA_HOME=str(profile / "data"),
                  XDG_CONFIG_HOME=str(profile / "config"), XDG_CACHE_HOME=str(profile / "cache"),
                  APPDATA=str(profile / "roaming"), LOCALAPPDATA=str(profile / "local"))
    for name in ("data", "config", "cache", "roaming", "local"):
        (profile / name).mkdir(parents=True, exist_ok=True)
    return result


def engine_flags(engine, source, *, graphical=True):
    result = [str(engine), "--path", str(source / "godot"), "--render-thread", "safe", "--audio-driver", "Dummy"]
    if graphical:
        result += ["--rendering-method", "gl_compatibility", "--rendering-driver",
                   "opengl3_angle" if os.name == "nt" else "opengl3", "--max-fps", "60"]
    else:
        result += ["--headless"]
    return result


class MemorySampler:
    """External, bounded 2 Hz process RSS/working-set witness, identical in both arms."""
    def __init__(self, pid):
        self.pid = pid
        self.samples = []
        self.stop = threading.Event()
        self.thread = threading.Thread(target=self._run, daemon=True)
        self.thread.start()

    def _read(self):
        if os.name != "nt":
            for line in Path(f"/proc/{self.pid}/status").read_text().splitlines():
                if line.startswith("VmRSS:"):
                    return int(line.split()[1]) * 1024
            return None
        from ctypes import wintypes
        class Counters(ctypes.Structure):
            _fields_ = [("cb", wintypes.DWORD), ("PageFaultCount", wintypes.DWORD)] + [
                (name, ctypes.c_size_t) for name in ("PeakWorkingSetSize", "WorkingSetSize", "QuotaPeakPagedPoolUsage",
                    "QuotaPagedPoolUsage", "QuotaPeakNonPagedPoolUsage", "QuotaNonPagedPoolUsage", "PagefileUsage", "PeakPagefileUsage", "PrivateUsage")]
        kernel = ctypes.WinDLL("kernel32", use_last_error=True)
        psapi = ctypes.WinDLL("psapi", use_last_error=True)
        kernel.OpenProcess.argtypes = [wintypes.DWORD, wintypes.BOOL, wintypes.DWORD]
        kernel.OpenProcess.restype = wintypes.HANDLE
        kernel.CloseHandle.argtypes = [wintypes.HANDLE]
        psapi.GetProcessMemoryInfo.argtypes = [wintypes.HANDLE, ctypes.POINTER(Counters), wintypes.DWORD]
        handle = kernel.OpenProcess(0x1000 | 0x0010, False, self.pid)
        if not handle:
            return None
        try:
            data = Counters()
            data.cb = ctypes.sizeof(data)
            return int(data.WorkingSetSize) if psapi.GetProcessMemoryInfo(handle, ctypes.byref(data), data.cb) else None
        finally:
            kernel.CloseHandle(handle)

    def _run(self):
        while not self.stop.is_set() and len(self.samples) < 4096:
            try:
                value = self._read()
                if value is not None:
                    self.samples.append({"monotonic_seconds": time.monotonic(), "unix_seconds": time.time(), "rss_bytes": value})
            except (OSError, ValueError):
                pass
            self.stop.wait(0.5)

    def finish(self):
        self.stop.set()
        self.thread.join(3)
        return {"scope": "external process resident/working-set bytes; includes engine, native and graphics allocations; not native heap",
                "interval_seconds": 0.5, "samples": self.samples,
                "max_bytes": max((row["rss_bytes"] for row in self.samples), default=None)}


def execute(argv, output, env, timeout=900, cwd=ROOT):
    output = Path(output)
    output.parent.mkdir(parents=True, exist_ok=True)
    started = time.monotonic()
    with output.open("wb") as log:
        process = subprocess.Popen([str(a) for a in argv], cwd=cwd, env=env, stdout=log, stderr=subprocess.STDOUT)
        sampler = MemorySampler(process.pid)
        timed_out = False
        try:
            code = process.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            timed_out = True
            if os.name == "nt":
                subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"], capture_output=True, timeout=20, check=False)
            else:
                process.kill()
            code = process.wait(20)
        memory = sampler.finish()
    return {"argv": [str(a) for a in argv], "pid": process.pid, "exit_code": code, "timed_out": timed_out,
            "seconds": time.monotonic() - started, "log_sha256": digest(output), "memory": memory}
