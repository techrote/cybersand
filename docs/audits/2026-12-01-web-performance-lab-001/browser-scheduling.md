---
title: WEB-PERFORMANCE-LAB-001 browser scheduling apparatus and observations
status: Current
document-kind: evidence
scope: Opt-in scheduling and viewport experiments; source-qualified cloud observations, not owner hardware acceptance
canonical-for: []
last-reviewed: 2026-12-01
related-documents: [../../operations/web-threading.md, ../../architecture/simulation-tick-and-threading.md]
---

# Browser scheduling laboratory

**Disposition: research / Draft-HOLD.** This lane adds reusable measurement tools;
it changes no native material law, fixed quantum, worker default, Rapier owner,
application scheduling setting or persistence identity. WEB-RENAISSANCE-002
continues to own product integration and the browser candidate.

The source-bound hosted campaign now completed all four browser/profile jobs.
[Hosted browser analysis](hosted-browser-analysis.md) and its
[machine-readable summary](hosted-browser-summary.json) retain the actual
empty/Wave512, real-Rapier, natural-sleep, input and observer comparisons, plus
the independent worker/pacing follow-up. Earlier local failures below remain
separate historical receipts.

## What the apparatus measures

The opt-in [browser probe](../../../tools/web/performance_lab_browser.mjs) starts
and stops a separate bounded history for each measurement window. Startup,
previous viewport conditions and a background-tab gap cannot silently enter the
next condition's percentile distribution. The probe has no active timers or RAF
loop before a window starts. It creates no private native Worlds.

| Observation | Meaning and limit |
|---|---|
| Native ticks/s | Delta of copied completed-native-tick counters over their application observation uptime, with unchanged scene and native generation required. This is separate from browser window elapsed time. |
| Actor physics steps/s | Copied `actors.physical_tick` when present, guarded by an unchanged actor session and epoch independently of native World identity. Both lifetime values accept lossless decimal strings; unsafe JSON numbers are refused. Missing actor/physics telemetry is unavailable, not inferred from native ticks. |
| Godot process callbacks/s | Delta of the actual copied `process_frames` counter. This is separate from physics callbacks and native work. |
| Godot physics callbacks/s | Delta of copied `physics_frames` where the application exposes it. This is an engine callback count, separate from actor physical steps. Older exports remain unavailable. |
| Engine drawn frames/s | Delta of copied `frames_drawn` where available. This records the engine's frame count, separately from browser RAF opportunities, GPU completion and physical scanout. |
| Browser RAF spacing/rate | Actual animation callback opportunities during this window. It does not establish GPU completion or physical scanout. |
| Timer lateness and interval | A 16 ms timer records monotonic lateness and spacing, then schedules from the current callback without a catch-up burst. It includes browser scheduling, main-thread work and host preemption. It is not an isolated measure of idle time. |
| Long Tasks | The browser's Long Tasks API when implemented. Unsupported is explicitly unavailable. Tasks crossing the window edge retain both full duration and clipped overlap. |
| Pool entries | Running, unused and registered Emscripten pthread entries. These are ownership metadata, not CPU occupancy or simultaneously executing workers. |
| Native task claimants | Optional existing copied native participation samples retain their own completed-tick and world identity. An empty or stale dictionary remains unmeasured. |
| Latest completed phases | Bounded 500 ms samples of existing native, owner, process, publication, upload and Rapier timings. These are subsampled last values, not every-tick distributions. Phases can overlap or have different ages. `process_elapsed_ms` is elapsed process-section time, including preemption; it is not CPU time. |
| Input proxy | An armed ordinary canvas event is matched to an observed upload-revision or pause-state change, followed by two further RAF callbacks. This includes observer delay and is not a GPU fence. Revision causality needs a controlled paused fixture with no competing edit. World replacement invalidates the witness. |

Every numeric timing series retains raw samples, sample times, median, p95, p99,
maximum and all-sample mean/maximum. If the bounded ring overflows, it says that
percentiles describe only the retained tail; it does not label them a full-run
distribution. Missing metrics are null or explicitly unavailable, not invented
zeros. Endpoint receipts freeze when a window ends, even if the app continues.

