#!/usr/bin/env python3
"""Bounded, explicit launcher/engine memory observations for qualification.

Windows: WindowsMemorySampler(process, expected_engine_image, role='descendant')
samples the actual Popen handle and one uniquely identified engine descendant.
The optional role='self' requires the launched image itself to match exactly.
No process command lines or unrelated process identities are emitted.

Native smoke: python tools/ci/rapier_child_memory.py --smoke --output result.json
"""
from __future__ import annotations

import argparse
import ctypes
import hashlib
import json
import math
import ntpath
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time

SCHEMA = 'cybersand.rapier-adversarial.process-memory.v1'
MIN_INTERVAL = 0.05
MAX_SNAPSHOT_PROCESSES = 32768
MAX_DESCENDANTS = 64
MAX_DEPTH = 8


def absent(status, **details):
    return {'status': status, 'working_set_bytes': None, **details}


def windows_path(path):
    value = ntpath.normcase(ntpath.normpath(str(path)))
    if value.startswith('\\\\?\\unc\\'):
        value = '\\\\' + value[8:]
    elif value.startswith('\\\\?\\'):
        value = value[4:]
    return value


def linux_rss_bytes(pid, proc_root=Path('/proc')):
    """Retain the existing Linux VmRSS interpretation; unavailable is None."""
    try:
        for line in (Path(proc_root) / str(pid) / 'status').read_text().splitlines():
            if line.startswith('VmRSS:'):
                return int(line.split()[1]) * 1024
    except (OSError, ValueError, IndexError):
        pass
    return None


def resolve_windows_engine(executable, cwd=None):
    """Resolve only the pinned official 4.7 Windows filenames; never guess."""
    path = Path(shutil.which(str(executable)) or executable)
    if not path.is_absolute():
        path = Path(cwd or os.getcwd()) / path
    path = path.resolve()
    match = re.fullmatch(r'Godot_v4\.7-stable_win64(_console)?\.exe', path.name, flags=re.IGNORECASE)
    if not match:
        return {'status': 'unknown_engine_path', 'role': None}
    role = 'descendant' if match.group(1) else 'self'
    engine = path.with_name(path.name[:-len('_console.exe')] + '.exe') if role == 'descendant' else path
    try:
        digest = hashlib.sha256(engine.read_bytes()).hexdigest()
    except OSError as exc:
        return {'status': 'engine_executable_unavailable', 'role': role,
                'expected_image': str(engine), 'error_type': type(exc).__name__}
    return {'status': 'ok', 'role': role, 'expected_image': str(engine), 'expected_sha256': digest}


def verify_engine_bytes(binding):
    """Compare bytes separately from the live path/PID/creation-time identity."""
    if binding.get('status') != 'ok':
        return {'status': binding.get('status', 'engine_binding_unavailable'), 'actual_sha256': None}
    try:
        actual = hashlib.sha256(Path(binding['expected_image']).read_bytes()).hexdigest()
    except OSError as exc:
        return {'status': 'engine_executable_unavailable', 'actual_sha256': None,
                'error_type': type(exc).__name__}
    return {'status': 'ok' if actual == binding['expected_sha256'] else 'engine_executable_changed',
            'actual_sha256': actual}


