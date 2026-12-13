# Worker polling production qualification

## Implementation and custody

Accepted main: 2e8d81dd9510657e537e52a6e9e493e9576bf89c.
Research closure: c87b18e870c2428c1216dc3d5ba8f721c97fb833.
Local implementation: e493cf35ac9999f21abec9ca1989ee10d18bf1c4.
Local CPU/lifetime probe: 45d5ed38871cca4465826feb16d4d9d2d91fd1b8.

The standalone L1 design is implemented in the domain-named
godot/native_extension/worker_poll_wait.hpp. Windows owns one high-resolution
waitable timer per worker thread through a noncopyable RAII object. Its handle
closes at thread termination. Positive duration conversion is bounded to one
second; nonpositive waits return. Creation failure is cached per thread; arm or
wait failure uses the portable sleep fallback. Portable native builds have no
Windows dependency.

Exactly three short polling calls in simulation_worker.gd now call the static
GDExtension binding. Their predicates, deadlines, locks, sample fences and owner
transitions are unchanged. None of the three L1 production integration files
belongs to the material protected-source roles or identity-input list. The new
native header is automatically included by the source-matched runtime ledger.

## Local verification

GCC 14.2.0 on Linux passed the actual portable helper tests and separately
compiled Win32 failure controls at O2 with warnings treated as errors: 3 actual
platform checks and 23 Win32 API controls. The latter exercise exact duration
conversion, cached creation refusal, timer-arm failure, wait failure, recovery,
thread reuse, twelve simultaneous owners and destruction of every acquired
handle. The actual helper exercises 2,000 joined worker lifetimes.

Both helper executables also passed ASan/UBSan and TSan. The local process
environment cannot execute LeakSanitizer under its tracing arrangement; the
original detect_leaks=1 failure was retained as an environment limitation.
ASan/UBSan completion used detect_leaks=0 locally and does not claim leak
qualification. Hosted qualification retains its separate leak gate.

Source-matched development GDExtension compilation was attempted with the exact
pinned godot-cpp tree, first with the ordinary optimization and then with
O0/tight compiler garbage collection. Both attempts ended with cc1plus killed
by the constrained environment, without a source diagnostic. No local
GDExtension or Godot application execution is claimed from those attempts.
The environment subsequently became unavailable; hosted builds continue the
actual application qualification.

## Hosted helper sanitizers

