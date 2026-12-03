---
title: Workbench performance observer and diagnostic modes
status: Current
document-kind: contract
scope: Optional presentation-only Workbench observations, bounded histories, unavailable metrics and measurement limits
canonical-for: [workbench-netgraph]
last-reviewed: 2026-11-29
related-documents: [../architecture/rendering-and-gameplay-bridges.md, ../architecture/simulation-tick-and-threading.md, ../operations/pubpres-mainline-convergence.md]
---

# Workbench performance observer and diagnostic modes

The optional [overlay](../../godot/scripts/workbench_netgraph.gd) and
[observation model](../../godot/scripts/workbench_netgraph_model.gd) implement
the compact diagnostics portion of issues
[#791](https://github.com/techrote/cybersand/issues/791) and
[#792](https://github.com/techrote/cybersand/issues/792). The mission remains
Draft/HOLD. The exact421 [engineering disposition](../audits/2026-11-29-wb-ergonomics-002/decision.md)
recommends **REPAIR**, preserving Windows observer-budget failures, adverse tails,
inconclusive effects and actual history populations. Source behavior described
here is not a Windows/NVIDIA performance claim.

## Controls and presentation

The ordinary Workbench supplies a Netgraph toggle and F12 shortcut; Shift+F12
switches compact/expanded details. Workspace → Netgraph level selects five
modes. The observer defaults **Off**. Selecting an explicit workspace preset
may select a mode; saving interface preferences is a separate user action.
None of these settings belongs to authored World data.

| Mode | Unscaled footprint | Contents | Prospective observer region budget |
| --- | --- | --- | --- |
| Off | Hidden | No scheduled process, collection, presentation or drawing | Zero unnecessary observer work |
| Micro | 314 × 34 | Engine/native rate, state, sampling ceiling/frozen disclosure | <= 0.10 ms/callback |
| Compact | 314 × 105 | Independent clocks, callback p50/p95/p99, counts and three histories | <= 0.25 ms/callback, unchanged |
| Expanded | 314 × 170 | Compact plus engine-draw/physical completions, cached CPU publication stages, payload/ACK observations and Godot allocations | <= 0.50 ms/callback |
| Laboratory | 314 × 222 | Expanded plus World/block/move/job counts, stall population, snapshot age and publication CPU region | <= 0.75 ms/callback |

These are prospective budgets, not performance claims. All enabled modes retain
the existing <=5% paired median frame overhead and <=5% native-throughput loss
targets. The [prospective registration](../audits/2026-11-29-wb-ergonomics-002/observer-registration.md)
was written before successor measurements, retaining the failed predecessor.

Canvas-relative placement has a six-pixel inset. `set_corner(0..3)` supports
four corners; independent UI scaling supports 100–150% without changing World
zoom or native picking. Smaller canvases clip the observer within their bounds.
The Control has no input handler, mouse capture or focusable children. Its
monospace system font uses Consolas, DejaVu Sans Mono or Liberation Mono with
Godot fallback. It never selects a renderer or starts native worker sampling.

The existing Engineering Lab hosts passive diagnostic controls. Freeze freezes
the **displayed** snapshot and labels its timestamp; live observations continue
so a hidden adverse interval cannot disappear. Mode changes recompose frozen
values while preserving the freeze. Reset explicitly clears the observation
window, markers and A/B captures. Up to sixteen session markers are retained.
Two captured snapshots compare only when both belong to the same available
World identity. Their differences are descriptive, not a controlled benchmark.
Explicit export writes a bounded JSON diagnostic report, separate from saves.

## Metric definitions

| Field | Actual observation | Meaning and limits |
| --- | --- | --- |
| ENG fps | `Engine.get_frames_per_second()` | Godot engine cadence. It does not measure monitor scanout or physical display cadence. |
| FRAME mean / peak ms | Monotonic wall time between this Control's process callbacks | Mean of the most recent refresh bucket and peak across the most recent one-second sample window. An interval includes stalls; it is not GPU execution time. |
| p50 / p95 / p99 | Linear-interpolated percentiles of up to 512 actual callback intervals ending within the recent ten seconds | Statistics refresh at most once per second; the actual sample count and observed span are retained. Very long straddling intervals stay visible; no capped engine delta or FPS inversion is substituted. |
| DRAW /s | Deltas of `Engine.get_frames_drawn()` over the actual observation window | Godot draw counter cadence; not a GPU fence, physical display or monitor scanout measurement. |
| PHY /s | Deltas of the Main-owned `physical_actor_session.tick` | Completed physical owner steps over the actual observation window. No PhysicsServer query or body enumeration. |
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
| WORLD / BLOCK / MOVE / JOB / DEFER | Main-owned World extent and accepted snapshot counts | Native block/movement/job/deferred counts are last completed-tick observations, not scans or current heap geometry. |
| SLOW >50 ms / PEAK | The bounded callback distribution | Count of observed intervals strictly greater than 50 ms plus maximum; this is a disclosed diagnostic threshold, not a frame acceptance target. |
| ACK age | Now minus `render_ack_observed_usec` | Age since the cached acknowledgement observation, not edit latency or proof that current material bytes were displayed. |
| CPU pub / terrain | `snapshot_publication_time_ms` / `hard_surface_packet_time_ms` | Cached CPU wall regions from the accepted owner publication. Stages can overlap; they are not an additive breakdown or GPU work. |
| Observer counters (report) | Observer-local monotonic CPU-side elapsed wall intervals | Cumulative processing, collection, presentation preparation and draw-command submission counters. Collection/presentation are already inside scheduled processing and must not be added twice. Not OS CPU consumption or GPU/system time. |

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

Enabled observation does bounded scalar work per callback and records its wall
interval into a 512-entry timestamp/value ring. The optional corrective successor
walks that ring newest first when refreshing statistics and stops at the first
timestamp older than the inclusive ten-second window. `observe_frame` records
strictly increasing timestamps and clears the ring on clock rollback. The change
therefore avoids scanning already expired callbacks without dropping stored
observations, changing percentile values or changing the strictly-greater-than
50 ms stall definition. A complete oldest-first scalar oracle covers partial,
full, wrapped, expired, boundary and rollback populations. Model-only timing is
separate from the registered application observer and frame-interval budgets.
Native/cached owner observation
runs at most five times per second. Percentiles refresh at most once per second;
scheduled text formatting, graph preparation and drawing refresh independently
at most once per second in Micro and Compact, and twice per second in Expanded and
Laboratory. Compact discloses `obs<=5Hz view<=1Hz`; Expanded and Laboratory
disclose `obs<=5Hz view<=2Hz`. These are fixed ceilings, not an assumed achieved
cadence. Actual timestamps, freshness, callback tails
and gaps remain in the diagnostic snapshot. No overload-dependent filtering
removes slow observations.

Scheduled collection has three explicit detail profiles. Micro uses `micro`:
engine/native/publication clocks, native health/state, actor/body counts and
real interval/history storage remain current, while unused detailed fields
are explicitly unavailable and percentiles are not recomputed. Its visible
`basic` label identifies this presentation. Every callback still enters the
512-entry interval ring, so a later percentile calculation includes adverse
intervals observed while Micro was selected. Compact uses `core`, retaining
its displayed percentiles and all core observations without reading expanded
queue, resource and subsystem fields. Expanded/Laboratory use `full`.

Micro discloses `basic obs<=5Hz ui<=1Hz`. Micro and Compact normally present once
per scheduled second. Their displayed text, and Compact's graphs, can therefore
lag the latest collected sample by up to one second; a long callback stall can
leave them older. The actual displayed sample timestamp remains available.
The 5 Hz observation ceiling, all actual callback intervals in the bounded
512-entry ring, all 96 native/publication observations and Compact percentiles
are retained. Ordinary Workbench state/busy controls update independently.
Existing explicit mode, freeze/unfreeze, reset
and capture actions refresh immediately. There is no load-dependent slowdown,
automatic health-state redraw or discarded callback/sample history.

No profile changes the 200,000-microsecond observation ceiling, actual 96-entry
history, rate/state semantics or native activity. Changing profiles never
retains a formerly available detailed value as current: exported values carry
`observation_profile`/`detail_status`, and omitted fields use the existing
unavailable sentinels. `diagnostic_snapshot()` is a pure copied/cached view;
it neither samples owners nor appends a history entry. Explicit `sample_now`,
A/B capture and export request complete details outside scheduled work.
Switching to a detailed presentation resamples before displaying its rows.
A frozen Micro-to-detailed transition retains its original timestamp and
displays unavailable omitted values; it cannot silently invent detailed data.
Restored saved modes follow the same observation-profile rules.

Nine fixed 96-element 64-bit arrays occupy 6,912 raw bytes; the callback ring
adds 8,192 bytes. Dictionaries, shaped text, graph buffers and Godot resources
are additional bounded storage. Histories retain all 96 observations (about
19.2 seconds at the ceiling), including actual slow refresh gaps. Micro avoids
copying/drawing graph geometry while the observation service retains its ring.
TextLine values, actual shaping and cached ascents are prepared outside `_draw`,
inside the already measured presentation region; unchanged text keeps its cached
shape. Lazy font glyph rasterization or atlas upload may still occur during
drawing. The retained rare Windows first-chart-label-region stalls have not
been attributed exclusively to shaping, upload, CPU execution or GPU waiting.
History copies use preallocated local packed
arrays instead of repeated dictionary lookup and growing append operations.

Each graph now prepares at most 95 flat-ended, one-local-pixel quads: four
vertices and six indices for each valid adjacent sample pair. It uses the exact
positive-width, non-antialiased line corners in the pinned
[Godot 4.7 renderer](https://github.com/godotengine/godot/blob/5b4e0cb0f/servers/rendering/renderer_canvas_cull.cpp).
Unavailable samples break adjacent pairs, and canvas/UI scaling preserves the
same thickness and clipping. The index pattern is bounded and reused. Each
chart submits one indexed triangle-array command, so at most three retained
chart-geometry commands replace up to 285 individual positive-width line
commands. This is an engine command bound, not a GPU draw-call count. Scheduled
quad preparation and submission remain inside the existing measured regions:
at most 1 Hz in Compact and 2 Hz in Expanded and Laboratory. No new rendering RID,
native code, offscreen viewport or authoritative-owner operation is introduced.

The disabled Control schedules no process callback. The overlay reads only
accepted snapshot values, Main-owned cached scalar/array lengths, engine FPS
and optional Godot allocation count. It calls no SimulationWorker method,
PhysicsServer body query, native World method or synchronous GPU query. It
does not allocate another World, request a render refresh, acquire an edit
lease, acknowledge publication, retain snapshots in its history, log per frame,
send analytics or write world files.

`diagnostic_snapshot()` returns copied latest values, ring bounds, observation
freshness, actual displayed timestamp, mode and observer CPU
counters of CPU-side elapsed wall time for matched OFF/ON experiments, not OS
CPU consumption. `processing_cpu_usec` includes
scheduled collection; `sampling_cpu_usec` is its separately observed subset
plus explicit refresh calls and must not be added again. The
`presentation_cpu_usec` region is also already inside scheduled processing
(and inside explicit sample refresh when requested). Draw submission time
is separate. Whole-process wall time, frame distributions, semantic throughput
and externally sampled RSS remain necessary to measure the complete effect.
The retained Compact budget is <=0.25 ms of observer CPU-side elapsed wall time
per measured callback. Other mode budgets are registered above. The matched diagnostic targets are at most 5% median frame
interval overhead and 5% median native-throughput loss. The registered runner
uses four balanced pairs per workload and reports descriptive uncertainty;
an interval crossing a target is inconclusive. These are budgets, not claimed
measurement results.

The source-bound campaign gives both OFF and ON arms a fixed 60-second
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
summary, two presentation fixture images and seven history comparison images.
The cases compare actual pixels with the frozen original individual-line renderer,
including full 96-entry histories, unavailable gaps, isolated samples, short
histories, clamped zero-length segments, expanded rows and actual 100/125/150%
scaling. Those fixture captures do not
claim actual native Workbench or physical NVIDIA execution; the integrated
mission supplies its own real-workload, Windows and package evidence.

## Successor qualification and evidence boundaries

[`test_workbench_netgraph_modes.gd`](../../godot/tests/test_workbench_netgraph_modes.gd)
checks known percentile populations and retained stalls, fixed callback storage,
independent physical/draw counters, all modes, accidental sampling while Off,
scaling, freeze/live continuation, frozen mode changes, bounded markers,
World-identity comparison refusal and explicit verified diagnostic export.
The graph oracle keeps exact pixel equality against independent individual-line
geometry, including gaps and fractional scaling. Whole-frame equality is also
reported; added text and fractional font-edge rasterization are separately
scoped rather than weakening graph pixel or native-cell correspondence checks.

`benchmark.py run --mode micro|compact|expanded|laboratory` creates a new
source-bound campaign for that exact mode. Each full campaign keeps four
balanced pairs per workload, unchanged 60-second warmup and full actual histories.
Each fresh directory retains original failures; the verifier rejects mode or
prospective-budget substitution. p95/p99 paired effects and >50-ms stall counts
are reported even when median targets pass. `--smoke` remains provisional
development execution and cannot establish matched acceptance.

The opt-in [Windows draw probe](../audits/2026-11-29-wb-ergonomics-002/windows-draw-probe.md)
is a separately registered diagnostic fixture, with no preference or normal UI
entry point. Its subregion timers and draw ablations default disabled and retain
the existing full elapsed-wall accounting. Its results never qualify a mode's
acceptance targets.

`benchmark.py run --survey --mode compact` separately evaluates a paused blank
512² World, a 2048² World with a bounded active Water region and floor, and a
512² World with a periodically rearmed native Sand source preserving its 600-tick cap. The last arm requires observed
material publication advancement during measurement. Two balanced pairs per
workload are descriptive breadth evidence, not full four-pair acceptance.
Paused throughput remains not applicable; it is never reported as a zero-loss
pass. Resume/Pause/Step lifecycle checks occur after the measured paused window.

### Isolated model successor checks

[`model_qualification.py`](../../tools/wb_ergonomics/model_qualification.py)
stages the exact two control tests, three supporting scripts and retained script
class cache in a small headless project. It requires the pinned Godot 4.7 engine,
matches the complete original assertion population and binds the source, input,
engine, log and report bytes. Linux executes 50 basic control assertions and
467 mode assertions; Windows retains the 50 basic assertions and 466 mode
assertions because `/dev/full` is Linux-specific. These counts include export
receipts and the independent callback-statistics oracle. Native extensions and
the real Workbench are not loaded. This supplements the graphical/native gates;
it does not replace them.

```text
python tools/wb_ergonomics/model_qualification.py --godot <pinned-engine> --expected-source <exact-checkout-commit> --output <fresh-evidence-directory>
```

The optional `--model-timing` runs the separate four-pair statistics
microbenchmark after successful controls. It reports elapsed wall time per
model refresh, with no observer-budget or throughput acceptance claim.

The [optional hosted workflow](../../.github/workflows/workbench-netgraph-model.yml)
has two bounded GitHub-hosted jobs and no application performance campaign.
It only activates when a new request is committed to
`.github/workbench-netgraph-model-run.json` on
`specialist/workbench-production-002-netgraph`. The source checkout and request
are checked independently on each platform. Incrementing `run_epoch` preserves
prior attempts; its bounded range is 1–8. An example request is:

```json
{
  "schema": "workbench-production-002-netgraph-model-run-v1",
  "run_epoch": 1,
  "model_timing": true,
  "disposition": "Draft/HOLD",
  "scope": "isolated-control-model-only"
}
```

An isolated model pass leaves the optional diagnostic candidate on its existing
performance hold until the registered application populations qualify.

### Separate original Windows recovery route

The [held Windows recovery workflow](../../.github/workflows/workbench-netgraph-windows-recovery.yml)
contains only Micro and Laboratory. It has two literal Windows jobs with a
one-runner matrix cap, no fail-fast cancellation and the unchanged 65-minute
per-job boundary. Each job uses a fresh checkout and the accepted exact LFS
materializer for the three original Windows dependencies. The preparation
allowance remains 600 seconds, with the original bounded service-timeout retry
policy. A checkout/access/integrity refusal remains a preparation failure; it
is never reclassified as a measured performance result.

[`windows_recovery_request.py`](../../tools/wb_ergonomics/windows_recovery_request.py)
binds the exact optional Draft PR source, original #849 ancestry, unchanged
measurement/reader/engine-setup files, accepted acquisition files and original
runtime pointers. It preserves the complete original 17-arm schedule per mode:
four balanced Off/On pairs for each of ordinary and actor workloads, followed
by the separately identified cadence control. Both use the original 60-second
warmup, 12-second measurement, 96-entry real owner history and two-worker
request. Micro retains its 0.10 ms budget; Laboratory retains 0.75 ms. The
original 5% paired frame-interval and native-throughput targets, actual-callback
denominator, per-arm watchdog, lifecycle checks and stop-on-first-failed-arm
policy are unchanged. The independent verification step reads original
receipts without rewriting their summaries, and always-upload preserves
preparation and failed-execution evidence.

The workflow remains inactive while
`.github/workbench-netgraph-windows-recovery-run.json` is absent. Only a separate
coordinated request on `specialist/workbench-production-002-netgraph` starts
the two populations. Its example request is:

```json
{
  "schema": "workbench-production-002-netgraph-windows-recovery-v1",
  "run_epoch": 1,
  "modes": ["micro", "laboratory"],
  "source_baseline": "8f44c4fda235bdf9b845cc4792b37e524d078694",
  "disposition": "Draft/HOLD",
  "scope": "original-windows-micro-and-laboratory-populations",
  "native_changes": false,
  "physical_owner_acceptance": false
}
```

This route supplies contemporary successor Off/On evidence. It is not a
same-host predecessor/successor comparison, a continuous-use run, a Blueprint
survey, an owner evaluation, an evaluator build or ordinary Workbench
qualification. A green workflow establishes completed valid original
populations; numerical admission still requires adjudicating every original
budget, paired target, interval tail and remaining acceptance requirement.