class WindowsBackend:
    """Win32 implementation. Each acquired handle closes in the same call."""

    def __init__(self):
        if sys.platform != 'win32':
            raise OSError('Native Windows process APIs are unavailable on this platform')
        from ctypes import wintypes as w
        self.w = w
        self.kernel = ctypes.WinDLL('kernel32', use_last_error=True)
        self.psapi = ctypes.WinDLL('psapi', use_last_error=True)

        class ProcessEntry(ctypes.Structure):
            _fields_ = [('dwSize', w.DWORD), ('cntUsage', w.DWORD),
                        ('th32ProcessID', w.DWORD), ('th32DefaultHeapID', ctypes.c_size_t),
                        ('th32ModuleID', w.DWORD), ('cntThreads', w.DWORD),
                        ('th32ParentProcessID', w.DWORD), ('pcPriClassBase', w.LONG),
                        ('dwFlags', w.DWORD), ('szExeFile', w.WCHAR * 260)]

        class MemoryCounters(ctypes.Structure):
            _fields_ = [('cb', w.DWORD), ('PageFaultCount', w.DWORD)] + [
                (name, ctypes.c_size_t) for name in
                ('PeakWorkingSetSize', 'WorkingSetSize', 'QuotaPeakPagedPoolUsage',
                 'QuotaPagedPoolUsage', 'QuotaPeakNonPagedPoolUsage',
                 'QuotaNonPagedPoolUsage', 'PagefileUsage', 'PeakPagefileUsage')]

        self.ProcessEntry, self.MemoryCounters = ProcessEntry, MemoryCounters
        signatures = {
            'CreateToolhelp32Snapshot': ([w.DWORD, w.DWORD], w.HANDLE),
            'Process32FirstW': ([w.HANDLE, ctypes.POINTER(ProcessEntry)], w.BOOL),
            'Process32NextW': ([w.HANDLE, ctypes.POINTER(ProcessEntry)], w.BOOL),
            'OpenProcess': ([w.DWORD, w.BOOL, w.DWORD], w.HANDLE),
            'CloseHandle': ([w.HANDLE], w.BOOL),
            'GetProcessTimes': ([w.HANDLE] + [ctypes.POINTER(w.FILETIME)] * 4, w.BOOL),
            'QueryFullProcessImageNameW': ([w.HANDLE, w.DWORD, w.LPWSTR, ctypes.POINTER(w.DWORD)], w.BOOL),
            'WaitForSingleObject': ([w.HANDLE, w.DWORD], w.DWORD),
            'GetSystemTimeAsFileTime': ([ctypes.POINTER(w.FILETIME)], None),
        }
        for name, (arguments, result) in signatures.items():
            function = getattr(self.kernel, name)
            function.argtypes, function.restype = arguments, result
        self.psapi.GetProcessMemoryInfo.argtypes = [w.HANDLE, ctypes.POINTER(MemoryCounters), w.DWORD]
        self.psapi.GetProcessMemoryInfo.restype = w.BOOL

    @staticmethod
    def filetime(value):
        return (int(value.dwHighDateTime) << 32) | int(value.dwLowDateTime)

    @staticmethod
    def error(operation):
        code = ctypes.get_last_error()
        status = 'access_denied' if code == 5 else 'process_missing' if code == 87 else 'api_error'
        return absent(status, operation=operation, winerror=code)

    def inspect_handle(self, handle, pid):
        state = self.kernel.WaitForSingleObject(handle, 0)
        if state == 0:
            return absent('process_exited', pid=pid)
        if state != 258:  # WAIT_TIMEOUT means the process is still running.
            return self.error('WaitForSingleObject')
        times = [self.w.FILETIME() for _ in range(4)]
        if not self.kernel.GetProcessTimes(handle, *(ctypes.byref(value) for value in times)):
            return self.error('GetProcessTimes')
        length = self.w.DWORD(32768)
        image = ctypes.create_unicode_buffer(length.value)
        if not self.kernel.QueryFullProcessImageNameW(handle, 0, image, ctypes.byref(length)):
            return self.error('QueryFullProcessImageNameW')
        counters = self.MemoryCounters()
        counters.cb = ctypes.sizeof(counters)
        if not self.psapi.GetProcessMemoryInfo(handle, ctypes.byref(counters), counters.cb):
            return self.error('GetProcessMemoryInfo')
        return {'status': 'ok', 'pid': pid, 'creation_filetime': self.filetime(times[0]),
                'image': image.value, 'working_set_bytes': int(counters.WorkingSetSize),
                'peak_working_set_bytes': int(counters.PeakWorkingSetSize)}

    def inspect_pid(self, pid):
        # QUERY_LIMITED_INFORMATION | SYNCHRONIZE; no VM_READ or debug privilege.
        handle = self.kernel.OpenProcess(0x1000 | 0x100000, False, pid)
        if not handle:
            return self.error('OpenProcess')
        try:
            return self.inspect_handle(handle, pid)
        finally:
            self.kernel.CloseHandle(handle)

    def snapshot(self):
        handle = self.kernel.CreateToolhelp32Snapshot(0x00000002, 0)  # TH32CS_SNAPPROCESS
        if handle == ctypes.c_void_p(-1).value:
            return self.error('CreateToolhelp32Snapshot')
        try:
            captured = self.w.FILETIME()
            self.kernel.GetSystemTimeAsFileTime(ctypes.byref(captured))
            entry = self.ProcessEntry()
            entry.dwSize = ctypes.sizeof(entry)
            processes = {}
            ok = self.kernel.Process32FirstW(handle, ctypes.byref(entry))
            while ok:
                if len(processes) >= MAX_SNAPSHOT_PROCESSES:
                    return absent('snapshot_limit')
                processes[int(entry.th32ProcessID)] = int(entry.th32ParentProcessID)
                ok = self.kernel.Process32NextW(handle, ctypes.byref(entry))
            if ctypes.get_last_error() != 18:  # ERROR_NO_MORE_FILES
                return self.error('Process32FirstW/Process32NextW')
            return {'status': 'ok', 'processes': processes,
                    'capture_filetime': self.filetime(captured)}
        finally:
            self.kernel.CloseHandle(handle)