Probe callback elapsed costs are recorded separately. They exclude the browser's
delivery overhead, result serialization and the measurement's wider observer
effect. A low callback-cost total alone does not prove zero perturbation; a
probe-OFF/probe-ON comparison is a separate experiment.

The later application A/B harness also samples the already-published previous
observer inspection, control collection, serialization and bridge-publication
costs. These four values are copied in milliseconds with missing/invalid values
left null. The carrying observation sequence is not presented as the execution
sequence of those previous completed sections. Original `7aa12f43` reports have
those detailed sections at endpoints only; no later sampling is retroactively
assigned to those earlier windows.

## Reproducible viewport experiment

The [runner](../../../tools/web/performance_lab_runner.mjs) enters the ordinary
launcher and Workbench through actual pointer input. Its source-bound control
geometry is read-only. Optional authored fixtures enter through the real file
chooser. No game state is changed through browser evaluation hooks.

The [Python wrapper](../../../tools/web/run_performance_lab.py) first verifies
the complete evaluator, copies it to a private serving directory and verifies
the copy again. The server and browser share one process lifetime. A separate
outer deadline can terminate this invocation's browser process group even when
the browser event loop stops responding. Renderer crashes end the current page
wait rather than pretending the route can still complete.

```sh
python3 tools/web/run_performance_lab.py \
  --directory /path/to/CyberSand-Web-compat \
  --output /path/to/new-evidence-directory \
  --browser chromium \
  --window-ms 8000 \
  --viewports 1280x800,640x400,640x400,1280x800 \
  --modes paused,running --warmup-ticks 120
```

Repeat separately with `--browser firefox`. The default is software rendering
in a fresh browser context. The report retains the actual browser version,
renderer, canvas pixel and CSS sizes, device-pixel ratio, logical Godot viewport,
native extent, source commit/tree, original source manifest/checksum seal and
exact harness hashes. `--fixture FILE` imports a corpus start. The ordinary
runner supports `--entry workbench`. The earlier unexercised `--entry wave`
option selected a separate Wave diagnostic scene with different controls and
telemetry; it is now refused before browser startup.

After the throughput windows, the default input probe starts a separate window,
arms a pause-state witness and clicks the ordinary Play/Pause control. The
receipt records the real event, the observed pause-state change and two later
RAF callbacks. This episode ends paused and is not included in any throughput
window. Use `--no-input-probe` on the Python wrapper to omit it. A failed or
timed-out witness remains a failed probe; two RAF callbacks alone are not a
visible-state latency result.

The optional `--overhead` adds four paused OFF/ON/ON/OFF windows of 4 seconds each
after throughput measurement; `--overhead-window-ms` changes their duration.
OFF endpoints create no probe timers. These windows compare incremental overhead
of this injected scheduling probe while the application's existing observer and
control metadata remain enabled in both arms. They do not estimate all Engine
Lab overhead. Raw ordered windows and an advisory callback-rate ratio are kept;
there is no narrow hosted-CI threshold. The direct Node CLI uses explicit
`--input-probe true|false` and `--overhead true|false` values.

Cold launcher time, first-world adoption and the explicit native warmup are
separate from the steady windows. The viewport order is large/small/small/large.
Paused conditions require identical native ticks and simulation revision, so
pixel-area changes cannot be credited with a native simulation change. Running
conditions keep the same live World but its state continues to evolve: their
order alone is **not** an equal-work causal speedup proof. Save/restore equality,
fixed-tick comparisons and representative corpus repeats remain separate gates.

WASM linear memory is recorded as allocated capacity. The wrapper does not
reinterpret it as live native use, browser-process RSS or a leak measurement.
Snapshots and screenshots are outside the measured scheduling windows.

## Ordinary Water and actual Rapier workloads

