---
title: Workbench compact performance netgraph
status: Current
document-kind: contract
scope: Optional presentation-only Workbench observations, bounded histories, unavailable metrics and measurement limits
canonical-for: [workbench-netgraph]
last-reviewed: 2026-11-29
related-documents: [../architecture/rendering-and-gameplay-bridges.md, ../architecture/simulation-tick-and-threading.md, ../operations/pubpres-mainline-convergence.md]
---

# Workbench compact performance netgraph

The optional [overlay](../../godot/scripts/workbench_netgraph.gd) and
[observation model](../../godot/scripts/workbench_netgraph_model.gd) implement
the compact diagnostics portion of issues
[#791](https://github.com/techrote/cybersand/issues/791) and
[#792](https://github.com/techrote/cybersand/issues/792). The mission remains
Draft/HOLD for integrated qualification and physical owner evaluation. Source
behavior described here is not a Windows/NVIDIA performance claim.

## Controls and presentation

The ordinary Workbench supplies a Netgraph toggle and F12 shortcut; Shift+F12
switches the extra diagnostic rows. The overlay defaults off. It is independent
of the collapsible toolbar, camera zoom and native world save/load data.
The default 314 × 79 logical-pixel display has three monospace rows and three
miniature histories. Expanded diagnostics use 314 × 144. The canvas-relative
bottom-right position has a six-pixel inset; `set_corner(0..3)` supports the four
corners. A smaller canvas clips the display within its own bounds.

The Control has no input handler, mouse capture or focusable children. Its
monospace font uses the host's Consolas, DejaVu Sans Mono or Liberation Mono,
with Godot's system fallback. It neither changes presentation backends nor
starts the native worker's optional participation sampling.

## Metric definitions

| Field | Actual observation | Meaning and limits |
| --- | --- | --- |
| ENG fps | `Engine.get_frames_per_second()` | Godot engine cadence. It does not measure monitor scanout or physical display cadence. |
| FRAME mean / peak ms | Monotonic wall time between this Control's process callbacks | Mean of the most recent refresh bucket and peak across the most recent one-second sample window. An interval includes stalls; it is not GPU execution time. |
| NAT /s | Deltas of accepted `latest_snapshot.tick_index` divided by the actual observation window | Completed native semantic ticks per wall second, only for the `native-phased` backend. Independent of ENG and material publications. |
| TICK ms | `latest_snapshot.simulation_time_ms`, only with a matching native completion/world identity | Wall duration of the last completed native tick. Pausing retains the last duration; it is not time advanced in the simulated world. |
| PUB Hz | Deltas of `render_snapshot_serial` in the matching World divided by actual wall time | Native material publication sequence advances, including advances coalesced between observations. Not a count of GPU completions, displayed frames or scanout. |
| AGE | Now minus matching `render_generated_usec` | Age of the material bytes in the published snapshot, displayed in ms, seconds or minutes. It is not necessarily the age of the uploaded or displayed image. |
| A / B | Applied actor array length / Main-owned physical bridge body array length | Actor instances and physical parts are separate counts. No per-body state or native query is performed. |
| CPU xchg / copy / up ms | Cached `render_exchange_time_ms`, `snapshot_copy_time_ms`, `upload_time_ms` | Existing worker render exchange, snapshot preparation and CPU upload regions. The first two overlap and must not be summed as independent stages. They are last observations, not rolling cost averages or GPU readback/upload timers. |
| HOLD | `render_publication_gate_holds` | Cumulative material-publication ACK gate holds. A hold does not imply the native simulation itself is blocked. |
| PATCH count / KiB | `render_pending_patch_count` / `render_pending_patch_bytes` | Retained pending payload, not queue depth or dropped work. |
| COAL | `worker_publication_counter.coalesced` | Owner snapshots superseded before Main consumed them; not lost semantic ticks, rejected material packets or a network loss metric. |
| REJECT | `rejected_render_snapshot_count` | Rejected material payloads, separately counted from coalesced owner snapshots. |
| UPAGE | Now minus the cached accepted CPU upload's completion timestamp | Age since CPU upload acceptance, displayed in ms, seconds or minutes; not GPU or display completion. |
| GODOT MiB | `OS.get_static_memory_usage()` | Godot-tracked static allocations. This is not process RSS, total heap usage, the native World heap or GPU memory. Read only for expanded diagnostics. |
| RSS / NATIVE / GPU | Unavailable | Ordinary Workbench has no sufficiently cheap, portable, source-qualified observation for process RSS, complete native heap or GPU timing. Expanded rows show `--`; no substitute is invented. |
| collect / draw µs | Observer-local monotonic CPU-side elapsed wall intervals | Latest model/format/history refresh and draw-command submission costs. Not OS CPU consumption. Excludes GPU composition, graphics driver work outside the measured region and effects on other threads. |

The one-second rate window uses actual timestamps, not the configured refresh
period. It warms up from the available positive span. A gap longer than one
second produces unknown rate until new in-window observations arrive; it does
not interpolate an unobserved simulation. Counter rollback, World replacement
and toggling clear old history. Invalid/nonfinite values, future timestamps and
unsupported native backends remain unavailable.

## State and freshness

`RUN`, `PAUSE` and `STEP` distinguish ordinary play, requested pause and a pending
single step. `PREP` means there is no ready installed source; its rate is
unavailable. `BLOCK` requires an explicit existing failure/refusal state.
`STALE` means no fresh owner snapshot for two seconds and suppresses current
throughput claims. `WAIT` means a current snapshot has no recent native
completion; this may be slow work and is not a fabricated deadlock claim.
A long previously measured tick extends the completion-wait threshold to four
times that tick duration. Paused snapshots retain their last-duration values
while the measured throughput decays to zero.

## Bounds, ownership and overhead

Enabled observation does constant scalar work per process callback, collecting
wall intervals without allocating per-frame records. Formatting, history copy
and redraw requests are scheduled at most five times per second. Explicit user
toggles/details changes may cause an immediate refresh. Seven fixed 96-element
64-bit arrays occupy 5,376 bytes of raw ring payload; ancillary dictionaries,
strings, font caches and Godot's drawing structures are additional bounded
storage. At the normal refresh cadence, the miniature graphs cover about
19.2 seconds. Their horizontal placement uses timestamps, including slow refresh
gaps, and their scales expand to preserve spikes.

Each history chart submits adjacent finite endpoint pairs in one bounded
multiline command. Unavailable samples break the pairs. At capacity this uses
at most 190 endpoints per chart and three line-command submissions across the
three charts, with unchanged one-pixel width and antialiasing disabled. This
counts application API submissions; it does not measure GPU draw calls.

The disabled Control schedules no process callback. The overlay reads only
accepted snapshot values, Main-owned cached scalar/array lengths, engine FPS
and optional Godot allocation count. It calls no SimulationWorker method,
PhysicsServer body query, native World method or synchronous GPU query. It
does not allocate another World, request a render refresh, acquire an edit
lease, acknowledge publication, retain snapshots in its history, log per frame,
send analytics or write world files.

`diagnostic_snapshot()` returns the latest values, ring bounds and observer CPU
counters of CPU-side elapsed wall time for matched OFF/ON experiments, not OS
CPU consumption. `processing_cpu_usec` includes
scheduled collection; `sampling_cpu_usec` is its separately observed subset
plus explicit refresh calls and must not be added again. Draw submission time
is separate. Whole-process wall time, frame distributions, semantic throughput
and externally sampled RSS remain necessary to measure the complete effect.
The prospective budget is below 0.25 ms of observer CPU-side elapsed wall time
per measured frame. The matched diagnostic targets are at most 5% median frame
interval overhead and 5% median native-throughput loss. The registered runner
uses four balanced pairs per workload and reports descriptive uncertainty;
an interval crossing a target is inconclusive. These are budgets, not claimed
measurement results.

The prospective v2 campaign gives both OFF and ON arms a fixed 60-second
warmup before each 12-second measured window. ON must actually start and end
with all 96 history entries; the original monotonic sample timestamps prove
their refresh spacing, freshness and complete population. A timer alone does
not qualify a partially filled history. OFF must retain an empty ring and zero
observer work. These bounded witnesses are copied outside the measured window.
Earlier v1 campaigns used a 3-second warmup and partially filled histories;
their original results remain separate and do not establish full-history cost.

Any future process/native memory or GPU observation must supply a bounded,
portable, independently timestamped copied value through an existing owner.
Do not add a main-thread native scan, per-frame OS process query or synchronous
GPU fence merely to fill an unavailable row.

## Focused qualification

[`test_workbench_netgraph.gd`](../../godot/tests/test_workbench_netgraph.gd)
checks independent engine/native/publication clocks, actual interval units,
stalls and irregular refresh, stale and future data, pause/step/failure states,
counter/source replacement, unavailable memory/GPU data, fixed storage,
default-OFF lifetime, input transparency, compact layout and repeated toggles.
With a graphical renderer it executes the draw callback and can capture the
actual fixture framebuffer. Optional `--wb-evidence=<directory>` writes a
summary, two presentation fixture images and four full-history comparison
images. The full 96-entry cases compare actual pixels with the frozen original
individual-line renderer, including unavailable gaps, expanded rows and
fractional-scale clipping. Those fixture captures do not
claim actual native Workbench or physical NVIDIA execution; the integrated
mission supplies its own real-workload, Windows and package evidence.
