"""Bind Windows memory samples to the launched engine, never its console wrapper."""
import ctypes
import hashlib
import json
import os
from pathlib import Path
import process_memory_probe as counters


def digest(path):
    with Path(path).open('rb') as stream:
        return hashlib.file_digest(stream, 'sha256').hexdigest()


def canonical(path):
    return os.path.normcase(str(Path(path).resolve(strict=True)))


def official_target(console, lock):
    record = json.loads(Path(lock).read_text())['official_reference']
    console = Path(console).resolve(strict=True)
    engine = console.with_name(record['gui'])
    if console.name != record['console'] or digest(console) != record['console_sha256']:
        raise ValueError('Memory launcher differs from pinned official console executable')
    if digest(engine) != record['gui_sha256']:
        raise ValueError('Memory engine differs from pinned official GUI executable')
    return {'path': canonical(engine), 'sha256': record['gui_sha256']}


class ProcessEntry32W(ctypes.Structure):
    _fields_ = [('dwSize', ctypes.c_uint32), ('cntUsage', ctypes.c_uint32),
        ('th32ProcessID', ctypes.c_uint32), ('th32DefaultHeapID', ctypes.c_size_t),
        ('th32ModuleID', ctypes.c_uint32), ('cntThreads', ctypes.c_uint32),
        ('th32ParentProcessID', ctypes.c_uint32), ('pcPriClassBase', ctypes.c_int32),
        ('dwFlags', ctypes.c_uint32), ('szExeFile', ctypes.c_wchar * 260)]


class WindowsInspection:
    def __init__(self):
        self.kernel = ctypes.WinDLL('kernel32', use_last_error=True)
        k = self.kernel
        k.CreateToolhelp32Snapshot.argtypes = [ctypes.c_uint32, ctypes.c_uint32]
        k.CreateToolhelp32Snapshot.restype = ctypes.c_void_p
        for name in ('Process32FirstW', 'Process32NextW'):
            function = getattr(k, name)
            function.argtypes = [ctypes.c_void_p, ctypes.POINTER(ProcessEntry32W)]
            function.restype = ctypes.c_int
        k.QueryFullProcessImageNameW.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_wchar_p, ctypes.POINTER(ctypes.c_uint32)]
        k.QueryFullProcessImageNameW.restype = ctypes.c_int
        k.GetProcessTimes.argtypes = [ctypes.c_void_p] + [ctypes.POINTER(ctypes.c_uint64)] * 4
        k.GetProcessTimes.restype = ctypes.c_int
        self.opened, self.queried, self.closed = counters.windows_api()

    def open(self, pid):
        return self.opened(0x1010, False, pid)

    def close(self, handle):
        self.closed(handle)

    def parent(self, pid):
        snapshot = self.kernel.CreateToolhelp32Snapshot(0x2, 0)
        if not snapshot or snapshot == ctypes.c_void_p(-1).value:
            raise OSError('Process relationship snapshot unavailable')
        try:
            entry = ProcessEntry32W()
            entry.dwSize = ctypes.sizeof(entry)
            present = self.kernel.Process32FirstW(snapshot, ctypes.byref(entry))
            while present:
                if entry.th32ProcessID == pid:
                    return int(entry.th32ParentProcessID)
                present = self.kernel.Process32NextW(snapshot, ctypes.byref(entry))
            raise OSError('Reported engine PID is not live')
        finally:
            self.closed(snapshot)

    def image(self, handle):
        size = ctypes.c_uint32(32768)
        buffer = ctypes.create_unicode_buffer(size.value)
        if not self.kernel.QueryFullProcessImageNameW(handle, 0, buffer, ctypes.byref(size)):
            raise OSError('Engine executable query unavailable')
        return buffer.value

    def created(self, handle):
        values = [ctypes.c_uint64() for _ in range(4)]
        if not self.kernel.GetProcessTimes(handle, *(ctypes.byref(value) for value in values)):
            raise OSError('Engine lifetime query unavailable')
        return values[0].value

    def memory(self, handle):
        value = counters.ProcessMemoryCountersEx()
        value.cb = ctypes.sizeof(value)
        if not self.queried(handle, ctypes.byref(value), value.cb):
            return {}
        return {'peak_working_set_bytes': int(value.PeakWorkingSetSize),
            'working_set_sample_max_bytes': int(value.WorkingSetSize),
            'private_commit_sample_max_bytes': int(value.PrivateUsage),
            'peak_private_commit_bytes': int(value.PeakPagefileUsage)}


