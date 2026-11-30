"""Optional direct-process counters for Windows qualification, not acceptance."""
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

def observe_process(pid: int) -> dict:
    result = {"available": False, "scope": "direct_process_only"}
    if os.name != "nt":
        return {**result, "reason": "Windows observer on another platform"}
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    psapi = ctypes.WinDLL("psapi", use_last_error=True)
    kernel.OpenProcess.argtypes = (wintypes.DWORD, wintypes.BOOL, wintypes.DWORD)
    kernel.OpenProcess.restype = wintypes.HANDLE
    kernel.CloseHandle.argtypes = (wintypes.HANDLE,)
    kernel.CloseHandle.restype = wintypes.BOOL
    kernel.GetProcessTimes.argtypes = (wintypes.HANDLE, *([ctypes.POINTER(wintypes.FILETIME)] * 4))
    kernel.GetProcessTimes.restype = wintypes.BOOL
    psapi.GetProcessMemoryInfo.argtypes = (wintypes.HANDLE, ctypes.POINTER(MemoryCounters), wintypes.DWORD)
    psapi.GetProcessMemoryInfo.restype = wintypes.BOOL
    handle = kernel.OpenProcess(0x0410, False, pid)
    if not handle:
        return {**result, "reason": "process unavailable", "windows_error": ctypes.get_last_error()}
    try:
        memory = MemoryCounters()
        memory.cb = ctypes.sizeof(memory)
        if psapi.GetProcessMemoryInfo(handle, ctypes.byref(memory), memory.cb):
            result.update(available=True, peak_rss_bytes=int(memory.peak_working_set),
                          working_set_bytes=int(memory.working_set),
                          peak_pagefile_bytes=int(memory.peak_pagefile),
                          method="GetProcessMemoryInfo; latest sampled process high-water mark")
        creation, exit_time, system, user = (wintypes.FILETIME() for _ in range(4))
        if kernel.GetProcessTimes(handle, ctypes.byref(creation), ctypes.byref(exit_time),
                                  ctypes.byref(system), ctypes.byref(user)):
            result["cpu_seconds"] = (((system.dwHighDateTime << 32) | system.dwLowDateTime) +
                                     ((user.dwHighDateTime << 32) | user.dwLowDateTime)) / 10_000_000.0
        return result
    finally:
        kernel.CloseHandle(handle)

if __name__ == "__main__":
    import json
    print(json.dumps(observe_process(os.getpid()), sort_keys=True))
