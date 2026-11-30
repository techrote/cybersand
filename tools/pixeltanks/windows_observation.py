"""Observe the launched Windows engine and descendants, without acceptance decisions.

Godot's console executable is a small parent that launches the actual engine.
Source3's direct-parent measurements therefore did not measure the workload.
Toolhelp ancestry and per-process creation times bind this bounded observer.
Peak RSS is the maximum SAMPLED aggregate working set, not a sum of process
high-water marks or unique physical memory. Shared pages may be counted twice.
Short-lived children and the final unsampled interval can be missed.

Win32 definitions:
https://learn.microsoft.com/en-us/windows/win32/api/tlhelp32/ns-tlhelp32-processentry32w
https://learn.microsoft.com/en-us/windows/win32/api/psapi/ns-psapi-process_memory_counters
"""
from __future__ import annotations
import ctypes
from ctypes import wintypes
import os

class MemoryCounters(ctypes.Structure):
    _fields_ = [("cb", wintypes.DWORD), ("page_faults", wintypes.DWORD),
                ("peak_working_set", ctypes.c_size_t), ("working_set", ctypes.c_size_t),
                ("peak_paged_pool", ctypes.c_size_t), ("paged_pool", ctypes.c_size_t),
                ("peak_nonpaged_pool", ctypes.c_size_t), ("nonpaged_pool", ctypes.c_size_t),
                ("pagefile", ctypes.c_size_t), ("peak_pagefile", ctypes.c_size_t)]

class ProcessEntry(ctypes.Structure):
    _fields_ = [("dwSize", wintypes.DWORD), ("cntUsage", wintypes.DWORD),
                ("pid", wintypes.DWORD), ("heap", ctypes.c_size_t),
                ("module", wintypes.DWORD), ("threads", wintypes.DWORD),
                ("parent", wintypes.DWORD), ("priority", wintypes.LONG),
                ("flags", wintypes.DWORD), ("name", wintypes.WCHAR * 260)]

_session: dict = {}
_api_cache = None

def _api():
    global _api_cache
    if _api_cache is not None:
        return _api_cache
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    psapi = ctypes.WinDLL("psapi", use_last_error=True)
    kernel.OpenProcess.argtypes = (wintypes.DWORD, wintypes.BOOL, wintypes.DWORD)
    kernel.OpenProcess.restype = wintypes.HANDLE
    kernel.CloseHandle.argtypes = (wintypes.HANDLE,)
    kernel.CloseHandle.restype = wintypes.BOOL
    kernel.GetProcessTimes.argtypes = (wintypes.HANDLE, *([ctypes.POINTER(wintypes.FILETIME)] * 4))
    kernel.GetProcessTimes.restype = wintypes.BOOL
    kernel.CreateToolhelp32Snapshot.argtypes = (wintypes.DWORD, wintypes.DWORD)
    kernel.CreateToolhelp32Snapshot.restype = wintypes.HANDLE
    for name in ("Process32FirstW", "Process32NextW"):
        function = getattr(kernel, name)
        function.argtypes = (wintypes.HANDLE, ctypes.POINTER(ProcessEntry))
        function.restype = wintypes.BOOL
    psapi.GetProcessMemoryInfo.argtypes = (wintypes.HANDLE, ctypes.POINTER(MemoryCounters), wintypes.DWORD)
    psapi.GetProcessMemoryInfo.restype = wintypes.BOOL
    _api_cache = kernel, psapi
    return _api_cache

def _ticks(value: wintypes.FILETIME) -> int:
    return (value.dwHighDateTime << 32) | value.dwLowDateTime

def _one(pid: int) -> dict | None:
    kernel, psapi = _api()
    handle = kernel.OpenProcess(0x0410, False, pid)
    if not handle:
        return None
    try:
        creation, exit_time, system, user = (wintypes.FILETIME() for _ in range(4))
        if not kernel.GetProcessTimes(handle, ctypes.byref(creation), ctypes.byref(exit_time),
                                      ctypes.byref(system), ctypes.byref(user)):
            return None
        memory = MemoryCounters()
        memory.cb = ctypes.sizeof(memory)
        if not psapi.GetProcessMemoryInfo(handle, ctypes.byref(memory), memory.cb):
            return None
        return {"pid": pid, "created": _ticks(creation),
                "cpu_seconds": (_ticks(system) + _ticks(user)) / 10_000_000.0,
                "peak_working_set_bytes": int(memory.peak_working_set),
                "working_set_bytes": int(memory.working_set),
                "peak_commit_bytes": int(memory.peak_pagefile)}
    finally:
        kernel.CloseHandle(handle)

