---
title: WEB-PERFORMANCE-LAB-001 native and WASM instrumentation lane
status: Current
document-kind: evidence
scope: Source audit, compile-time diagnostic apparatus and local pool validation; full World performance remains separately source-qualified
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [../../operations/web-performance-lab.md, ../../operations/profiling-observability-and-performance.md, ../../architecture/simulation-tick-and-threading.md]
---

# Native and WASM performance lane

Intake source is `83f68cca90dc3b221eed54a39c63d74be24ebdf4`, from the active
WEB-RENAISSANCE-002 successor. This lane does not adopt another Rapier scheduler,
change gameplay Water parameters, alter sleep laws, or promote a production
worker count. The same native `World` can be compiled as a native or standalone
WASM executable. Node execution of WASM remains distinct from actual browser
application execution.

## Implemented measurement boundaries

The [native corpus](../../../tools/bench/web_performance_native.cpp) records one
cold tick, explicit warmup ticks and a measured interval with original raw
samples. Its [recipe and interpretation guide](../../../tools/bench/web_performance_native.md)
defines twelve fixtures, including equal active islands in 512/1024/2048 worlds,
resting Water, dense stress, sustained material admission and a native mask
control. The mask fixture is not a Rapier benchmark.

The `CYBERSAND_PERFORMANCE_LAB` compile definition adds disjoint native phase
clocks and completed persistent-pool timing. The ordinary build excludes all
added clocks, atomics and storage. Timings never feed a kernel, save, physical
hash or scheduler decision. Existing Wave phase counters remain nested within
the complete Wave stage. Pool waiting and task execution overlap and cannot be
summed into a wall-clock budget. Task spans include preemption; their overlap is
not sampled CPU utilization.

Versioned physical state, legacy state and content hashes are obtained after all
timed work. The physical hash includes retained Wave state and pending
epochs/activity; it is a stronger fixture oracle than authored-level equality.
Worker count and laboratory telemetry are excluded from that physical identity.
The original hash implementation remains unchanged.

## Sparse-world tail: the existing epoch rollover

Source audit found a periodic area-dependent operation that a short settled
benchmark can miss. In
[`World::begin_tick`](../../../native/src/world.cpp), the uint8 update epoch is
incremented at tick entry. On wrap to zero the code visits **every cell of every
allocated chunk**, clears its epoch and sets the live epoch to one. This occurs
before activity collection and does not depend on whether a chunk is asleep.
At intake the branch begins at `native/src/world.cpp:4426`; the current symbol,
rather than that moving line number, identifies the operation.

With an initial epoch of zero, the first reset is at completed tick 256;
subsequent resets recur every 255 ticks. This follows directly from the source;
it is not a measured performance claim. Consequently a one-cold + 100-warmup +
120-measured-tick run ends at 221 and omits the reset. The resting-1024 horizon
of one cold + 200 warmup + 120 measured ticks includes it.

The added `begin_metadata` clock encloses this operation. A separately registered
sparse campaign with zero warmup and 300 measured ticks includes the first
rollover at all three world sizes. Compare the identical enclosed active island,
total allocated cells and the raw tick around 256, while keeping cold Wave
activation and settled work separately labelled. A large isolated spike in this
phase would support a causal attribution; no such timing is claimed merely from
code inspection. No epoch shortcut or dormant-cell modification is proposed
without exact dynamic-state equivalence.

## Local verification and unresolved execution

The production persistent-pool lifetime test was compiled with the diagnostic
macro and passed **509 checks, zero failures**. It includes delayed workers and
both existing completion modes. A new
[pool timing invariant test](../../../tools/bench/web_performance_pool_test.cpp)
passed **19,944 checks, zero failures**, using real task work, one/two/four
workers, small/large dispatches and both completion modes. It checks completed
work, monotonic totals, elapsed-span envelopes, owner-wait bounds, peak open task
bounds and empty-dispatch accounting; it has no speed threshold.

The corpus translation unit passes a C++20 syntax check with
`-Wall -Wextra -Wpedantic -Wconversion -Wshadow`. A textual default-path audit
confirms the three modified native implementation files reduce to intake source
when their explicit laboratory blocks/header include and blank lines are
excluded. This is not a machine-code or dynamic equivalence claim.

Two complete local World builds, one `-O3` and a later functionality-only `-O0`,
were terminated by the cloud host with `cc1plus` SIGKILL during memory pressure.
They produced no qualified native corpus binary. These failures are resource
failures, not native test passes or performance observations. Full native,
compatibility WASM and threaded WASM compilation, physical-hash comparisons and
worker/overhead measurements require their separately retained hosted results.

## First hosted qualification

