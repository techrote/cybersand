"""Bounded read-only Win32 identity observations for restart custody.

The Toolhelp32 and process-time handling follows strata_process_metrics.py.
This observer only queries identities; it neither attaches nor reads process memory.
"""

MAX_INVENTORY = 16384


class WindowsReader:
    """Typed query-only Win32 handles; every snapshot/process handle is closed."""
    def __init__(self):
        import ctypes as C
        from ctypes import wintypes as W

        class ProcessEntry(C.Structure):
            # https://learn.microsoft.com/windows/win32/api/tlhelp32/ns-tlhelp32-processentry32w
            _fields_ = [("size", W.DWORD), ("usage", W.DWORD), ("pid", W.DWORD),
                        ("heap", C.c_size_t), ("module", W.DWORD), ("threads", W.DWORD),
                        ("parent", W.DWORD), ("priority", W.LONG), ("flags", W.DWORD),
                        ("image", W.WCHAR * 260)]

        class FileTime(C.Structure):
            _fields_ = [("low", W.DWORD), ("high", W.DWORD)]

            def value(self):
                return int(self.low) | (int(self.high) << 32)

        self.C, self.Entry, self.Time = C, ProcessEntry, FileTime
        self.kernel = C.WinDLL("kernel32.dll", use_last_error=True)
        signatures = {
            "CreateToolhelp32Snapshot": ([W.DWORD, W.DWORD], W.HANDLE),
            "Process32FirstW": ([W.HANDLE, C.POINTER(ProcessEntry)], W.BOOL),
            "Process32NextW": ([W.HANDLE, C.POINTER(ProcessEntry)], W.BOOL),
            "OpenProcess": ([W.DWORD, W.BOOL, W.DWORD], W.HANDLE),
            "CloseHandle": ([W.HANDLE], W.BOOL),
            "GetProcessTimes": ([W.HANDLE, *([C.POINTER(FileTime)] * 4)], W.BOOL),
            "QueryFullProcessImageNameW": ([W.HANDLE, W.DWORD, W.LPWSTR, C.POINTER(W.DWORD)], W.BOOL),
        }
        for name, (arguments, returns) in signatures.items():
            function = getattr(self.kernel, name)
            function.argtypes, function.restype = arguments, returns

    def identity(self, row: dict) -> dict:
        """Read a live process's creation identity and executable without VM access."""
        from ctypes import wintypes as W
        C, api = self.C, self.kernel
        handle = api.OpenProcess(0x1000, False, row["pid"])  # QUERY_LIMITED_INFORMATION
        if not handle:
            raise C.WinError(C.get_last_error())
        try:
            created, exited, kernel, user = (self.Time() for _ in range(4))
            if not api.GetProcessTimes(handle, C.byref(created), C.byref(exited), C.byref(kernel), C.byref(user)):
                raise C.WinError(C.get_last_error())
            path = C.create_unicode_buffer(32768)
            size = W.DWORD(len(path))
            if not api.QueryFullProcessImageNameW(handle, 0, path, C.byref(size)):
                raise C.WinError(C.get_last_error())
            return dict(row, start_id=created.value(), executable=path.value)
        finally:
            api.CloseHandle(handle)

    def inventory(self) -> dict:
        C, api = self.C, self.kernel
        handle = api.CreateToolhelp32Snapshot(0x00000002, 0)  # TH32CS_SNAPPROCESS
        if handle == C.c_void_p(-1).value:
            raise C.WinError(C.get_last_error())
        result = {}
        try:
            entry = self.Entry()
            entry.size = C.sizeof(entry)
            present = api.Process32FirstW(handle, C.byref(entry))
            while present:
                if len(result) >= MAX_INVENTORY:
                    raise RuntimeError("process_inventory_bound_exceeded")
                result[int(entry.pid)] = {"pid": int(entry.pid), "parent_pid": int(entry.parent),
                                          "image_name": str(entry.image)}
                present = api.Process32NextW(handle, C.byref(entry))
            if C.get_last_error() not in (0, 18):  # ERROR_NO_MORE_FILES
                raise C.WinError(C.get_last_error())
        finally:
            api.CloseHandle(handle)
        return result