def _tree(pid: int) -> dict[int, str]:
    kernel, _ = _api()
    snapshot = kernel.CreateToolhelp32Snapshot(0x00000002, 0)
    if snapshot == ctypes.c_void_p(-1).value or not snapshot:
        return {pid: "unresolved-root"}
    entries = {}
    try:
        entry = ProcessEntry()
        entry.dwSize = ctypes.sizeof(entry)
        valid = kernel.Process32FirstW(snapshot, ctypes.byref(entry))
        while valid:
            entries[int(entry.pid)] = (int(entry.parent), str(entry.name))
            valid = kernel.Process32NextW(snapshot, ctypes.byref(entry))
    finally:
        kernel.CloseHandle(snapshot)
    selected = {pid: entries.get(pid, (0, "unresolved-root"))[1]}
    for _ in range(16):
        additions = {child: name for child, (parent, name) in entries.items()
                     if parent in selected and child not in selected}
        if not additions:
            break
        for child, name in additions.items():
            if len(selected) >= 64:
                break
            selected[child] = name
    return selected

def observe_process(pid: int) -> dict:
    global _session
    if os.name != "nt":
        return {"available": False, "scope": "sampled_descendant_processes",
                "reason": "Windows observer on another platform"}
    root = _one(pid)
    if _session.get("pid") != pid or (root and _session.get("created") != root["created"]):
        _session = {"pid": pid, "created": root["created"] if root else 0,
                    "processes": {}, "peak_sampled_working_set": 0, "samples": 0}
    live = []
    for child, name in _tree(pid).items():
        row = root if child == pid else _one(child)
        if row is None or row["created"] < _session["created"]:
            continue
        row["name"] = name
        key = (child, row["created"])
        if key not in _session["processes"] and len(_session["processes"]) >= 256:
            continue
        old = _session["processes"].get(key, {})
        for field in ("cpu_seconds", "peak_working_set_bytes", "peak_commit_bytes"):
            row[field] = max(row[field], old.get(field, 0))
        _session["processes"][key] = row
        live.append(row)
    _session["samples"] += 1
    current = sum(row["working_set_bytes"] for row in live)
    _session["peak_sampled_working_set"] = max(_session["peak_sampled_working_set"], current)
    observed = list(_session["processes"].values())
    return {"available": bool(observed), "scope": "sampled_descendant_processes",
            "method": "Toolhelp ancestry + creation-time identity; GetProcessMemoryInfo/GetProcessTimes",
            "peak_rss_bytes": _session["peak_sampled_working_set"],
            "working_set_bytes": current,
            "cpu_seconds": sum(row["cpu_seconds"] for row in observed),
            "samples": _session["samples"], "process_count": len(observed),
            "process_history_cap": 256,
            "engine_child_observed": any("godot" in row["name"].lower()
                and "console" not in row["name"].lower() and row["pid"] != pid for row in observed),
            "processes": observed,
            "limits": "peak sampled aggregate; shared pages may count twice; short children/final interval may be missed"}

def self_test() -> dict:
    import json
    import subprocess
    import sys
    import time
    if os.name != "nt":
        raise RuntimeError("Windows observer witness requires Windows")
    child_code = (
        "import time\n"
        "payload=bytearray(32*1024*1024)\n"
        "print('ready',flush=True)\n"
        "until=time.monotonic()+2.0\n"
        "while time.monotonic()<until: payload[0]=(payload[0]+1)%255\n"
        "time.sleep(1.0)\n"
    )
    child = subprocess.Popen([sys.executable, "-u", "-c", child_code],
                             stdout=subprocess.PIPE, text=True)
    try:
        if child.stdout.readline().strip() != "ready":
            raise RuntimeError("Observer child did not initialize")
        samples = []
        for _ in range(12):
            samples.append(observe_process(os.getpid()))
            time.sleep(0.05)
        report = samples[-1]
        row = next((entry for entry in report["processes"] if entry["pid"] == child.pid), None)
        if row is None or row["peak_working_set_bytes"] < 24*1024*1024 or row["cpu_seconds"] < 0.1:
            raise RuntimeError("Actual allocated and CPU-active child was not observed")
        return {"status": "passed", "checks": 3, "child": row,
                "scope": report["scope"], "peak_sampled_working_set": report["peak_rss_bytes"]}
    finally:
        child.terminate()
        child.wait(timeout=10)
        if child.stdout: child.stdout.close()

if __name__ == "__main__":
    import json
    import sys
    print(json.dumps(self_test() if "--self-test" in sys.argv else observe_process(os.getpid()),
                     sort_keys=True))
