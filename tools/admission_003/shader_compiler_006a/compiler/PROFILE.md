# Original compiler CPU attribution

This separate diagnostic profiles one original complete Q/B direct compiler
call. It changes no shader, compiler module, flags, helper source, original
180-second process limit or application acceptance clock. Its elapsed duration
has profiling overhead and is never a balanced performance result.

## Collection and ownership

`profile_fxc.py` first builds an offline reader, records its dependencies, and
recovers the exact original program archive. It builds the unchanged original
`angle_program_probe.cpp`, then starts WPR's built-in verbose CPU profile under
a unique `CYBERSAND006A-<run>-<owner pid>` instance. An absent-session preflight
is mandatory. Existing and default WPR sessions are never stopped or cancelled.

The helper runs under the existing `OwnedProcess` Windows kill-on-close job,
created suspended and assigned before execution. It must naturally finish under
180 seconds and reproduce the entire original DXBC. The WPR instance is stopped
in `finally`; only that newly owned instance can be cancelled if stopping fails.
Raw start/stop/status, profile definitions and original sampling interval are
retained. The sampling interval, heap configuration and debugger state are not
changed. The trace is limited by the one bounded workload; retained ETL capacity
is 512 MiB. Windows WPR availability, permission failures and busy-session
refusals are recorded as incomplete diagnostics.

A failed start does not by itself confer cleanup ownership. The observer first
queries that previously absent unique instance; only an observed recording can
establish a partially acquired session. Unknown state produces an incomplete
diagnostic without a stop or cancel. The owned child's PID receipt write is
charged against its unchanged 180-second allowance.

## Offline reader and exact dependencies

`profile_reader` uses the exact NuGet package
`Microsoft.Diagnostics.Tracing.TraceEvent` version **3.1.21**, with a source list
containing only the official NuGet v3 endpoint. The package and every resolved
dependency archive are retained, checked against NuGet's SHA512 content file,
and inventoried by SHA256. The generated dependency lock, reader binaries and
SDK identity are retained as well. This library is an observer dependency and
does not replace the runtime compiler.

The APIs were checked against Microsoft PerfView tag `v3.1.21`, resolving to
commit [`4b14fe0c8c6101cb3c1c6bfed2e317a9d29f68ee`](https://github.com/microsoft/perfview/commit/4b14fe0c8c6101cb3c1c6bfed2e317a9d29f68ee):

| Primary source | Authenticated Git blob |
|---|---|
| [TraceLog.cs](https://github.com/microsoft/perfview/blob/4b14fe0c8c6101cb3c1c6bfed2e317a9d29f68ee/src/TraceEvent/TraceLog.cs) | `2240e51a377b43e56a5b14fa30921192f9a4a9a7` |
| [SymbolReader.cs](https://github.com/microsoft/perfview/blob/4b14fe0c8c6101cb3c1c6bfed2e317a9d29f68ee/src/TraceEvent/Symbols/SymbolReader.cs) | `f801e354f4f047aecfa3ce56afb7fcb83eaac9e8` |
| [TraceEvent.csproj](https://github.com/microsoft/perfview/blob/4b14fe0c8c6101cb3c1c6bfed2e317a9d29f68ee/src/TraceEvent/TraceEvent.csproj) | `a6726ea86b3b3bd91ee2ef9a2751494ba9e498e1` |
| [Official simple TraceLog example](https://github.com/microsoft/perfview/blob/4b14fe0c8c6101cb3c1c6bfed2e317a9d29f68ee/src/TraceEvent/Samples/40_SimpleTraceLog.cs) | `6fe88ae0b87903498374ad766765593c54b9c244` |

The reader requires exactly one lifetime of the owned process PID and matching
helper filename, with an explicit successful exit event. Because TraceEvent's
`EventsInProcess` also exposes events whose process ID is unknown, the reader
filters every sample to the exact owned PID and separately counts exclusions.
It records raw per-sample threads, timestamps, module-relative
addresses and stacks before attempting symbols. Public symbols are requested
only for the actual compiler, ntdll and KernelBase, using the Microsoft HTTPS
symbol server and the captured PDB GUID/age. The environment symbol path,
unsafe-path override, source-server execution and mismatched PDB fallback are
not enabled. Retrieved symbol files are retained and hashed. Internal compiler
function names may remain unavailable in public symbols.

## Interpretation

The output reports unweighted sampled counts and observed sample interval,
exclusive leaf counts, inclusive unique-frame counts, thread populations and
stack groups. It retains lost events, missing stacks, unresolved symbols and
the original helper's independent wall/thread CPU phase measurements.

A hot named routine can support a causal investigation. A module offset alone
does not name an optimizer pass, and an inclusive stack count must not be added
to its children's counts. The profile includes the owned helper's brief device
and shader-creation phases as well as D3DCompile; those are not silently folded
into compilation. No GPU numerical, rendering cost or application admission
claim follows from a CPU stack profile.

Microsoft's [WPR command-line reference](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/wpr-command-line-options)
documents the CPU profile, explicit `-instancename` ownership and `-skipPdbGen`.
Its [Windows Server guidance](https://learn.microsoft.com/en-us/troubleshoot/windows-server/support-tools/support-tools-xperf-wpa-wpr)
documents the built-in WPR executable and sampled CPU stack analysis.
The [CPU analysis reference](https://learn.microsoft.com/en-us/windows-hardware/test/wpt/cpu-analysis)
explains sampling intervals, missed short activities, sample weights and stack
trees. Actual host availability and recording completeness remain observed
requirements, not assumptions from those documents.