class WindowsMemorySampler:
    """A read-only sampler; callers retain process lifecycle ownership.

    Unverified ancestry, denied access and multiple matching descendants are
    unavailable observations, never launcher-memory fallbacks or zero values.
    The supplied Popen object stays referenced, preserving its root handle.
    """

    def __init__(self, process, expected_engine_image, *, role='descendant', backend=None,
                 clock=time.monotonic, minimum_interval=MIN_INTERVAL):
        if role not in ('descendant', 'self') or not math.isfinite(minimum_interval) or minimum_interval < MIN_INTERVAL:
            raise ValueError('Role must be descendant/self and interval must be at least 50 ms')
        if not ntpath.isabs(str(expected_engine_image)):
            raise ValueError('Expected engine image must be an absolute path')
        self.process, self.role = process, role
        self.expected_engine_image = windows_path(expected_engine_image)
        self.backend = backend if backend is not None else WindowsBackend()
        self.clock, self.minimum_interval = clock, minimum_interval
        self.initial = self.backend.inspect_handle(int(process._handle), process.pid)
        self._last_poll = None
        self._identities = {}

    def sample(self):
        now = self.clock()
        if self._last_poll is not None and now - self._last_poll < self.minimum_interval:
            return {'schema': SCHEMA, 'status': 'throttled', 'root': absent('not_sampled'),
                    'engine': absent('not_sampled'), 'scope': self.role}
        self._last_poll = now
        root = self.backend.inspect_handle(int(self.process._handle), self.process.pid)
        result = {'schema': SCHEMA, 'status': 'sampled', 'scope': self.role,
                  'root': root, 'engine': absent('root_unavailable')}
        if self.initial['status'] != 'ok' or root['status'] != 'ok':
            return result
        if root['creation_filetime'] != self.initial['creation_filetime']:
            result['engine'] = absent('root_identity_changed')
            return result
        if self.role == 'self':
            result['engine'] = dict(root) if windows_path(root['image']) == self.expected_engine_image else absent('image_mismatch')
            return result
        snapshot = self.backend.snapshot()
        if snapshot['status'] != 'ok':
            result['engine'] = absent('snapshot_' + snapshot['status'], winerror=snapshot.get('winerror'))
            return result
        parents = snapshot['processes']
        if self.process.pid not in parents:
            result['engine'] = absent('snapshot_root_missing')
            return result
        children = {}
        for pid, parent in parents.items():
            children.setdefault(parent, []).append(pid)
        paths, frontier = {}, [(self.process.pid, [])]
        while frontier:
            parent, path = frontier.pop()
            for pid in children.get(parent, []):
                if pid == self.process.pid or pid in path:
                    result['engine'] = absent('ancestry_cycle')
                    return result
                if len(path) >= MAX_DEPTH:
                    result['engine'] = absent('ancestry_depth_limit')
                    return result
                paths[pid] = path + [pid]
                if len(paths) > MAX_DESCENDANTS:
                    result['engine'] = absent('descendant_limit')
                    return result
                frontier.append((pid, paths[pid]))
        if not paths:
            result['engine'] = absent('missing_child')
            return result
        probes = {self.process.pid: root}
        for pid in sorted(paths):
            probe = self.backend.inspect_pid(pid)
            if probe['status'] != 'ok':
                result['engine'] = absent('descendant_' + probe['status'], winerror=probe.get('winerror'))
                return result
            birth = probe['creation_filetime']
            if birth > snapshot['capture_filetime'] or birth < root['creation_filetime']:
                result['engine'] = absent('descendant_identity_race')
                return result
            if pid in self._identities and self._identities[pid] != birth:
                result['engine'] = absent('descendant_identity_changed')
                return result
            probes[pid] = probe
        for pid, path in paths.items():
            parent = self.process.pid
            for child in path:
                if probes[child]['creation_filetime'] < probes[parent]['creation_filetime']:
                    result['engine'] = absent('ancestor_identity_race')
                    return result
                parent = child
        # Bounded to current descendants: no growing process-history ledger.
        self._identities = {pid: probes[pid]['creation_filetime'] for pid in paths}
        candidates = [probes[pid] for pid in paths if windows_path(probes[pid]['image']) == self.expected_engine_image]
        if len(candidates) == 1:
            result['engine'] = dict(candidates[0])
        elif candidates:
            result['engine'] = absent('ambiguous_child', candidate_count=len(candidates))
        else:
            result['engine'] = absent('missing_child')
        return result


def _child(args):
    allocation = bytearray(args.allocation_mib * 1024 * 1024)
    for offset in range(0, len(allocation), 4096):
        allocation[offset] = 1
    ready = Path(args.ready)
    pending = ready.with_suffix('.pending')
    pending.write_text(json.dumps({'pid': os.getpid(), 'allocated_bytes': len(allocation)}), encoding='utf-8')
    pending.replace(ready)
    deadline = time.monotonic() + 10
    while time.monotonic() < deadline and not Path(args.stop).exists():
        time.sleep(.05)
    return 0