[Run 46552376103](https://github.com/techrote/cybersand/actions/runs/46552376103)
at `f70455b50cf54e7caaa85b82b343cb11b9b4b26c` completed the native campaign:
144 ordinary-clock rows, 144 instrumented rows, and 12 additional sparse epoch
rollover rows passed. All 48 equal-work worker/instrumentation comparison groups
had identical versioned physical, state and content hashes. Revalidation with
the strengthened finite/type/runtime/clock validator also accepted all 300 rows.
The native artifact is `15441574711`, ZIP SHA256
`7fceb53e5e8f04ede3357d502581a44a51b0cbfaa07a5e472bf2d72aa39262ca`.
It records GCC 13.3, four logical CPUs with affinity 0..3 and the complete
original source/build/campaign receipts. These are cloud native-core results.

The active Wave fixtures attributed about 83–94% of their one-worker native
time to the Wave stage. Nested Wave column work accounted for 59% of the stage
in near-empty512 and 74% in dense2048. The zero-Water near-empty fixture still
solved six Wave chunks after generic Sand edits repeatedly woke their caches.
This motivates the separately gated dry-column experiment; it does not justify
omitting Wave state updates. The Current mixed-material control instead spent
about 97% in material dispatch; changing solver families is not a performance
optimisation of the same simulation law.

Warm sparse work largely followed activity: sparse512 and sparse2048 had
one-worker median ticks of 2.0604 ms and 2.1372 ms respectively in their registered
windows. Their different measurement horizons mean this is an envelope clue;
equal-time sparse comparisons use the dedicated common 300-tick campaign. In
that campaign's first repetition, tick 256 spent 0.158 ms, 0.739 ms and 3.124 ms
in `begin_metadata` at 512, 1024 and 2048 respectively, with two active chunks
and 768 per-cell visits in every case. The immediately adjacent ticks spent
roughly 0.001 ms, 0.001 ms and 0.006 ms in that phase. This confirms the audited
area-dependent rollover cost independently of Wave's bulk work.

Settled resting1024 reached zero active chunks and zero solved Wave chunks.
Its ordinary-clock median tick was about 5.3 microseconds, while its first
one-worker instrumented tick was 32.287 ms. Empty512 had an ordinary-clock
median around 1.4 microseconds. Laboratory clocks increased empty-world median
time by approximately 52% and resting-world median by approximately 15%; their
absolute denominators are very small. Heavy fixture ratios were much closer
to unity, with hosted variation in either direction. The runs executed ordinary
campaigns before instrumented campaigns, so small ratios are descriptive and
cannot isolate observer cost from host drift. Native overhead does not qualify
the overhead of additional clock crossings in WASM.

## Threaded receipt transport failure and repair

The same first hosted run compiled both standalone WASM profiles successfully.
Compatibility completed all 24 registered rows and the full application export.
Threaded execution returned eight complete dense2048 rows with matching worker
hashes. The remaining 88 stdout JSON receipts ended at a pipe-sized boundary
(usually 65,536 bytes); JSON parsing correctly refused them. These failed rows
are retained in artifact `15441942553`, ZIP SHA256
`3fcc401ad95443a9e808bd650d98129d4ead7cb8ab3e7e1d004b5f31793fa922`.
They are not simulation failures or successful timing claims.

The runner formerly captured stdout through a POSIX pipe. Node documents that
[stdout writes to POSIX pipes are asynchronous, while regular-file writes are synchronous](https://nodejs.org/docs/latest-v22.x/api/process.html#a-note-on-process-io),
and forced exit can abandon pending output. The runner now sends the child's
stdout/stderr directly to their retained regular files, then parses the complete
original bytes. It preserves partial files on timeouts. Corpus output occurs
after all semantic timing and terminal hashing, so this repair changes receipt
transport without changing the measured work.

The repair's regression test executes a real Node process that writes a 1 MiB
JSON payload and 256 KiB stderr, then exits immediately. Both complete outputs
are verified. A second process times out after writing distinct stdout/stderr
prefixes; both originals remain intact. These join finite-value, exact phase,
runtime/instrumentation, raw quantile/rate and parity contracts in 18 passing
tests. The affected WASM campaign requires a new source-bound execution; no
failed original receipt is repaired or relabelled.

Original local receipts are retained as `pool-validation.json` and
`default-path-audit.json` in the lane's evidence. They bind test binaries,
source-file digests, compiler flags and original stdout to the actual intake plus
local diagnostic additions. Later source-sensitive hosted results supersede
neither those failures nor earlier browser outcomes.

## Compiler and runtime custody

The [build helper](../../../tools/web/build_performance_native.py) records actual
input content before and after compilation, the complete compiler command and
banner, original compiler log digest, and every emitted executable/JavaScript/
WASM payload. Existing outputs cannot be overwritten. Input drift, missing
payloads, compiler failure and timeout leave failed receipts. The
[campaign runner](../../../tools/web/run_performance_native.py) requires a
matching successful build receipt before execution; current checkout metadata
alone cannot authenticate an older executable.

The initial profile uses `-O3` without LTO or SIMD changes. Threaded standalone
WASM prewarms eight pthread entries for the bounded one/two/four/six native-worker
campaign; this is an apparatus setting and does not change Godot's existing
pool, Auto policy or browser platform default. Compiler optimization experiments
remain separate equal-work comparisons with unchanged physical hashes.
