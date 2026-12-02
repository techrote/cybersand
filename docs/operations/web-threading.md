---
title: Web platform, worker profiles and browser qualification
document-kind: runbook
canonical-for: [web-worker-profiles, worker-reference-benchmark]
status: Current
scope: Compatibility/threaded Web build and hosting, fixed worker policy, synchronous ownership, and reference-test interpretation
last-reviewed: 2026-12-01
related-documents: [github-development-and-release.md, rapier-2d-migration-runbook.md, ../architecture/simulation-tick-and-threading.md, ../reference/configuration-reference.md, ../reference/validation-evidence.md]
---

# Web platform, worker profiles and browser qualification

**Current implementation, Draft/HOLD for owner browser acceptance:** both Web
profiles start the shared modern feature launcher and Workbench. Compatibility
uses one native cellular worker; threaded Web uses the existing phased pool.
`Main._physics_process()` grants one synchronous turn to the same
`CyberSimulationWorker` that owns desktop command processing, native cells,
replacement and immutable publication. Rapier stays on Godot main. A hold returns
to the browser instead of sleeping or spinning. Pthreads parallelize a native
tick; they do not create desktop-style asynchronous owner/render execution.

The [WEB-RENAISSANCE-001 handover](../../WEB-RENAISSANCE-001-HANDOVER.md) owns the
predecessor's exact admission baseline, delivery evidence and continuation tasks.
The [WEB-RENAISSANCE-002 handover](../../WEB-RENAISSANCE-002-HANDOVER.md)
records successor checkpoints without relabelling those original runtime bytes.
No export, native-only test or HTTP check establishes owner browser acceptance.

Source identity is in the [checkpoint](source-checkpoint-and-recovery.md), dated
native/browser evidence in the [validation ledger](../reference/validation-evidence.md),
and historical timing/failure records in the
[performance archive](../audits/2026-09-08-performance-history.md).

## Current profiles

[build_web.py](../../tools/build_web.py) stages the same native solver, assets,
shared launcher/autoload and application scripts with matching thread/no-thread Godot templates and Rapier
WASM. [CyberNativeCellWorld::create_world](../../godot/native_extension/cyber_native_cell_world.cpp)
resolves worker policy at world construction.

| Profile | Cellular workers | Output | Ownership |
|---|---|---|---|
| Compatibility, default | Forced 1 | `build/web` | Synchronous shared owner turn |
| Threaded | Auto or explicit request | `build/web-threaded` | Same owner turn; phased jobs may run concurrently |