class EngineSampler:
    """Retain one authenticated process handle until the child turn ends."""
    def __init__(self, launcher_pid, target, receipt, inspection=None):
        self.launcher_pid, self.target, self.receipt = launcher_pid, target, Path(receipt)
        self.api = inspection
        self.handle = None
        self.refused = False
        self.proof = {'launcher_pid': launcher_pid, 'scope': 'actual engine child only',
                      'authenticated': False, 'unavailable_reason': 'Engine identity receipt not observed'}

    def sample(self):
        if self.refused:
            return {}
        if self.handle is None:
            try:
                if not self.receipt.is_file():
                    return {}
                def unique(pairs):
                    result = {}
                    for key, value in pairs:
                        if key in result:
                            raise ValueError('Duplicate engine identity field')
                        result[key] = value
                    return result
                identity = json.loads(self.receipt.read_text(), object_pairs_hook=unique)
                if set(identity) != {'pid', 'executable'} or type(identity['pid']) is not int or not 0 < identity['pid'] <= 0xffffffff:
                    raise ValueError('Invalid engine identity receipt')
                if identity['pid'] == self.launcher_pid:
                    raise ValueError('Console launcher cannot be relabelled as engine child')
                if canonical(identity['executable']) != self.target['path']:
                    raise ValueError('Reported engine executable differs from pinned target')
                if self.api is None:
                    self.api = WindowsInspection()
                self._bind(identity['pid'])
            except json.JSONDecodeError:
                self.proof['unavailable_reason'] = 'Engine identity receipt incomplete'
                return {}
            except (OSError, AttributeError) as error:
                self.proof['unavailable_reason'] = str(error)
                return {}
            except (ValueError, KeyError, TypeError) as error:
                self.refused = True
                self.proof['unavailable_reason'] = str(error)
                return {}
        try:
            return self.api.memory(self.handle)
        except (OSError, AttributeError) as error:
            self.proof['unavailable_reason'] = str(error)
            return {}

    def _bind(self, pid):
        child, parent = None, None
        try:
            child = self.api.open(pid)
            parent = self.api.open(self.launcher_pid)
            if not child or not parent:
                raise OSError('Engine or launcher process query unavailable')
            parent_pid = self.api.parent(pid)
            if parent_pid != self.launcher_pid:
                raise ValueError('Reported engine is not the launched console process child')
            image = canonical(self.api.image(child))
            if image != self.target['path']:
                raise ValueError('Actual child executable differs from pinned engine')
            created = self.api.created(child)
            if created < self.api.created(parent):
                raise ValueError('Reported engine predates launcher lifetime')
            self.proof = {'launcher_pid': self.launcher_pid, 'engine_pid': pid,
                'observed_parent_pid': parent_pid, 'engine_executable': image,
                'engine_executable_sha256': self.target['sha256'], 'created_filetime': created,
                'authenticated': True, 'scope': 'actual engine child only',
                'binding': 'source-bound PID receipt, direct parent, actual executable path, pinned executable SHA-256 and process creation time; retained OS handle prevents PID reuse'}
            self.handle, child = child, None
        finally:
            if child:
                self.api.close(child)
            if parent:
                self.api.close(parent)

    def close(self):
        if self.handle is not None:
            self.api.close(self.handle)
            self.handle = None
        self.refused = True