`--workload wave512` imports a 512 × 512 authored start through the real file
chooser, then uses Water Lab's **Wave Flow · default** and **Apply solver /
tuning** controls. Native acknowledgement must establish the new generation,
healthy Wave configuration and exactly 64,266 Water cells before ticks begin.
The reservoir rectangles match the common native corpus geometry. Browser
boundaries and the obstacle use authorable ReinforcedConcrete (material 58);
the native corpus uses legacy Wall (material 1), which Workbench authoring
excludes. These are related workloads with different material identities,
not equal initial native state. Solver settings, host work and dynamic state
remain separately recorded. Each running
window retains actual Wave rounds and upload-serial changes. If the world
settles, the receipt records that state and does not force it awake or present a
stale upload duration as a new upload. `--fixture` and a named workload are
mutually exclusive. Water import/apply costs remain outside warm throughput.

`--actor-probe` adds a separate real-Rapier episode after the viewport, observer
and input windows. It downloads the original authored start, copies its policy
envelope into three ordinary Setup-v2 documents, and imports each through the
actual file chooser. All three have the same 512 × 512 hard floor/walls: zero
bodies, eight separated falling passive barrels, and eight near-floor barrels.
The original authored start is restored and paused after successful completion.
The downloaded original, generated fixture bytes and helper sources are hashed.

The opt-in application observer reads existing owned RIDs, capped at 64 parts.
It reports actual server sleep states and the contact reports already enabled
by the normal rig. It never enables contact monitoring, alters an impulse or
forces sleep/wake. An active-contact witness requires a reported contact on an
awake body; contacts belonging only to sleeping peers do not satisfy it. Natural
sleep requires two distinct observations of all eight sleeping bodies. Contact
waits stop at 30 wall seconds or 360 completed physics steps; natural-sleep waits
stop at 120 seconds or 720 steps. Missing witnesses are explicitly unobserved.
Falling/contact windows can transition into settling; unique copied samples
retain those classifications. Contact counts are capped reports and may include
duplicate pairs, rather than a count of all solver contacts.

The extended source passed 16 Node contracts: the prior 12 plus three actor
fixture/readback guards and an independent raster count of the Water recipe.
Pinned Godot 4.7/Rapier 0.35.2 also validated actual read-only RID sleep state,
the 64-part bound and ordinary Setup admission. These checks establish fixture
and observer behavior. The subsequent source-bound application run at `7aa12f43`
completed actor and Water windows on all four browser/profile jobs; the linked
hosted analysis records their measured scope and limits.

## Local execution and retained failures

The first local application attempts used the independently verified retained
WEB-RENAISSANCE-002 evaluator from source
`e3b76fd4a500c9671946823a6c67f74bd314b685`, compatibility profile. They do not
execute the later `83f68cca` application, the new lab's native telemetry or any
shader candidate. The new harness sources were copied and hashed separately.

The first Chromium 141.0.7390.37 headless-shell attempt ended after 32.0503
wrapper wall seconds with a renderer crash and browser disconnection before the
launcher appeared. It produced **zero completed measurement windows**. Its
payload verification passed; this is a failed execution, not a benchmark score.

One separately retained diagnostic retry enabled browser-process stderr. It
reached the Rapier v0.35.2 and Emscripten single-threaded startup banners, then
reported repeated GPU-process exits with `exit_code=9` and a renderer crash. The
owned invocation was interrupted with exit status 130 before its 600-second
deadline. Its original in-progress report and logs are unchanged; a separate
`termination.json` records the interruption. No timing window completed.

The separately retained Firefox 142.0.1 Linux headless attempt also produced
zero windows. Godot's visible startup refusal identified missing WebGL2, and
Firefox stderr reported `FEATURE_FAILURE_WEBGL_EXHAUSTED_DRIVERS`. A later
renderer crash ended the wait; the wrapper retained a failed result after
63.8943 seconds. This is an unavailable local graphical environment, not a
Firefox simulation-throughput result. The harness subsequently recognizes this
visible capability refusal directly rather than waiting for ordinary launcher
readiness. Source-bound hosted Firefox execution remains a separate gate.

A separately retained headed Firefox 142.0.1 fallback used an owned Xorg dummy
display over loopback TCP and requested software GL. Xorg started successfully.
The browser closed during `browserContext.newPage`, before application navigation;
stderr recorded a child terminated with signal 9 and the parent with SIGKILL.
The wrapper failed after 3.5176 seconds with zero windows. The owned display
then exited cleanly. This attempt did not establish a working Firefox WebGL
renderer, so it cannot be labelled a measured llvmpipe application run.