Auto chooses 2/4/6 at reported logical-thread thresholds 4 and 12, including two
when only one logical thread is reported. Exact settings, clamps, and the
32-prewarmed-pthread/two-Godot-worker distinction belong to
[configuration](../reference/configuration-reference.md#adapter-worker-policy).
Prewarmed spare threads support overlapping current/replacement/test worlds;
they are not all simulation workers.

Web diagnostics use `navigator.hardwareConcurrency` for the browser's reported
logical count; the no-thread C runtime's fixed 1 is not physical-core detection.
Neither Auto nor the reference benchmark tunes a running pool from timings.

## Build and preview

From a source checkout on Linux, install the pinned build requirements into a
Python environment, then prepare the reusable toolchain cache:

```sh
python -m pip install --require-hashes -r tools/requirements-build.txt
python tools/web/prepare_toolchain.py --root /path/to/web-toolchain
source /path/to/web-toolchain/emsdk/emsdk_env.sh
python tools/build_web.py --profile compat \
  --cpp /path/to/web-toolchain/godot-cpp \
  --godot /path/to/web-toolchain/Godot_v4.7-stable_linux.x86_64 \
  --templates /path/to/web-toolchain/web-templates
python tools/serve_web.py --directory build/web --port 8002 --open
```

Use `--profile threaded` for `build/web-threaded`. Native Linux/Windows bindings
and Web bindings must use separate godot-cpp directories. The repository Web
workflow materializes the exact required LFS runtimes before editor import;
source-only users must also materialize their native editor and both Rapier Web
side modules. See the [local build guide](local-build-and-validation.md).

Package a sealed export for evaluation:

```sh
python tools/package_web.py --directory build/web \
  --output build/evaluators/CyberSand-Web-compat.zip
```

The ZIP includes all runtime files, checksums, notices, an evaluator manifest,
`Open CyberSand.cmd`, a dependency-free PowerShell preview server, a Python
preview server and owner instructions. Extract the entire ZIP. On Windows run
`Open CyberSand.cmd` from an ordinary Windows account; elsewhere run
`python3 serve_web.py --open`. The Windows preview uses bounded IPv4/IPv6
loopback sockets and built-in .NET, with no administrator setup, HTTP.sys URL
reservation or Python dependency. It keeps `http://localhost:8000/` unless an
explicit port is supplied. Opening `index.html` as a local file is unsupported.

The builder records native input digests and both profile and WASM identities.
`--export-only` refuses missing, stale or mismatched native build provenance.
`web-application-source.json` binds the staged scripts/data to actual Git HEAD,
tree and local changes. It is separate from an optional acquisition-base label.
`SHA256SUMS` seals the engine, PCK, native/Rapier modules and identity manifests.
Do not copy a receipt from an earlier export onto a newer artifact.

The supplied server sets COOP `same-origin`, COEP `require-corp`, CORP
`same-origin`, appropriate WASM MIME and no-cache behavior. Threaded hosting needs a secure context
(HTTPS or localhost) and cross-origin isolation. Serve the complete export,
including worker JavaScript, PCK, WASM, notices and manifest. HTTP/checksum
success is structural evidence; open the actual browser for execution.

For a static host, upload the complete export and configure those same headers
for HTML, JavaScript, WASM and PCK responses. Serve `.wasm` as
`application/wasm` and `.pck` as `application/octet-stream`. No server-side model
service, private credential or local filesystem mount is required. Standard
static hosts without configurable cross-origin isolation may only support the
compatibility profile; test the actual host rather than inferring support.

## Browser controls and portable recovery

The browser panel offers fullscreen, crisp or filtered canvas interpolation,
return to application focus, current origin, exact packaged source/native
declarations and a downloadable diagnostic JSON. Interpolation preserves Godot's
adaptive sizing, input coordinates and native state. The Web adapter releases
observed held keys and cancelled pointer buttons on canvas blur, after the scene
owner cancels gestures. Actual browser focus remains a qualification gate.

Storage status distinguishes unavailable, evictable and browser-protected
storage. Requesting persistence is a user gesture and may be refused; it is
not a checkpoint backup or atomic publication acknowledgement. Keep portable
downloads and the matching runtime. Mouse/keyboard are the qualified target;
touch editing remains limited. No service worker caches application files:
immutable version directories and whole-version hosting preserve clear identity.

Both extracted preview servers check SHA256SUMS and application/native/Rapier
identity before listening. A missing side module, changed file, malformed
declaration or mixed source fails with an instruction to re-extract the matching
evaluator. Python's copied verifier needs no repository and creates no unsealed
bytecode cache. Windows uses built-in PowerShell 5.1. The loopback server streams
sealed files through 64 KiB buffers, admits at most eight active clients, bounds
headers to 16 KiB and five seconds, and applies a 30-second network transfer-loop
deadline. Filesystem calls are separate from that network deadline. An idle
speculative browser connection does not serialize every other request. GET and
HEAD retain exact lengths, MIME, isolation and no-store headers; unsupported
methods and paths outside the sealed payload refuse. A busy port is reported;
the preview never silently changes the origin of persistent storage.

## Opt-in browser UX laboratory

[WEB-UX-EXPERIMENTS-001](../systems/web-ux-experiments.md) adds an experimental
`?web_ux=1` presentation shell over the WEB-RENAISSANCE-002 integration source.
Only that opt-in bootstrap uses a fixed 1280 × 800 backing surface with fit /
integer presentation; ordinary launch keeps the adaptive sizing described
above. The LAB adds explicit staged-file confirmation, read-only recovery
advice and bounded touch/share experiments while preserving existing import,
native identity and atomic storage ownership. It installs no service worker
and refuses an unverified controlling worker before LAB engine startup.
The guide owns controls and qualification boundaries; the linked research
record owns dated evidence. Draft/HOLD and selective adoption remain with
WEB-RENAISSANCE-002.

## Shared application and explicit browser capabilities

| Capability | Browser disposition | Contract |
|---|---|---|
| World, material IDs/laws, fixed native/Rapier steps and supported exact Water accounting | Supported | The native engine remains authoritative; Web presentation does not replace it. |
| Workbench, accepted generation, Material Audition, Architecture, Strata and physical specimens | Supported within their existing bounds | Shared validation, protected boundaries, native adoption and explicit size refusals remain. |
| Fullscreen, interpolation, pacing and storage status | Adapted | Browser controls expose presentation and scheduling choices; slower wall-clock progression is not a different simulation law. |
| Durable profiles and native checkpoint continuation | Adapted | Exclusive Web Lock ownership, atomic IndexedDB acknowledgement, generation checks and exact native identity remain required. |
| Authored starts, profiles, Art documents, captures and checkpoint files | Adapted | Browser downloads/imports replace unrestricted paths. A transient virtual file is not a durable save. |
| Offline Art examples | Supported | Local examples and explicit approved staging do not require a private model service. |
| External executables, unrestricted filesystem paths, private local services/credentials and desktop recording | Explicitly unavailable | The browser explains the limitation; controls do not promise a native service bridge. |
| Touch editing and installable offline caching | Limited / unavailable | Mouse and keyboard are qualified. No service worker or silent cached-runtime mixture is introduced. |
| Unaccepted portions of concurrent engine/product programmes | Held | This successor admits no unrelated Draft/HOLD branch. Features already accepted on main retain their existing capability contract. |

The initial Web Workbench is 512 × 512. Existing 1024/2048 choices remain
available; this does not alter the desktop default or the native material laws.
Painting, generation, material selection, physical actors and Strata use shared
application components. On a no-thread export, bounded private preparation jobs
run inline and preserve the same validation/adoption fences.

Web starts in the shared **Appearance · Efficient** mode. It retains material
IDs, catalogue colours, condition/program response, liquid coverage, contact
relief and exact picking, while omitting procedural surface finishes,
decorative particles and vapour history. Glow starts off and can be enabled
separately. **Detailed** restores the full current-material finish. The desktop
default remains Detailed. `?render_quality=detailed` and
`?render_quality=efficient` select a reproducible initial choice.

**Pacing · Responsive** allows two fixed physics catch-up callbacks between
display/input frames. **One step** allows one; **Maximum ticks** allows eight.
The native/Rapier time step is unchanged. Under load, fewer catch-up callbacks
improve opportunities to process input and display while game time may advance
more slowly than wall time. This is a visible scheduling choice, not a different
simulation law. Desktop owner scheduling remains unchanged.

`CyberWebFileTransfer` uses an explicit browser file chooser and download for
portable authored starts, audition profiles and supported Architecture/Strata
documents. Import bytes still pass their original format validators. A saved
authored start is not a complete dynamic replay. Browser `user://` belongs to
the origin; an IDBFS sync request by itself is not a durable acknowledgement.

Persistent-area profiles use a separate browser backend with an exclusive
origin-scoped Web Lock and generation compare-and-swap in IndexedDB. The
unchanged profile, envelope, native continuation and manifest validators run
before acceptance. Private staging copies are not saves: the shared controller
waits for the atomic transaction's `complete` event before acknowledging
publication. The backend requests strict transaction durability and refuses
unsupported storage or lock access. Closing a failed/quarantined session
discards unacknowledged staging, releases ownership and permits a fresh reopen
from the last acknowledged generation.

The browser backend admits at most 64 files, 64 MiB per file and 128 MiB per
profile. Changed files and deletions are transferred; unchanged immutable bytes
stay in the browser cache. Fresh-page reads use ArrayBuffers rather than a
base64 JSON copy of the entire profile. These bounds are separate from browser
quota, WASM memory capacity and native resident-world budgets. Origin storage
can still be cleared by browser settings; use portable downloads where the
format permits them. Current/Wave serialization admission remains native-owned:
the Web adapter does not turn a refused Wave physical continuation into an
approximate save.

Compatibility and threaded evaluators use distinct default persistent profile
names at the same origin, because the original native checkpoint validator binds
the exact runtime binary. The panel identifies the chosen Web profile. Reopen
the same evaluator at the same hostname and port to continue its saved world;
`localhost:8000` and `127.0.0.1:8000` are different browser storage origins.
An explicit `--persistent-profile=` override retains its existing meaning and
strict compatibility checks. Older mission checkpoints used the unqualified
`three-areas-v1` default; their data is retained at that original key and is not
silently migrated or replaced by the new profile defaults. Use the original
evaluator or an explicit matching profile override to inspect that checkpoint.

**Save & download checkpoint** first performs the ordinary acknowledged save
of every resident area and the game clock. It then copies the original current
and previous `.cypm` manifests and their referenced `.cypa` native envelopes into
a bounded `.cyspbackup` file. The complete transport is limited to 64 MiB; an
oversized download is refused while the acknowledged browser save is retained.
This transport contains evolved native state, unlike an authored starting layout.

From the launcher, **Open persistent checkpoint…** verifies the bounded header,
whole-file and per-entry checksums, exact runtime identity, original manifests,
native envelope metadata, references and complete byte inventory before staging
storage. There is no decompression or seed reconstruction. Import writes one
atomic new profile under a unique key; it never replaces the default or another
import. Native activation then runs through the ordinary validated owner restore
path. A missing imported profile refuses to regenerate seed data.

**Continue imported profile** reopens the latest imported copy for this browser,
origin and exact runtime. The ordinary **Persistent areas** entry still opens
the original default. A small localStorage bookmark selects that copy; it is not
authority or a checkpoint. If that bookmark is unavailable, the downloaded file
can be opened again as another independent copy. Keep the matching evaluator:
compatibility/threaded and changed native binaries are deliberately not
interchangeable. Profile-copy management and deletion remain browser-origin
storage operations; imported copies are not silently garbage-collected.

`goblin.html` is an explicit isolated developer entry. Its bootstrap binds
source/runtime identity and starts a fresh memory filesystem without ordinary
persistent profile access. Transcript/corpus downloads are user initiated.
Returning to the product reloads `index.html`; do not reuse the isolated VM as
a persistent session.

Native material compilation, external executables, desktop recording and
model-service/key controls are explicitly unavailable in the browser. The UI
explains those capabilities; it never substitutes script simulation when the
native extension is unavailable. Both Web appearance choices use the
source-bound bounded crossfade already established for ANGLE's compilation
constraints: the prior side of a temporal crossfade uses its base colour.
Detailed retains the full current-material finish. Desktop OpenGL Detailed
retains its original full crossfade.

## Permanent browser qualification

The GitHub-hosted [Web workflow](../../.github/workflows/web-demo.yml) builds both
profiles, packages each independently and runs actual Linux Chromium and headed
Windows Firefox against the extracted evaluators. Draft PRs remain Draft; the
predecessor integration branch push remains an explicit qualification trigger.
Successor pushes request the full matrix only when the head commit contains
`[web-qualify]`; ordinary incremental commits run a small actual-Windows preview
contract gate with explicitly synthetic transport fixtures. Its CI-only
[standard-user wrapper](../../tools/web/test_windows_standard_user.ps1) creates
one disposable ordinary Users account outside Administrators, grants only its
owned temporary directory, and copies the payload plus standalone harness.
Both the harness and actual preview process must have that exact SID and
non-elevated, non-administrator tokens. Complete multi-chunk WASM/PCK byte checks,
package refusals and account/directory cleanup remain required. The owner
launcher never provisions an account or changes machine permissions.
That fast synthetic gate does not replace actual extracted Godot evaluator checks. Manual dispatch
and a non-draft pull request retain the existing full qualification path. The separate
[toolchain workflow](../../.github/workflows/web-toolchain.yml) prewarms a
verified cache rather than publishing an expiring compiler artifact dependency.

The two Windows core jobs repeat the standard-user transport checks on the real
extracted evaluator. Their ordinary Firefox application route then uses
`--windows-preview` to load the private sealed copy through its bundled
PowerShell server. The browser integration run and standard-user token proof
have distinct receipts; browser success alone does not prove the account
privilege. Extended, performance and deliberately plain-host routes retain the
Python server. A startup refusal never silently falls back to another server.

Eleven native browser/diagnostic fixtures run independently before compatibility
packaging, retaining every original log. Any failed fixture still blocks that
package. The real 131-item OptionButton regression checks the ordinary popup
keyboard contract used by the composed large-world route; selected material,
painting/progression assertions and route budgets remain unchanged.

Four core browser/profile jobs are complemented by eighteen independent feature
jobs: Windows Firefox compatibility and Linux Chromium threaded each run
`tools`, `advanced-tools`, `envelopes`, `launcher-features`, `persistent-backup`,
`persistence-adversarial`, `engine-capture`, `wave-visual` and `browser-shell`. Each job retains original outcomes, screenshots,
harness sources and export seals even on failure. The authoring and focused capture/visual
routes explicitly omit duplicated core interaction; the separate core jobs
remain required. Both feature matrices allow four simultaneous jobs on independent hosted machines. A positive subset is not an aggregate pass.

The compatibility storage gates also execute `--engine-filesystem-probe` in
both browsers. That isolated real-engine regression deliberately reproduces the
old disposable-file IDBFS race, then checks eight MEMFS operations and exact
durable-file remount. It is not a gameplay or rendering test. Browser chooser
and transient download staging live outside `/userfs`; native persistent-area
acknowledgement still uses its separate atomic IndexedDB protocol.

For local execution:

```sh
npm ci --prefix tools/web
npm exec --prefix tools/web playwright install chromium firefox
python tools/web_browser_smoke.py --directory build/web --browser chromium \
  --output /path/to/new-evidence-directory --timeout-seconds 600
python tools/web_browser_smoke.py --directory build/web --browser firefox \
  --headed --output /path/to/new-firefox-evidence-directory --timeout-seconds 600
python tools/web_browser_smoke.py --directory build/web --browser firefox \
  --headed --skip-native-probe --scenario persistence \
  --output /path/to/new-persistence-evidence --timeout-seconds 900
python tools/web_browser_smoke.py --directory build/web --browser firefox \
  --headed --skip-native-probe --scenario tools \
  --output /path/to/new-tools-evidence --timeout-seconds 900
```

The server and browser are children of one invocation. Reports retain source
identity, browser/host version, native backend, worker policy, screenshots,
console errors and ordinary pointer/keyboard interactions. `?web_test=1` enables
read-only control geometry and observations; it constructs no qualification
Worlds and supplies no privileged gameplay mutation API. The separate
`?web_native_test=1` probe checks copied Current/Wave state, import refusal,
pool lifecycle and real Rapier stepping. The harness requests it by default;
`--skip-native-probe` explicitly records omission and permits ordinary startup
measurement. Warm reloads omit private probes. Optional `--residency-probe` and
`--memory-probe` exercise private RAMCACHE and 512/1024/2048 Current/Wave owners;
those results are correctness/memory evidence, not ordinary gameplay timings.
Normal browser qualification additionally requires painting, native progression
and navigation. `--observe-only` is explicitly diagnostic, never a full pass.
`--skip-core-interaction` is limited to focused advanced-feature debugging and
records the omitted ordinary interaction scope; it is not a full core pass.

`--scenario persistence-adversarial` exercises two ordinary application VMs on
one origin. The contender must report the held profile without adopting or
regenerating any area. The first owner must retain its paused state and remain
able to advance/save. Only after ordinary Save & Menu releases ownership may
Retry safely restore the last acknowledged native checkpoint identities. This
route changes product state through visible controls; it does not modify
IndexedDB, lock state or native authority through test hooks.

`--scenario persistent-backup` uses the ordinary download/file-picker route to
refuse a corrupt native archive, restore an exact independent copy, advance and
save it, resume it in a fresh VM, and verify the original profile is retained.
The optional focused `materials` and `engine-capture` routes reuse their full
feature assertions with explicit scope; they do not establish a complete core
or modern-tools pass.

For an owner-created performance report, start ordinary Workbench Play, open
**Engine Lab**, run the ten-second capture and select **Download latest capture**.
A completed pose trace uses the same download control. The original report
contains measured clock deltas and bounded packaged source/native identity
declarations. Those declarations do not independently hash the executing module
or turn a dirty-source run into clean-source qualification. Retain the matching
`build-info.json`, evaluator and original report. Downloads are user initiated;
no model-service credentials or telemetry upload is involved.

The WEB-RENAISSANCE-002 successor gives both Engine Lab captures an explicit
monotonic ten-second deadline. Completion happens on the first available Lab
callback at or after that deadline, even while simulation is paused or the Lab
window is hidden. The original native/Rapier sample differences remain intact;
the additional `capture_clock` receipt distinguishes wall elapsed time, supplied
process delta, callback count and deadline lateness. Closing the Lab keeps a
capture running; F2/session retirement cancels an unfinished clock capture and
finalizes an active pose trace with an explicit early-termination reason.
Stopping and restarting a trace cannot inherit an earlier timer. This changes
diagnostic timing only, with no native or Rapier quantum change. The
[controlled-clock regression](../../godot/tests/test_engine_lab_capture_clock.gd)
executes the real Lab state machine and pose writer; browser execution and
physical-owner evaluation remain separate gates. The predecessor's failed
Chromium capture remains historical failed evidence.

Read `window.cybersand` for bounded telemetry. Observation publication follows
a 500 ms monotonic wall deadline, on the first available callback, without a
catch-up burst after a background-tab gap. `wall_frame_intervals_ms` measures
actual observer callback spacing; the retained `frame_intervals_ms` field still
contains supplied, potentially capped `_process(delta)` values. The two bounded
600-sample histories are distinct. The observation clock also records completed
sampling/serialization cost so diagnostic overhead is visible.

Native tick, full synchronous owner turn, snapshot/copy, upload submission,
Rapier and Main process costs are reported separately. Last-completed phases may
overlap or have different ages and must not be summed into a synthetic frame.
This instrumentation does not change pacing defaults, worker policy or fixed
simulation quanta. Browser animation-frame intervals, JavaScript heap and
allocated WASM linear capacity have different scopes. Capacity is not live native allocation
or process RSS; RAF is not GPU completion. Pointer timings retain their exact
observation scope: a whole-gesture upper bound, and a short-click upper bound
to a submitted material revision followed by two RAF callbacks. The observer's
500 ms sampling interval remains part of those upper bounds. Hosted
software GPU results are not the owner's physical Windows/Firefox acceptance.

The dedicated `--scenario performance --skip-native-probe --skip-core-interaction`
route first completes isolated private native reference Worlds in the launcher,
then measures ordinary Workbench pacing from identical downloaded/imported
authored starts. It has explicit 720-second reference and 360-second application
phase budgets inside a 1,350-second route budget. Existing feature-route budgets
are unchanged. Warm reload removes the private performance query.

Threaded reference requests 1/2/4/6/Auto workers; compatibility requests one.
Each admitted 480/960 case uses ten warmup and 120 measured ticks. Raw native
samples, actual task claimants, separate export/hash time and terminal authored
level hashes are retained. Claimants do not establish simultaneous occupancy.
Pacing comparisons preserve fixed quanta and distinguish completed semantic work
from wall time and process/presentation opportunities. Both profiles run
sequentially on each hosted machine; this is not physical owner acceptance.

The observer caches property names with weak scene ownership and invalidation on
schema/script changes, while reading values fresh. Control transforms and list
paths are reused only within one traversal. The paired legacy-collector fixture
compares exact ordered output, real input and elapsed costs; timing improvements
must be reported with their instrumentation scope.

## Reference benchmark and parity checks

The retained historical `web_main.tscn` / `web_demo_controller.gd` apparatus has
a **Performance** menu. It is not the modern application's default launcher:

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

## Acceptance and unresolved limits

Use the [local validation procedure](local-build-and-validation.md), the
evaluator's `OWNER-TESTING.txt` and the
[successor handover](../../WEB-RENAISSANCE-002-HANDOVER.md), then verify
both profiles: actual worker count, native exception rejection, render patches,
input/menu/pause/reset, level import and replacement-world lifecycle. Physics
Pit has separate [Rapier acceptance](rapier-2d-migration-runbook.md).

Historical tests exposed a stall with 12 prewarmed pthreads; a later four-worker
export used 24, and current Auto exports use 32. The preserved record does not
establish the minimum safe pool or robustness on every low-core device.
The mission's six-worker residency probe observed a safe temporary increase to
33 browser Worker objects while validating/restoring a private continuation
alongside two resident owners. A prewarmed/cached Worker count is not the number
of actively owned native simulation threads. Preserve the separate pool and
native-owner observations when checking lifecycle.
Retest replacement, import, benchmark cancellation, and pool release whenever
sizing changes. Browser/device coverage, complete replay, and production
frame-time thresholds remain incomplete.

## Bounded Web generator previews

Both Web profiles repeat existing private preview units under an 8 ms soft
scheduling budget, at most 32 units and 65,536 requested cells per callback.
Native calls and final hash/texture creation remain atomic. Phase, attempt,
cancellation and source-attestation fences are preserved. Desktop retains one
generation unit and 8,192 colour cells per callback. The native test override
exercises the browser policy.

The build executes `godot/tests/test_web_generator_preview_budget.gd`, retaining
its original log. It checks exact native materials, receipts, provenance and
colour raster, cancellation, explicit proposal restore, semantic bounds and
maximum/oversized chunks. Actual browser preview/install acceptance remains the
tools route. Final evaluator identities and evidence are linked from the
[successor handover](../../WEB-RENAISSANCE-002-HANDOVER.md). Do not combine PCK, JavaScript,
native modules or manifests from different exports. The read-only delivery
evidence collector preserves original hosted results without rebuilding the app.
