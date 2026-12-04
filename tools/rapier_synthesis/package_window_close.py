"""Bounded actual Windows owner entry-point launch and child-scoped WM_CLOSE."""
import ctypes
import json
import os
from pathlib import Path
import re
import subprocess
import time
import qualify

UNSUPPORTED = (r"does not support.{0,120}opengl|unable to create.{0,120}opengl|"
               r"failed to (?:create|initialize).{0,120}opengl|"
               r"could not (?:create|initialize).{0,120}opengl")


def unsupported_renderer(text):
    return bool(re.search(UNSUPPORTED, text, re.IGNORECASE))


def close_godot_windows(parent_pid, gui_name):
    """Post WM_CLOSE only to visible Godot windows in this live CMD's descendants."""
    if os.name != "nt":
        raise RuntimeError("Window close qualification requires Windows")
    from ctypes import wintypes
    class ProcessEntry(ctypes.Structure):
        _fields_ = [("dwSize", wintypes.DWORD), ("cntUsage", wintypes.DWORD),
                    ("th32ProcessID", wintypes.DWORD), ("th32DefaultHeapID", ctypes.c_size_t),
                    ("th32ModuleID", wintypes.DWORD), ("cntThreads", wintypes.DWORD),
                    ("th32ParentProcessID", wintypes.DWORD), ("pcPriClassBase", wintypes.LONG),
                    ("dwFlags", wintypes.DWORD), ("szExeFile", wintypes.WCHAR * 260)]
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    kernel.CreateToolhelp32Snapshot.argtypes = [wintypes.DWORD, wintypes.DWORD]
    kernel.CreateToolhelp32Snapshot.restype = wintypes.HANDLE
    kernel.Process32FirstW.argtypes = [wintypes.HANDLE, ctypes.POINTER(ProcessEntry)]
    kernel.Process32FirstW.restype = wintypes.BOOL
    kernel.Process32NextW.argtypes = [wintypes.HANDLE, ctypes.POINTER(ProcessEntry)]
    kernel.Process32NextW.restype = wintypes.BOOL
    kernel.CloseHandle.argtypes = [wintypes.HANDLE]
    kernel.CloseHandle.restype = wintypes.BOOL
    snapshot = kernel.CreateToolhelp32Snapshot(2, 0)
    if snapshot == ctypes.c_void_p(-1).value:
        raise ctypes.WinError(ctypes.get_last_error())
    processes = {}
    try:
        entry = ProcessEntry()
        entry.dwSize = ctypes.sizeof(entry)
        available = kernel.Process32FirstW(snapshot, ctypes.byref(entry))
        while available:
            processes[int(entry.th32ProcessID)] = (int(entry.th32ParentProcessID), str(entry.szExeFile))
            available = kernel.Process32NextW(snapshot, ctypes.byref(entry))
    finally:
        kernel.CloseHandle(snapshot)
    descendants = {int(parent_pid)}
    while True:
        expanded = descendants | {pid for pid, (parent, _) in processes.items() if parent in descendants}
        if expanded == descendants:
            break
        descendants = expanded
    engines = {pid for pid in descendants if pid in processes and processes[pid][1].lower() == gui_name.lower()}
    user = ctypes.WinDLL("user32", use_last_error=True)
    callback_type = ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
    user.EnumWindows.argtypes = [callback_type, wintypes.LPARAM]
    user.EnumWindows.restype = wintypes.BOOL
    user.GetWindowThreadProcessId.argtypes = [wintypes.HWND, ctypes.POINTER(wintypes.DWORD)]
    user.GetWindowThreadProcessId.restype = wintypes.DWORD
    user.IsWindowVisible.argtypes = [wintypes.HWND]
    user.IsWindowVisible.restype = wintypes.BOOL
    user.PostMessageW.argtypes = [wintypes.HWND, wintypes.UINT, wintypes.WPARAM, wintypes.LPARAM]
    user.PostMessageW.restype = wintypes.BOOL
    posted = []
    @callback_type
    def visit(window, _parameter):
        pid = wintypes.DWORD()
        user.GetWindowThreadProcessId(window, ctypes.byref(pid))
        if pid.value in engines and user.IsWindowVisible(window):
            if user.PostMessageW(window, 0x0010, 0, 0):
                posted.append({"pid": int(pid.value), "window": int(window), "message": "WM_CLOSE"})
        return True
    user.EnumWindows(visit, 0)
    return posted


