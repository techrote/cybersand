# Isolated worker-poll observations

This diagnostic preserves the production 60Hz/16667µs cadence, 250µs polling
request, backlog, credits, native work and complete original Mature population.
It proposes no timer repair. D6 identified the native polling route but did not
observe actual timer creation/fallback or individual wait duration.

## Exact-source producer

Commit the complete source first. In a separate owned Ubuntu checkout, prepare
the original pinned Windows cross-build inputs: `WINDOWS_CXX`,
`GODOT_CPP_ROOT`, `GODOT_CPP_LIBRARY` and the original bounded build settings.
Retain a fresh **production** native candidate and Rapier artifact separately.

```bash
python -B tools/admission_003/completion_002/cadence/instrument.py \
  --expected-source "$GITHUB_SHA" --output build/poll-diagnostic
```

The producer admits only original wait-header SHA256
`397a336b05e51c98b56cd39ea504887ab77e01f302995c95c10c03a98868328b`.
It records the exact temporary patch, uses the original pinned build script,
builds the existing benchmark and restores the header after compiler-tree
retirement. The retained original process owner supplies Linux subreaper and
Windows Job ownership, cancellation handling and cleanup. Unexpected source
edits fail instead of being overwritten. The diagnostic native build uses the
unchanged original `native_compile_seconds` policy (3600 seconds);
benchmark compilation has 180 seconds and read-only import inspection has
30 seconds. The helper uses the production script's `-static` link policy. Its
authenticated PE import log must contain only the Windows system/CRT imports
accepted by the source reader; cross-compiler C++ and unwind DLL dependencies
are refused before publication. The Windows consumer rechecks that bound log.
Fund this as a separate diagnostic job,
with setup and cleanup inside the hosted 360-minute ceiling.

Run `47979551873` stopped before engine execution on cross-platform manifest
path separators; `47981415742` passed that guard but its helper failed to load
with `0xC0000135`. The latter's actual PE imports included `libc++.dll` and
`libunwind.dll`. Both are retained failed diagnostic runs. These repairs require
a new producer and real Windows execution; they are not cadence measurements or
production admission.

Publish `diagnostic-provenance.json`, its DLL, benchmark executable and build
logs as a separate diagnostic artifact. This is never a production
`candidate-provenance.json`. Exact DLL hash and patch provenance identify the
instrumented runtime; no identity claim depends on retention of an unused C++
string literal.

## Actual Windows execution

Use the same committed source and same-run production runtime inputs. Original
native/Rapier installation and Godot archive pins remain mandatory.

```powershell
python -B tools/admission_003/completion_002/cadence/run_diagnostic.py `
  --expected-source $env:GITHUB_SHA `
  --godot-archive "$env:RUNNER_TEMP/godot-windows.zip" `
  --native-candidate build/windows-candidate `
  --diagnostic build/poll-diagnostic `
  --material-domain default `
  --output build/poll-diagnostic-execution
```

The tool authenticates production first, explicitly installs the separately
hashed diagnostic DLL, runs the inherited original exercise with the original
**literal 1200-second case watchdog**, then restores exact production bytes.
No production verifier silently accepts the diagnostic DLL. Every result
retains `diagnostic_only=true`, `admission=false` and
`original_mature_qualified=false`. Partial progress remains failed after a
timeout. Fund import 1200 and Mature 1200, original per-case 240-second cleanup
and 300-second readback, two 900-second metadata reserves, 40seconds of observer
controls and terminal headroom. A 110-minute execution step accommodates these;
budget setup/retention separately in the parent job.

## Bounds and interpretation

Each thread retains its original timer, relative due time, call order and
fallback. Hooks record create/arm/wait/close results and errors. The new
exclusive-created mapping has 8 slots × 2048 rows and stores only fixed integer
POD data. Each thread owns its slot. First 16 calls and every 2048th later call
are sampled; all call counts, dropped rows and dropped threads are explicit.
Completed rows survive process termination. No per-poll allocation, file
write, Godot API or machine timer/power policy is introduced.

QPC elapsed calls include waits, descheduling and hooks. They are not ownCPU,
GPU time or a new deadline. Initial samples are separated from steady samples.
The existing native benchmark runs same-binary ON/OFF/OFF/ON both idle and with
its existing synthetic 1000µs work option, before the engine starts. It reports
process CPU separately. **OFF still executes diagnostic hooks:** this measures
additional mapped recording cost, not total instrumentation overhead against
an unmodified binary. No application speedup is inferred from this control.

The inherited original fixture adds two requested 10-second windows of the
existing bounded worker value trace, near growth start and 300seconds later.
They finish at the next Main callback, so actual elapsed may exceed 10seconds;
actual elapsed and dropped events are retained. No extra tick, pause, image
readback or render synchronization is performed. Native QPC and Godot relative
timestamps remain separate; no unsupported cross-clock join is made. A
source-hashed engine process marker must match the native mapping PID.

Natural diagnostic success requires both nonempty cadence windows and retired
observed polling threads. Return raw mappings/readbacks, original process and
Mature logs/images/progress, cadence JSON and overhead JSON. Profiles and
runtime/compiler binaries are excluded from the thin evidence bundle; the
identified diagnostic binary artifact is separate.

## Local controls

```bash
python -B -m unittest discover \
  -s tools/admission_003/completion_002/cadence -p test_diagnostic.py -v
```

These execute the instrumented original 23-assertion Win32 failure/lifetime
suite through explicit Linux API stubs, storage saturation/drop accounting,
no-overwrite and censored-process mapping retention. The wrapper also parses
with official pinned Godot 4.7. These controls are not Windows scheduling or
Mature performance evidence. Actual hosted execution is still required.