The ordinary durable workflow completed all helper gates at source
2bf2edad62f8d2eca96be9c54e81bdfb619f848c in
[run 46535817465](https://github.com/techrote/cybersand/actions/runs/46535817465).
The retained logs show GCC 13 compilation and the actual portable helper plus
the separately compiled Win32 API failure controls. Each mode completed
`WORKER_POLL_PLATFORM checks=3 failures=0 lifetimes=2000` and
`WORKER_POLL_WIN32_CONTRACT checks=23 failures=0`.

| Mode | Successful job | Retained artifact |
| --- | --- | --- |
| Normal | [142261360833](https://github.com/techrote/cybersand/actions/runs/46535817465/job/142261360833) | [15435006426](https://github.com/techrote/cybersand/actions/runs/46535817465/artifacts/15435006426) |
| ASan/UBSan | [142261360800](https://github.com/techrote/cybersand/actions/runs/46535817465/job/142261360800) | [15435147570](https://github.com/techrote/cybersand/actions/runs/46535817465/artifacts/15435147570) |
| TSan | [142261360882](https://github.com/techrote/cybersand/actions/runs/46535817465/job/142261360882) | [15435331833](https://github.com/techrote/cybersand/actions/runs/46535817465/artifacts/15435331833) |

ASan/UBSan used `-fsanitize=address,undefined`, inherited
`ASAN_OPTIONS=detect_leaks=1:halt_on_error=1:strict_string_checks=1`, and
`UBSAN_OPTIONS=halt_on_error=1`. TSan used `-fsanitize=thread` and
`TSAN_OPTIONS=halt_on_error=1`. These successful hosted executions close the
local LeakSanitizer apparatus gap for the helper binaries; the local tracing
limitation remains accurately recorded above.

The retained ZIP SHA-256 values are:

- Normal: `6f670f5b3ac282cf3130c63b4c47531dad578152fdf9886c09a63ba445e9f848`.
- ASan/UBSan: `7cd9cc0bc97e546c6176cc139af84c750d8d7b96315f0fd933d4e2ab55065fd1`.
- TSan: `c320c1a566bb3722259442a729dce735e33cdaf30bda0a40dbd6332463b249f6`.

## Hosted Windows helper

Source: c6c0335bd793d0b14a6966daa10e769eab670e3e.
[Run 46521557200](https://github.com/techrote/cybersand/actions/runs/46521557200),
[job 142211770229](https://github.com/techrote/cybersand/actions/runs/46521557200/job/142211770229).
Windows Server 2022 image 20261123.376.1; Visual Studio 2022 developer environment
17.14.45; MSVC C++20/O2/EHsc/W4 compilation.

The actual Windows helper passed all six platform checks, 2,000 sequential worker
lifetimes and twelve concurrent worker threads. Process handles stayed 59 to 59.
The independent churn probe completed another 2,000 lifetimes in 4.7651155
seconds, with handles 58 to 58 and 0.1875 seconds of reported process CPU.
Every one of the 25 post-interval high-resolution timer availability probes
succeeded. These probes run outside CPU/wall and handle observations.

The job retained its original binaries and logs in
[artifact 15426569778](https://github.com/techrote/cybersand/actions/runs/46521557200/artifacts/15426569778).
Its archive SHA-256 is
5e538ff4c808feb72cd94045f68d6d192275d63c93a3cd104ca8b380b359d766.
The adjacent worker-poll-windows-observations.json preserves the 24 CPU rows and
one churn row decoded from the original job log, plus their run/source identity.

## Timing and CPU observations

Each group contains three alternating five-second observations. Mean iteration
includes the requested wait and, in active rows, the explicit 1,000 microseconds
of synthetic work. Percentages below use the raw GetProcessTimes counters.

| Poll | Synthetic work | Sleep mean iteration, median | Precise mean iteration, median | Sleep CPU, median | Precise CPU, median |
| --- | --- | --- | --- | --- | --- |
| 100 us | 0 us | 15.198 ms | 0.559 ms | 0% | 0.625% |
| 250 us | 0 us | 15.263 ms | 0.557 ms | 0% | 0.312% |
| 100 us | 1,000 us | 15.874 ms | 1.573 ms | 0% | 6.874% |
| 250 us | 1,000 us | 15.543 ms | 1.572 ms | 0% | 3.437% |

Idle precise polling stayed below one percent of one core in all six observed
rows (range 0 to 0.937413%). The plain sleep baseline encountered the ordinary
coarse hosted timer. This establishes the intended short-wait behavior on
Windows; it is not a claim that a naturally occurring timer lapse was captured
inside the graphical application.

Active synthetic CPU counters need cautious interpretation. For 100 us precise
polling they span 6.249203% to 64.669133% despite similar iteration counts.
Recorded CPU deltas are quantized in 15.625 ms increments. The combination is
consistent with accounting granularity/phase effects, but this remains an
inference. The finer wait also permits roughly ten times as many synthetic work
iterations as the coarse sleep baseline. These totals do not isolate polling
overhead and do not establish application active-CPU cost. The complete raw
measurements remain available; no observation was removed or rewritten to match
the research reference.

## Combined application execution

The source-matched combined stack at
c6c0335bd793d0b14a6966daa10e769eab670e3e completed
[GDExtension run 46521557117](https://github.com/techrote/cybersand/actions/runs/46521557117)
with 77 successful jobs and no failures. The two conditional Draft-only jobs,
ready validation scope and physical-actor-stress, were skipped as configured.

Linux independently aggregated 565 unique cases across 36 successful shards.
Windows independently verified 533 cases across 34 actual Windows shards and
567 hash-verified logs. Both native library builds, Workbench graphical smoke,
coverage aggregations and retained execution/timing history passed. These are
actual Godot executions, separate from the portable/fake-Win32 helper controls.

The exact Linux development runtime observed in the independent readback was
13e581b165f2d476b52b3a01b526fb4fb0c361cd3b5def0f0ea57ee60a661cc8.
This identifies the tested development artifact; it does not relabel it as a
published runtime or claim an owner package has been accepted. The dedicated
runtime publisher retains its own later source, run and artifact identities.

## Remaining acceptance scope

The Windows helper result establishes native timer behavior and handle lifetime.
It does not independently qualify recording, pause/resume/Step, Reset/Restore,
scene replacement, body ownership, graphical cadence or whole-process retained
memory. Those are covered by the combined source-matched application campaigns
and owner evaluator, with their own completed run identities.

The production stack remains Draft/HOLD. Physical owner acceptance and explicit
merge authorization are still required.