def _wrapper(args):
    child = None
    try:
        if args.wrapper == 'positive':
            child = subprocess.Popen([sys.executable, str(Path(__file__).resolve()), '--allocation-child',
                                      '--allocation-mib', str(args.allocation_mib), '--ready', args.ready,
                                      '--stop', args.stop], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline and not Path(args.stop).exists():
            time.sleep(.05)
    finally:
        Path(args.stop).touch()
        if child is not None:
            try:
                child.wait(timeout=3)
            except subprocess.TimeoutExpired:
                child.kill()
                child.wait(timeout=3)
    return 0


def smoke(output):
    if sys.platform != 'win32':
        raise OSError('This native smoke requires Windows; unit tests can run on Linux')
    if output.exists():
        raise FileExistsError('Preserve prior smoke evidence; choose a fresh output path')
    cases = []
    with tempfile.TemporaryDirectory(prefix='rapier-memory-smoke-') as temporary:
        for kind in ('positive', 'missing'):
            ready, stop = Path(temporary) / (kind + '.ready'), Path(temporary) / (kind + '.stop')
            command = [sys.executable, str(Path(__file__).resolve()), '--wrapper', kind,
                       '--allocation-mib', '32', '--ready', str(ready), '--stop', str(stop)]
            process = subprocess.Popen(command, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            observations, allocation = [], None
            try:
                sampler = WindowsMemorySampler(process, str(Path(sys.executable).resolve()))
                deadline = time.monotonic() + 6
                while time.monotonic() < deadline and process.poll() is None:
                    observations.append(sampler.sample())
                    if ready.exists():
                        allocation = json.loads(ready.read_text(encoding='utf-8'))
                    valid = [row for row in observations if row['engine']['status'] == 'ok']
                    if kind == 'positive' and allocation and len(valid) >= 3:
                        break
                    if kind == 'missing' and len(observations) >= 5:
                        break
                    time.sleep(.06)
            finally:
                stop.touch()
                try:
                    returncode = process.wait(timeout=4)
                except subprocess.TimeoutExpired:
                    process.kill()
                    returncode = process.wait(timeout=3)
            if kind == 'positive':
                passed = bool(allocation) and any(
                    row['engine']['status'] == 'ok' and row['root']['status'] == 'ok' and
                    row['engine']['pid'] == allocation['pid'] != process.pid and
                    row['engine']['working_set_bytes'] >= allocation['allocated_bytes']
                    for row in observations)
            else:
                passed = len(observations) >= 5 and all(
                    row['root']['status'] == 'ok' and row['engine']['status'] == 'missing_child' and
                    row['engine']['working_set_bytes'] is None for row in observations)
            cases.append({'case': kind, 'passed': passed and returncode == 0,
                          'root_pid': process.pid, 'allocation': allocation, 'returncode': returncode,
                          'observations': observations})
    report = {'schema': SCHEMA + '.smoke', 'platform': sys.platform, 'python': sys.version,
              'sampler_sha256': hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),
              'scope': 'native Windows child-allocation sampler smoke; no Godot qualification',
              'completed': True, 'passed': all(case['passed'] for case in cases), 'cases': cases}
    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text(json.dumps(report, indent=2, sort_keys=True) + '\n', encoding='utf-8')
    print(json.dumps({'passed': report['passed'], 'output': str(output)}))
    return 0 if report['passed'] else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--smoke', action='store_true')
    parser.add_argument('--output', type=Path)
    parser.add_argument('--wrapper', choices=('positive', 'missing'), help=argparse.SUPPRESS)
    parser.add_argument('--allocation-child', action='store_true', help=argparse.SUPPRESS)
    parser.add_argument('--allocation-mib', type=int, default=32, help=argparse.SUPPRESS)
    parser.add_argument('--ready', help=argparse.SUPPRESS)
    parser.add_argument('--stop', help=argparse.SUPPRESS)
    args = parser.parse_args()
    if args.allocation_child or args.wrapper:
        if not args.ready or not args.stop or not 1 <= args.allocation_mib <= 128:
            parser.error('Internal smoke arguments are incomplete or out of bounds')
        return _child(args) if args.allocation_child else _wrapper(args)
    if not args.smoke or not args.output:
        parser.error('--smoke and --output are required')
    try:
        return smoke(args.output)
    except (OSError, ValueError) as exc:
        print(f'MEMORY SMOKE UNAVAILABLE: {exc}', file=sys.stderr)
        return 2


if __name__ == '__main__':
    raise SystemExit(main())