def run(root, cwd, gui_name, scene, evidence, timeout=90, *,
        launcher='Open Physics Workshop.cmd', ready_marker='RAPIER_SYNTHESIS_WORKSHOP_READY',
        label='fresh-zip-default-owner', environment=None, required_ready=None):
    """Run the unmodified no-argument CMD, observe READY, then close its GUI."""
    command = [os.environ.get("COMSPEC", "cmd.exe"), "/d", "/c", str(root / launcher)]
    log = evidence / (label + '.log')
    receipt = evidence / (label + '.process.json')
    record = {"command": command, "cwd": str(cwd), "timeout_seconds": timeout, "wm_close": [],
              "timed_out": False, "joined": False,
              "owner_physical_acceptance": False, "ok": False, "mode": "actual no-argument owner CMD"}
    started = time.monotonic()
    deadline = started + timeout
    with log.open("wb") as output:
        process = subprocess.Popen(command, cwd=cwd, stdout=output, stderr=subprocess.STDOUT, env=environment,
                                   stdin=subprocess.DEVNULL, creationflags=subprocess.CREATE_NEW_PROCESS_GROUP)
        record["pid"] = process.pid
        try:
            while process.poll() is None and time.monotonic() < deadline:
                text = log.read_text(encoding='utf-8', errors="replace")
                ready = None
                if any(line.startswith(ready_marker + ' ') for line in text.splitlines()):
                    ready = qualify.terminal_report(text, ready_marker)
                if ready is not None:
                    def normal(path):
                        return os.path.normcase(os.path.abspath(path))
                    valid = (ready.get("project_path") and ready.get("executable_path")
                             and normal(ready["project_path"]) == normal(root / "godot")
                             and normal(ready["executable_path"]) == normal(root / gui_name)
                             and ready.get("scene_path") == scene and ready.get('ok', True) is True
                             and all(ready.get(key) == value for key, value in (required_ready or {}).items()))
                    record["ready_report"] = ready
                    if not valid:
                        record["error"] = "Default owner launch did not identify the extracted engine/project/scene"
                        break
                    if not record["wm_close"]:
                        record["wm_close"] = close_godot_windows(process.pid, gui_name)
                        if record["wm_close"]:
                            deadline = min(deadline, time.monotonic() + 20)
                time.sleep(0.05)
        except Exception as error:
            record["error"] = f"{type(error).__name__}: {error}"
        finally:
            if process.poll() is None:
                record["forced_cleanup"] = True
                record["timed_out"] = time.monotonic() >= deadline
                try:
                    killed = subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                                            stdout=output, stderr=output, timeout=20, check=False)
                    record["tree_cleanup_returncode"] = killed.returncode
                except (OSError, subprocess.TimeoutExpired) as error:
                    record["tree_cleanup_error"] = str(error)
            try:
                record["returncode"] = process.wait(timeout=20)
            except subprocess.TimeoutExpired:
                record["forced_cleanup"] = True
                process.kill()
                try:
                    record["returncode"] = process.wait(timeout=5)
                except subprocess.TimeoutExpired:
                    record["error"] = "Owned launcher process could not be joined after bounded cleanup"
                    record["returncode"] = None
    text = log.read_text(encoding='utf-8', errors="replace")
    record["unsupported_renderer_reported"] = (unsupported_renderer(text)
        and "RAPIER_PACKAGE_ENGINE_START" in text and not record.get("forced_cleanup")
        and "SCRIPT ERROR:" not in text and not record.get("error"))
    record["diagnostics"] = [line for line in text.splitlines() if re.match(r"\s*(SCRIPT ERROR:|ERROR:|FATAL:)", line)]
    record.update(seconds=time.monotonic() - started, joined=process.poll() is not None,
                  log_sha256=qualify.workloads.sha(log))
    record["ok"] = (record["returncode"] == 0 and bool(record["wm_close"])
                    and "ready_report" in record and not record.get("error")
                    and not record.get("forced_cleanup") and not record["diagnostics"])
    record["scope"] = "Hosted default-window launch/WM_CLOSE; owner Windows 11 GPU evaluation remains pending"
    receipt.write_text(json.dumps(record, indent=2, sort_keys=True) + "\n", encoding="utf-8")
    return record