The host reported an AMD EPYC 9V74, nine logical processors, Linux 6.18.57, and
roughly 2.3 GiB available memory in a separate post-failure read. Other workspace
activity and tmpfs use were present. The process exits establish killed/crashed
browser processes; they do **not** identify the killer, establish an application
memory leak, or justify changing browser platform defaults.

Original receipt identities:

| Attempt / file | SHA-256 |
|---|---|
| First `report.json` | `421fe3f3c96c1d1137286190024db6cea74a0ba0563671807c979df52aa640ee` |
| First `runner-wrapper.json` | `ef0ac9a6765d6674b3960d725cdfb864b324caa4bbe7150b51cae2fe0acee0ba` |
| Retry `report.json` | `37a278e07c46c0856b0b9a542d7178bf967c1efc6e6e31d4b19a48d046939ca0` |
| Retry browser stderr / `process.log` | `f530f21ddcbecabc47ef456b8d613a9a0609ae9e4152ab63c62273c58d95378c` |
| Retry `termination.json` | `93e655fbc2be34f381fba5608341963de3ffafa884efc461391f8c003be42655` |
| Firefox `report.json` | `66127ddaa2fa7828ad94d39445be6fd2a0c275e9c4e2d5a272163d6dd18097c6` |
| Firefox `runner-wrapper.json` | `a86e72ab4729ed031c23a3538237ea0a7a2ec69f00e82f2c1b07dadcc7e3f39a` |
| Firefox browser stderr / `process.log` | `02da5a2d79ebaa8c9725b07a525f0b8afefe638b7bee18e0e303155efa652e79` |
| Headed Firefox `report.json` | `71aec800152547b804a0d58069fc79f0a4a0fe1339b2497a78b33c0d9a517ab2` |
| Headed Firefox `process.log` | `6093b35902558f1a9bcaa016abd35a874d2330c1608b65e312e8d7bcf67a5b23` |
| Headed Firefox `display-receipt.json` | `fd2d3a11c0ed43388d300028615dc5f130558dde54dcfb1b57a631c6489ae99d` |

The [machine-readable local receipt](browser-scheduling-local-receipt.json)
retains this scope. Current-source hosted execution and later local attempts
must receive their own receipts; no previous failure is relabelled.

## Regression and integration boundaries

The focused [Node contracts](../../../tools/web/test_performance_lab_browser.mjs)
pass twelve cases: independent windows; inactive OFF-arm endpoints and bounded
input-status reads; bounded-tail disclosure; post-blockage
timer scheduling; unavailable/edge-clipped Long Tasks; source-clock deltas and
frozen endpoints; native-generation invalidation; optional claimant identity;
independent lossless actor lifetime; event/witness/two-RAF timing; interrupted input witnesses; and visibility,
overlap and disposal behavior. These execute deterministic clock/event controls,
not CyberSand physics or a graphical performance test.

The restored pre-actor checkpoint ran the actual Node test runner:
12 tests passed. `node --check` accepted the runner and Python compiled the
wrapper. A temporary outage had required reconstruction from the published
`f70455b5` files in an isolated JavaScript context; that shim result was never
treated as a Node/browser pass. Restored files and original failed-run receipts
were re-read before that check. No failed attempt was promoted to a
completed benchmark by the recovery.

The tools are independently consumable by WEB-RENAISSANCE-002. Their default
product overhead is zero because the browser bootstrap is injected only by the
lab runner. The native pool instrumentation in the adjacent lab lane supplies
worker dispatch/task/wait spans when explicitly compiled; elapsed spans still
include preemption and do not become CPU utilization merely because they overlap.

There is no scheduling-default promotion from this lane. The inherited Web
owner remains synchronous, and the existing 1/2/8 catch-up choices retain their
fixed quanta. A native tick already in progress remains atomic. Maximum browser
uninterrupted work cannot be bounded below that atomic tick without a different
owner contract, which this mission does not select.
