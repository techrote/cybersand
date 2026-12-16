---
title: Web worker profiles and reference tests
document-kind: runbook
canonical-for: [web-worker-profiles, worker-reference-benchmark]
status: Current
scope: Current Web recovery delivery routing and historical controller worker, hosting, and reference-test records
last-reviewed: 2026-12-16
related-documents: [github-development-and-release.md, rapier-2d-migration-runbook.md, ../architecture/simulation-tick-and-threading.md, ../reference/configuration-reference.md, ../reference/validation-evidence.md]
---

# Web worker profiles and reference tests

**Post976 recovery:** the [current-source Web renaissance](web-desktop-post976-001.md) starts from admitted main `521cf16d94e16e49811fd4707556b96fcc642c36`. Its source-built Compatibility/Threaded evaluator uses the current launcher and Workbench with explicit browser adapters. Actual current-source qualification and feature restrictions belong to that record. The first evaluator excludes Rapier; the earlier Rapier-assisted controller and local workspace commands below are retained historical interface context, not evidence of current browser support.

The [#1044 loader source join](web-cumulative-qualification-004.md#threaded-loader-batching-source-join--15-december-2026)
adds fail-closed batching of emitted Threaded JavaScript-import wrappers without
changing the 32/2 pool distinction or native worker policy. The transformed loader
and source/package identities are recorded explicitly. The [fresh source-built
checkpoint](web-cumulative-qualification-004.md#source-built-batching-checkpoint--15-december-2026)
passes the original Firefox Threaded startup/transfer probe, while ordinary
persistence and the original simultaneous-VM adversarial case remain failed.
Product HOLD remains; local predecessor diagnosis is retained separately.

**Historical controller reference:** compatibility Web uses one native cellular worker; optional threaded
Web uses the existing phased pool. Both synchronously finish a cellular tick in
Godot's `_physics_process`; Rapier stays on Godot main. Pthreads do not create
desktop-style asynchronous simulation/render ownership. That extension is
**Deferred**.

Source identity is in the [checkpoint](source-checkpoint-and-recovery.md), dated
native/browser evidence in the [validation ledger](../reference/validation-evidence.md),
and historical timing/failure records in the
[performance archive](../audits/2026-09-08-performance-history.md).

The [16 December offscreen frame-commit follow-up](web-cumulative-qualification-004.md#offscreen-frame-commit-follow-up--16-december-2026)
records Chromium query synchronization evidence, a bounded emitted-loader candidate
and separate real WebGL pixel/state controls. Full browser qualification and
product HOLD remain; no admission or shared-VM mode change follows.
The separate [pointer-ready entry wait](web-cumulative-qualification-004.md#pointer-ready-launcher-acknowledgement--16-december-2026)
adds UI acknowledgement within existing bounds; its focused controls do not
reclassify prior hosted failures.
The [Web save-receipt investigation](web-cumulative-qualification-004.md#browser-save-receipt-interception--16-december-2026)
records an eight-case focused persistence pass and the confirmed transient
filesystem-receipt interception of Play/Pause. Web omits that desktop path UI;
the authored file/download, native owners and original resume gate remain.
The [command-query and persistent first-draw correction](web-cumulative-qualification-004.md#command-query-retention-and-persistent-first-draw--16-december-2026)
retains the 39/44 full-matrix failure, rejects the cached query after native-identical
competing-context controls, and delays only initial Web persistent-world visibility
until profile cleanup. Fresh complete qualification remains required.

## Current recovery delivery

The [15 December refinement/Web reconciliation](web-cumulative-qualification-004.md#local-refinement-and-web-reconciliation--15-december-2026)
preserves both source lines without transferring predecessor qualification.
Browser Compatibility and Threaded keep separate three-area checkpoint defaults;
seven-area expedition remains desktop-only. Existing browser runtime failures,
resulting-source gates and explicit hosting HOLD remain in force.

Use the [Web/Desktop renaissance runbook](web-desktop-post976-001.md#build-evaluate-and-prepare-a-host)
for current source builds, exact dependency pins, portable Windows/Python preview
launchers, feature restrictions and source-bound qualification results. Its
cellular-only evaluator builds the current native World and excludes Rapier.

The sections below describe the earlier Rapier-assisted controller and owner
workspace. Their commands, output paths, Performance menu and parity URL are
historical interface records; they do not establish current evaluator support.

## Historical controller profiles

The earlier build staged the native solver, assets and Web controller with
matching thread/no-thread Godot templates and Rapier WASM. Its native
[World constructor](../../godot/native_extension/cyber_native_cell_world.cpp)
resolved worker policy at world construction.

| Profile | Cellular workers | Output | Ownership |
|---|---|---|---|
| Compatibility, default | Forced 1 | `source/build/web` | Synchronous Godot callback |
| Threaded | Auto or explicit request | `source/build/web-threaded` | Same callback; phased jobs may run concurrently |

Auto chooses 2/4/6 at reported logical-thread thresholds 4 and 12, including two
when only one logical thread is reported. Exact settings, clamps, and the
32-prewarmed-pthread/two-Godot-worker distinction belong to
[configuration](../reference/configuration-reference.md#adapter-worker-policy).
Prewarmed spare threads support overlapping current/replacement/test worlds;
they are not all simulation workers.

Web diagnostics use `navigator.hardwareConcurrency` for the browser's reported
logical count; the no-thread C runtime's fixed 1 is not physical-core detection.
Neither Auto nor the reference benchmark tunes a running pool from timings.

## Historical workspace build and preview

These commands refer to the earlier `C:/kybersand` owner workspace. For the
current evaluator's source build and extracted-package launchers, use the
[current recovery instructions](web-desktop-post976-001.md#build-evaluate-and-prepare-a-host).

```powershell
.\dev.cmd web --profile threaded
.local/python/Scripts/python.exe source/tools/serve_web.py --directory source/build/web-threaded --port 8002 --open
```

While the preview server is running:

```powershell
.\dev.cmd http-smoke --profile threaded --url http://127.0.0.1:8002/
```

`dev.cmd web` builds compatibility. Use export-only only with a matching fresh
side module; successful packaging does not prove source-to-binary freshness.
The [build guide](github-development-and-release.md) owns exact dependency pins
and unresolved CI/toolchain drift. Native/Web generated bindings stay separate.

The supplied server sets COOP `same-origin`, COEP `require-corp`, appropriate
WASM MIME and no-cache behavior. Threaded hosting needs a secure context
(HTTPS or localhost) and cross-origin isolation. Serve the complete export,
including worker JavaScript, PCK, WASM, notices and manifest. HTTP/checksum
success is structural evidence; open the actual browser for execution.

Local delivery is a separate explicit workflow after acceptance:
`Deliver-Web.ps1 -Profile threaded` copies to `C:/cybersand/web-threaded`;
compatibility uses `C:/cybersand/web`. Documenting this command does not execute
delivery or remote publication.

<a id="reference-benchmark-and-parity-checks"></a>

## Historical controller benchmark and parity checks

The earlier controller's Web **Performance** panel provided:

- **Benchmark:** supported actual worker counts from requested 1, 2, 4, 6;
  deterministic 480×480 and 960×960 Sand/Water worlds; ten warmup ticks then
  120 measured ticks per case with deterministic replenishment.
- **Stress test:** Auto at 960×960, ten warmup then 600 measured ticks.
- **Cancel/Escape:** checked between ticks, with a two-minute case limit.
  A native tick already running must finish before cancellation.

[worker_benchmark.gd](../../godot/scripts/worker_benchmark.gd) uses temporary
worlds, restores the process worker setting, and compares final exported-level
hashes. Reports include requested/actual workers, mean/p95/max native time,
test frame intervals, moves, parallel phases, and level hash. Frame intervals
include test/UI scheduling, not normal gameplay rendering. Copy results selects
JSON and attempts clipboard copy; the last successful report is stored at
`user://last_worker_benchmark.json`.

Local commands use the same headless Godot fixture:

```powershell
.\dev.cmd benchmark
.\dev.cmd stress-test
```

Logs/reports go to `validation/local/<timestamp>/`. Compare native tick timings
with browser tick timings, not headless versus browser frame intervals.

The opt-in URL `?test=1&parity=1` additionally runs the one/four-worker
four-demo probe: 30 ticks each, 120 exported-level hashes. It is also
[test_web_worker_parity.gd](../../godot/tests/test_web_worker_parity.gd).
Neither this nor the performance hash comparison proves complete replay state,
Rapier trajectory equivalence, or all-platform equality.

## Historical acceptance and retained limits

The earlier acceptance procedure used the [local validation procedure](local-build-and-validation.md) and the
host guide at `C:/kybersand/docs/BROWSER_VALIDATION.md` to verify
both profiles: actual worker count, native exception rejection, render patches,
input/menu/pause/reset, level import and replacement-world lifecycle. Physics
Pit has separate [Rapier acceptance](rapier-2d-migration-runbook.md).

Historical tests exposed a stall with 12 prewarmed pthreads; a later four-worker
export used 24, and later Auto exports used 32. The preserved record does not
establish the minimum safe pool or robustness on every low-core device.
Retest replacement, import, benchmark cancellation, and pool release whenever
sizing changes. Browser/device coverage, complete replay, and production
frame-time thresholds remain incomplete.
