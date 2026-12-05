# Launcher and engine memory observations

`rapier_child_memory.py` is a qualification helper used by the benchmark runner's
process observer. It does not alter the physics adapter or production architecture. Windows
observations name the launched process and one verified engine separately;
Linux `linux_rss_bytes(pid)` preserves the existing `/proc/<pid>/status`
`VmRSS`-in-kibibytes-to-bytes interpretation.

## Integration API

Create the sampler immediately after the existing `subprocess.Popen` call. Pass
the absolute path of the exact pinned engine executable, independently of the
console-wrapper path. The caller retains timeout, termination and process
ownership. This example shows the integration point, not a replacement process
runner:

```python
from rapier_child_memory import WindowsMemorySampler

sampler = WindowsMemorySampler(
    process,
    expected_engine_image=str(engine_executable.resolve()),
    role="descendant",  # Windows console wrapper launches the engine.
)

# In the caller's existing poll loop, at least 50 ms between samples:
observation = sampler.sample()
memory_observations.append(observation)
if observation["engine"]["status"] == "ok":
    engine_working_set_bytes = observation["engine"]["working_set_bytes"]
    engine_pid = observation["engine"]["pid"]
else:
    engine_working_set_bytes = None
```

When the launched executable itself is the engine, use explicit `role="self"`.
That mode still requires its full executable path to match. There is no implicit
fallback from a missing descendant to launcher memory. Successful numeric zero
is a measured value; absence is `null` with an explicit status. Callers should
retain missing/error observations and distinguish the number of successful
engine samples from the number of launcher samples.

Each observation contains `root` and `engine` dictionaries. A successful row
has its PID, creation `FILETIME`, full image path, current working-set bytes and
OS-reported peak working-set bytes. Unavailable engine rows use statuses such as
`missing_child`, `ambiguous_child`, `descendant_access_denied`,
`descendant_identity_race`, `ancestor_identity_race`, `root_unavailable`,
`snapshot_root_missing` or a bound/API failure. The wrapper measurement is never
copied into those unavailable engine fields.

## Identity, bounds and owned-process limitations

The sampler holds a reference to the supplied `Popen` object and reads its
existing Windows handle; it neither closes that borrowed handle nor terminates
the process. It binds the root creation time at construction. It enumerates a
process snapshot in memory, follows only descendants of that root, and queries
only those descendant PIDs. An exact normalized full-image-path match selects
the engine. No unrelated process names, PIDs or command lines enter the output.

Process creation times must be compatible along the whole observed ancestor
chain and must not postdate the snapshot. A changed identity for a previously
observed PID is unavailable. If any descendant cannot be inspected, uniqueness
cannot be established and no engine memory is reported. Multiple matching
descendants are explicitly ambiguous. Depth or population truncation is also
unavailable; a partial tree never qualifies a supposedly unique engine.

The limits are 32,768 snapshot entries, 64 descendants and eight ancestry edges.
Sampling occurs at most once per 50 ms; faster calls return `throttled` without
reusing old numbers. Each acquired snapshot/process handle closes in the same
call, including exception paths. At most one sampler-owned handle is open at a
time. No debug privilege, process-memory reading permission, WMI service or
external package is required. The sampler is designed for modern hosted
Windows, not Windows XP/Server 2003.

The API cannot reconstruct a parent that already disappeared before the
snapshot. If the wrapper exits, subsequent samples are `root_unavailable`; a
caller that stops polling when its wrapper exits does not establish the full
lifetime of a surviving engine. Selection does not prove that an on-disk binary
matches an already mapped image: retain the runner's separate executable hash
and runtime identity checks. Polling can miss short-lived children or transient
peaks, and root/engine reads are sequential, not an atomic combined measurement.
The helper does not sum working sets or claim private/committed memory.

## Microsoft API basis

The implementation follows the primary API documentation, reviewed on
2026-12-01:

- [`CreateToolhelp32Snapshot`](https://learn.microsoft.com/en-us/windows/win32/api/tlhelp32/nf-tlhelp32-createtoolhelp32snapshot)
  with `TH32CS_SNAPPROCESS`, followed by `Process32FirstW`/`Process32NextW`;
  [`PROCESSENTRY32`](https://learn.microsoft.com/en-us/windows/win32/api/tlhelp32/ns-tlhelp32-processentry32)
  provides parent PIDs and requires `dwSize` initialization.
- [`OpenProcess`](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-openprocess)
  opens only descendants, using `PROCESS_QUERY_LIMITED_INFORMATION` and
  `SYNCHRONIZE`; handles are closed after use.
- [`GetProcessTimes`](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-getprocesstimes)
  supplies creation times, while
  [`GetSystemTimeAsFileTime`](https://learn.microsoft.com/en-us/windows/win32/api/sysinfoapi/nf-sysinfoapi-getsystemtimeasfiletime)
  timestamps snapshot completion in the same UTC format.
- [`QueryFullProcessImageNameW`](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-queryfullprocessimagenamew)
  supplies the full executable path, with an explicit Unicode buffer and size.
- [`WaitForSingleObject`](https://learn.microsoft.com/en-us/windows/win32/api/synchapi/nf-synchapi-waitforsingleobject)
  with timeout zero checks process liveness without waiting; the handle requires
  `SYNCHRONIZE`.
- [`GetProcessMemoryInfo`](https://learn.microsoft.com/en-us/windows/win32/api/psapi/nf-psapi-getprocessmemoryinfo)
  supports query-limited handles on modern Windows. The
  [`PROCESS_MEMORY_COUNTERS`](https://learn.microsoft.com/en-us/windows/win32/api/psapi/ns-psapi-process_memory_counters)
  structure defines current and peak working-set values in bytes. Microsoft
  [describes the working set](https://learn.microsoft.com/en-us/windows/win32/psapi/process-memory-usage-information)
  as physical memory mapped to the process at a particular time.

## Validate on Linux and hosted Windows

The focused portable tests cover selection, false launcher substitution,
ambiguous/inaccessible children, PID reuse, depth/population limits, throttling,
handle closure and Linux readback:

```sh
python3 -m unittest tools.ci.test_rapier_child_memory -v
```

The native smoke must run on Windows:

```powershell
python tools/ci/rapier_child_memory.py --smoke --output "$env:RUNNER_TEMP/rapier-memory-smoke.json"
```

The positive launches an owned Python wrapper and an actual child that allocates
32 MiB and touches every 4 KiB page. Its atomically published readiness record
identifies the allocating PID. At least one successful engine sample must match
that PID, differ from the wrapper PID and report a working set at least as large
as the allocation. The paired missing-child control launches an otherwise live
wrapper with no child and requires five explicit unavailable engine samples.
Both wrappers have bounded lifetimes and wait for their child on teardown.

The JSON smoke report retains observations, allocation identity, return codes,
sampler source SHA256 and Python/platform identity. An existing report path is
rejected. Linux invocation returns an explicit unavailable error rather than a
native-Windows success. Portable unit-test success does not qualify the Windows
ABI or the actual pinned Godot wrapper; both need their hosted observations.
