"""Bounded external process-memory sampling; no third-party dependencies.

Windows field meanings and ABI:
https://learn.microsoft.com/en-us/windows/win32/api/psapi/nf-psapi-getprocessmemoryinfo
https://learn.microsoft.com/en-us/windows/win32/api/psapi/ns-psapi-process_memory_counters_ex
PrivateUsage is private commit charge, not private resident working set.
"""
import ctypes
import os
from pathlib import Path
import re


class ProcessMemoryCountersEx(ctypes.Structure):
    _fields_ = [("cb", ctypes.c_uint32), ("PageFaultCount", ctypes.c_uint32)] + [
        (name, ctypes.c_size_t) for name in ("PeakWorkingSetSize", "WorkingSetSize",
        "QuotaPeakPagedPoolUsage", "QuotaPagedPoolUsage", "QuotaPeakNonPagedPoolUsage",
        "QuotaNonPagedPoolUsage", "PagefileUsage", "PeakPagefileUsage", "PrivateUsage")]


_windows_api = None


def windows_api():
    global _windows_api
    if _windows_api is None:
        kernel = ctypes.WinDLL("kernel32", use_last_error=True)
        psapi = ctypes.WinDLL("psapi", use_last_error=True)
        opened, queried, closed = kernel.OpenProcess, psapi.GetProcessMemoryInfo, kernel.CloseHandle
        opened.argtypes, opened.restype = [ctypes.c_uint32, ctypes.c_int, ctypes.c_uint32], ctypes.c_void_p
        queried.argtypes = [ctypes.c_void_p, ctypes.POINTER(ProcessMemoryCountersEx), ctypes.c_uint32]
        queried.restype = ctypes.c_int
        closed.argtypes, closed.restype = [ctypes.c_void_p], ctypes.c_int
        _windows_api = opened, queried, closed
    return _windows_api


def sample_windows(pid, api=None):
    """Return byte counters, or an explicitly absent sample on API/access failure."""
    handle = None
    try:
        opened, queried, closed = api if api is not None else windows_api()
        # Limited process query plus VM_READ: no mutation or debugging rights.
        handle = opened(0x1000 | 0x0010, False, pid)
        if not handle:
            return {}
        counters = ProcessMemoryCountersEx()
        counters.cb = ctypes.sizeof(counters)
        if not queried(handle, ctypes.byref(counters), counters.cb):
            return {}
        return {"peak_working_set_bytes": int(counters.PeakWorkingSetSize),
                "working_set_sample_max_bytes": int(counters.WorkingSetSize),
                "private_commit_sample_max_bytes": int(counters.PrivateUsage),
                "peak_private_commit_bytes": int(counters.PeakPagefileUsage)}
    except (OSError, AttributeError):
        return {}
    finally:
        if handle:
            closed(handle)


def sample(pid):
    if os.name == "nt":
        return sample_windows(pid)
    try:
        text = Path("/proc/%d/status" % pid).read_text()
    except OSError:
        return {}
    values = {}
    for key, name in (("VmHWM", "resident_peak_bytes"), ("VmRSS", "resident_sample_bytes"), ("VmSize", "virtual_bytes")):
        match = re.search(r"^" + key + r":\s+(\d+)\s+kB$", text, re.M)
        if match:
            values[name] = int(match[1]) * 1024
    return values


def scope():
    if os.name == "nt":
        return ("Windows GetProcessMemoryInfo PROCESS_MEMORY_COUNTERS_EX: kernel peak working set and "
                "peak private commit; sampled working set and PrivateUsage maxima. PrivateUsage is "
                "private commit charge, not private resident memory. Explicitly unavailable if no API sample succeeds.")
    return ("Linux /proc process RSS high-water and sampled RSS/virtual-memory maxima; "
            "explicitly unavailable if no kernel sample succeeds.")
