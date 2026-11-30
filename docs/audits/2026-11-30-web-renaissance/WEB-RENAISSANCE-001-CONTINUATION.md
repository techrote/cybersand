---
title: WEB-RENAISSANCE-001 executable continuation backlog
status: Current
document-kind: guide
scope: Independently executable corrective tasks, reproductions, evidence boundaries and acceptance criteria
canonical-for: []
last-reviewed: 2026-11-30
related-documents: [WEB-RENAISSANCE-001-HANDOVER.md, docs/operations/web-threading.md, docs/audits/2026-11-30-web-renaissance/browser-modern-tools.md, docs/audits/2026-11-30-web-renaissance/browser-remote-qualification.md, docs/audits/2026-11-30-web-renaissance/browser-preview-budget-final-native.md]
---

# WEB-RENAISSANCE-001 continuation

**Draft/HOLD remains in force until owner browser evaluation and explicit acceptance.**
Use the current published integration head and matching exports. The
[handover](../../../WEB-RENAISSANCE-001-HANDOVER.md) and final CI receipts determine
the delivered source; historical evidence must not be relabeled as a
qualification of a later commit.

## Closing status

Final `dd352f7` qualification is terminal: 23 jobs, 20 successful and three Chromium extended failures. Both builds, all four core browser/profile jobs, native parity and all eight Windows Firefox compatibility feature routes passed. Chromium threaded also passed launcher, envelopes, native backup, two-tab persistence and paused Wave visibility. Windows EngineCapture is complete; Chromium EngineCapture activated but did not finish before its wait. A separate [focused Chromium Material Audition replay](https://github.com/techrote/cybersand/actions/runs/46449949730) **passed all 22 checks** against the unchanged sealed dd352 threaded evaluator, using harness commit `6a7d4a5`. It completed native Apply, original profile download, Reset, private import, explicit native reapply, navigation and warm reload. The stable-geometry correction first reveals the action by ordinary scrolling, then makes one pointer activation. The original full-tools failure and first focused replay failure remain failed; this pass does not qualify the omitted generator/Strata combined lifecycle. The full Chromium tools and advanced-tools failures remain original failed routes. The [terminal evidence bundle](https://github.com/techrote/cybersand/actions/runs/46450162213/artifacts/15394490535) retains all 41 reports and both sealed evaluators. Read the preserved historical reproductions below in their exact source scope.

## Contents

- [P0-A: Execution and evidence custody](#p0-a-execution-and-evidence-custody) — preserve the recovered local originals and terminal exact-source evidence.
- [P0-B: Chromium modern tools and Material Audition](#p0-b-chromium-modern-tools-and-material-audition) — verify bounded native preview and complete the unchanged profile lifecycle.
- [P0-C: Engine Lab capture lifecycle](#p0-c-engine-lab-capture-lifecycle) — resolve Chromium capture completion after confirmed activation; final Firefox lifecycle passed.
- [P0-D: Paused Wave visual confirmation](#p0-d-paused-wave-visual-confirmation) — closed on both final targets; retain the passed authority and pixel regression.
- [P1-A: Dense 2048 responsiveness](#p1-a-dense-2048-responsiveness) — identify the actual blocker and qualify bounded or asynchronous ownership where useful.
- [P1-B: Art capability boundaries](#p1-b-art-capability-boundaries) — extend local authoring coverage while keeping model credentials and held donors controlled.
- [P1-C: Profile-version continuation](#p1-c-profile-version-continuation) — test upgrades and informative refusal for distinct material/native formats.
- [Admission gate: ObjectShard and held integrations](#admission-gate-objectshard-and-held-integrations) — reconcile live accepted main before admitting new subsystems.

## Working commands

Start in a clean checkout or isolated worktree. Follow
[Web operations](../../operations/web-threading.md) and
[local validation](../../operations/local-build-and-validation.md);
`third_party/web-toolchain.lock.json` records pinned identities.
Use the normal builder so its source checks remain active.

```sh
python3 tools/build_web.py --profile compat --cpp "$GODOT_CPP_ROOT" \
  --godot "$GODOT_BIN" --templates "$WEB_TEMPLATE_ROOT"
python3 tools/build_web.py --profile threaded --cpp "$GODOT_CPP_ROOT" \
  --godot "$GODOT_BIN" --templates "$WEB_TEMPLATE_ROOT"
```

Run browser scenarios serially for performance measurements, using fresh output
directories. The wrapper retains served manifests, checksum seals, loaded harness,
original downloads, images and complete errors. Headed Firefox needs a working
display. Windows Firefox is the owner's priority; Chromium is an independent
implementation target. The explicit skip flags below isolate a correction.
Final qualification must also retain full ordinary core/lifecycle coverage.

## P0-A: Execution and evidence custody

**Closing evidence:** Execution access returned during delivery closure. Original reports retained under `validation/local/web-renaissance/browser/` were recovered and rehashed without rerunning browsers. Historical `/tmp` paths are not durable. The final hosted collector independently sealed both evaluators and all 41 reports after the run completed. Earlier claims of inaccessible local evidence describe the outage interval, not permanent loss.

**Problem.** The shared execution workspace became unavailable late in the mission.
A local Material Audition run reported Chromium `Target crashed`; Firefox
reload subsequently lost a content process, including a reported SIGKILL.
Host `/tmp` was RAM-backed with about 3.2 GiB of task-owned files. Resource
pressure is a lead, not a proven root cause. No native semantic or page error
explained the process deaths.

**Files:** `tools/web_browser_smoke.py`, `tools/web/browser_smoke.mjs`,
`tools/build_web.py`, retained build/evidence manifests.

**Work:** Provision the pinned tools on persistent disk with sufficient capacity.
Record browser/renderer, process crash/disconnect/exit events, launch stderr,
available memory and concurrent activity. Recover GitHub artifacts before
rerunning, and preserve failed originals unchanged.

**Custody:** Committed receipts/images and downloadable GitHub artifacts exist
independently of the session. Earlier `/tmp` and `validation/local` paths identify
where originals were written; their present availability was not verified after
the workspace failed. Do not represent a reconstructed summary as an original.
The initial recovered preview product matched its pre-failure SHA-256:
`b64564c2cf4518671ee760bb0a415e36cdf4ba27eb20b023cb0048ecdb0a2c6d`,
36,003 bytes. It initially selected compatibility-only batching. The subsequent
one-expression correction explicitly enables both Web profiles and is a new
source revision. The reconstructed test was not independently hash-matched to its lost local
original. Fresh hosted native CI subsequently executed it successfully on the
corrected final source: job 141927165908 reported 65 checks/zero failures at
14:42:14 UTC. This is new execution evidence, not relabeled local evidence.

**Acceptance:** Both browser families remain alive through launch, F2 teardown
and warm reload, with original errors retained. Resource attribution requires
process/host evidence or controlled repetition, not WASM capacity alone.
Recovered artifacts match recorded digests; unavailable originals stay marked
unavailable and are replaced only by separately identified fresh runs.

## P0-B: Chromium modern tools and Material Audition

**Files:** `godot/scripts/workbench_generator_dialog.gd`,
`godot/scripts/web_execution_policy.gd`,
`godot/tests/test_web_generator_preview_budget.gd`,
`godot/tests/test_web_owner_generation.gd`,
`godot/scripts/material_audition_controller.gd`,
`tools/web/modern_feature_scenarios.mjs`, `tools/web/browser_smoke.mjs`.

The ddc922c Chromium tools run completed a verified GEN-007 512 preview in
93.88 seconds, just beyond the generic 90-second test deadline. Its final
image had an enabled Install button; subsequent installation was not exercised.
GitHub run `46431719671`, job `141894688567`, artifact `15386815354`;
ZIP SHA-256:
`7c4264de259829fdfc38c32de64dbc029c9bb973fdcf3d11bcfbc1c52e052fa2`.
See [correction evidence](browser-preview-budget-final-native.md).

The correction repeats private native units under a soft 8 ms budget, at most
32 iterations/65,536 requested cells per callback; color units contain 1,024
cells. Existing native calls and final digest/texture creation remain atomic.
The final condition must be `OS.has_feature("web") or WebPolicy.inline_jobs()`:
`inline_jobs()` alone intentionally excludes threaded Web, while this dialog's
own preview remains synchronous in both profiles. Desktop budgets, phase stops,
cancellation and source attestation are preserved. The recorded native control
passed 65 checks, including maximum 256 chunk progress and oversized-unit refusal;
final-source Firefox and Chromium routes subsequently completed GEN installation and native progression. Read their original timing fields for latency; the remaining Chromium full-route failure is Material Audition, not unqualified generator execution.

```sh
"$GODOT_BIN" --headless --path godot \
  --script res://tests/test_web_generator_preview_budget.gd
"$GODOT_BIN" --headless --path godot \
  --script res://tests/test_web_owner_generation.gd
python3 tools/web_browser_smoke.py --directory build/web-threaded \
  --browser chromium --scenario tools --render-quality efficient \
  --skip-native-probe --skip-core-interaction \
  --output validation/local/threaded-tools-correction --timeout-seconds 1200
python3 tools/web_browser_smoke.py --directory build/web-threaded \
  --browser chromium --scenario materials --render-quality efficient \
  --skip-native-probe --skip-core-interaction \
  --output validation/local/threaded-materials-correction --timeout-seconds 600
```

The clean995 local materials run passed 18 checks through ordinary typing,
native density Apply, original runtime-bound profile download, Reset and private
draft import. Chromium then died before re-Apply, with no final screenshot.
Original report SHA-256:
`9a12d576bdf63306b1b24977e7a0808dddbadab9ffe72c81325bcad294b17004`;
historical directory `/tmp/web-materials-chromium-threaded-01`.
The earlier canvas text-entry problem was already corrected with ordinary
`keyboard.type`; this crash is separate.

**Acceptance:** Complete native preview, source-qualified install/progression,
Strata edit/restore and modern live/consumed/presented actor movement. Audition
must change the same native World, download the original profile, Reset,
import without applying, explicitly reapply, navigate and reload. Record preview
latency and cancellation response. Preserve source, authority and lifecycle
assertions; a longer timeout or partial positives do not close a crash.

## P0-C: Engine Lab capture lifecycle

**Current task:** Final `dd352f7` Windows Firefox compatibility completed all 18 checks: original downloads, native/physical counters, source identity, F2 and warm reload. Final Chromium threaded job `141929047716` failed after nine startup checks while waiting 90 seconds for Download latest capture. Original report SHA-256 `07ed87fc748c47d341130c41202e8206dee8a30f25ab4ac37c6bd8d385f4eeff` and artifact `15393426766` show **Recording ten seconds...**, proving activation. At failure, native and physical tick were 285, the native World remained healthy, and a normal finite-canvas edge guard had paused/suspended the Midge at y=511.6688. No capture-download/counter/identity assertions were reached. Investigate capture timing/completion and this finite-edge lifecycle using monotonic wall-clock measurements. Original observations span 110.19872 seconds of monotonic uptime and 347 process callbacks, but only 11.55161 seconds of accumulated `_process(delta)` (33.29 ms per callback versus about 317.58 ms of wall time). The later failure PNG shows normal FPS status after the JSON's recording status, consistent with delayed completion. Both `start_benchmark` and `start_pose_trace` await the default `create_timer(BENCH_SECONDS)`. In pinned Godot `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`, the default SceneTree timer consumes the process delta after excess physics-step time is removed. That is a clock-contract mismatch for a real-clock capture under slow rendering. Exact timer start/time-left was not recorded, so delayed completion is a supported explanation rather than a fully instrumented causal replay. Finite-edge suspension must remain intact; do not call this a missed click or increase the wait to hide it.

**Minimal corrective work:** Give both diagnostic capture durations a wall-clock owner. A candidate is `create_timer(BENCH_SECONDS, true, false, true)`, whose pinned Godot implementation uses the pre-cap process step; verify against `Time.get_ticks_usec()` and use an explicit monotonic deadline if necessary. Preserve original sample counters, duplicate-capture and teardown guards. At 1–3 rendered frames/s with Responsive 1/2, completion must occur on the first available frame after ten wall seconds for both clock and pose captures. Exercise explicit pause, finite-edge suspension, F2/close during capture, original downloads and warm reload. Record monotonic start/end, accumulated engine delta and timer time-left. Native/Rapier fixed quanta and safety guards must not change.

```sh
python3 tools/web_browser_smoke.py --directory build/web-threaded --browser chromium \
  --scenario engine-capture --render-quality efficient \
  --skip-native-probe --skip-core-interaction \
  --output validation/local/chromium-engine-capture-lifecycle --timeout-seconds 600
```

The following earlier Firefox crash is retained as historical evidence; its lifecycle is now passed on final Windows Firefox.

**Files:** `godot/scripts/workbench_engine_lab.gd`,
`godot/scripts/web_capture_identity.gd`,
`godot/tests/test_web_capture_identity.gd`,
`tools/web/modern_feature_scenarios.mjs`, `tools/web/browser_smoke.mjs`.

The first actual Firefox capture route completed 15 positive checks: original
download, native/Rapier counters, declared source identity, same actor/World,
focused-window F2 and session closure. Subsequent warm reload lost the browser,
so the whole run remains failed. The 4,326-byte JSON had SHA-256
`d710ae67d77acd35dfa6ca02048908dcb6e42a560fe24e61d2164f6e771eb1ed`
and recorded 207 native ticks/207 Rapier steps. Original full-report SHA-256:
`c5c82c909d42d072a396c5b4e4be03408fd682c74c29a70653cc9d78c7260f6c`;
historical directory `/tmp/web-engine-capture-firefox-compat-01`.

```sh
python3 tools/web_browser_smoke.py --directory build/web --browser firefox \
  --headed --scenario engine-capture --render-quality efficient \
  --skip-native-probe --skip-core-interaction \
  --output validation/local/engine-capture-lifecycle --timeout-seconds 600
```

**Acceptance:** Download through the actual enabled Download latest capture
button. Validate original `engine-lab-001-actual-clock-v1` counters and same
World/actor; retain separate application and native WASM identities. The WASM
hash is the side-module hash, not the provenance JSON file hash. Complete
navigation/reload without a crash or unexplained engine error. This qualifies
diagnostic transport/counters, not owner hardware performance.

## P0-D: Paused Wave visual confirmation

**Closed on final `dd352f7`:** Windows Firefox compatibility and Linux Chromium threaded each passed all 18 checks, including real Water input, native progression/conservation, unchanged paused authority across Free to Overview, retained-Water pixels, navigation and warm reload. Original artifacts are `15391192633` and `15393936253`, included in the terminal evidence bundle. Keep this route as permanent regression coverage. This does not prove the cause of the earlier source-specific Free-camera image below.

**Files:** `tools/web/modern_feature_scenarios.mjs` exports
`runWaveVisualScenario`; wiring belongs to `tools/web/browser_smoke.mjs` and
`tools/web_browser_smoke.py`. Camera/presentation investigation belongs to
`godot/scripts/main.gd` and `godot/scripts/shared_workbench.gd`.

The 40-check advanced Firefox route proved ordinary Water brush and native
Wave progression/conservation. The painted image visibly contains Water; a
later Free-camera image is blank while native Water remains. The 512 World had
1,897 painted Water cells and 483,735 units; after 66 ticks it had 1,985 cells,
the same quantity and advanced render/native revisions. The shared Free view
starts at 480×270, making Water below the crop plausible. Spatial Water bounds
were not captured, so that explanation is unproven.

Historically, at published 7af the focused function existed without its
CLI/import/dispatch hook. The final dd352 source includes that wiring, and both
actual routes passed. Keep explicit skip-core scope and unknown-scenario refusal;
never mistake a default route for focused Wave qualification.

```sh
python3 tools/web_browser_smoke.py --help
python3 tools/web_browser_smoke.py --directory build/web --browser firefox \
  --headed --scenario wave-visual --render-quality efficient \
  --skip-native-probe --skip-core-interaction \
  --output validation/local/wave-paused-overview --timeout-seconds 600
```

**Acceptance:** Use ordinary Water Lab Wave Flow Apply and a real Water brush.
After at least 66 native ticks, pause and capture Free camera. Select Overview
through the actual dropdown and capture the full World with the pointer outside.
Native generation, tick, simulation revision and Water quantity must stay
identical across this camera-only comparison. Full World must visibly contain
retained Water; retain original PNGs and pixel/authority receipt. If Overview
is also blank, investigate viewport, upload generation/serial and presentation
data and fix the actual defect. Do not repaint or advance to hide it.
Original advanced report SHA-256:
`c9592f368ec8793bb96df9055e87508adab17da68d63c7659b80b11c20eb5963`;
historical directory `/tmp/web-advanced-tools-firefox-compat-02`.

## P1-A: Dense 2048 responsiveness

**Files:** `godot/scripts/simulation_worker.gd`,
`godot/scripts/main.gd`, `godot/scripts/physical_actor_session.gd`,
`godot/scripts/workbench_generator_dialog.gd`,
`godot/scripts/web_platform.gd`, and
`tools/web/modern_feature_scenarios.mjs` (`runWorldEnvelopeScenarios`).

The ordinary Firefox envelope route passed 19 checks: real 1024/2048 native
installation, rendered terrain, a 5,043-cell 2048 brush and 58 subsequent ticks.
Dense 2048 compatibility was correctness-only: approximately 1.595 seconds per
native turn, 0.51 TPS, 1 presentation FPS and 860 MB allocated WASM capacity.
These software-host observations are not physical-owner limits.
See [envelope evidence](browser-remote-qualification.md#local-performance-and-process-failures).

```sh
python3 tools/web_browser_smoke.py --directory build/web --browser firefox \
  --headed --scenario envelopes --render-quality efficient \
  --skip-native-probe --skip-core-interaction \
  --output validation/local/envelopes-compat-before --timeout-seconds 1200
python3 tools/web_browser_smoke.py --directory build/web-threaded \
  --browser chromium --scenario envelopes --render-quality efficient \
  --skip-native-probe --skip-core-interaction \
  --output validation/local/envelopes-threaded-before --timeout-seconds 1200
```

Use **strata-natural** for the ordinary 2048 recipe. GEN-007 Deepworks has
bounded 1024 semantic-plan coverage and must continue refusing an out-of-bounds
2048 request. Do not enlarge that source by relabeling its receipts.

**Work:** Separate native turn duration, render callbacks, renderer cost and
observed input latency. Preserve 512 as the practical default. Investigate an
asynchronous threaded owner only when measurements show owner blocking is
material; an engine GL proxy/render bottleneck needs a different correction.
Reuse shared owner semantics and bound publication/input queues. Keep profile
capability differences explicit. A new owner mode needs actual browser evidence,
with native forced-policy controls as a prerequisite.

**Acceptance:** Compare the same source/seed/material counts on a fixed host,
without overlapping heavy work. Retain native correctness, Water quantity,
physical/published actor authority, source hashes, cancellation, transitions,
persistence and worker retirement. Publish cold/warm startup, native TPS,
presentation FPS/frame tails, brush-to-observed-display latency, allocated WASM
capacity and workers separately. Improvement must reduce the measured blocking
cause without dropping ticks, paints or authoritative state. Keep 2048 marked
performance-limited until the owner's hardware/browser budget is evaluated.

## P1-B: Art capability boundaries

**Files:** `godot/scripts/art_batch_panel.gd`,
`godot/scripts/art_collaboration_session.gd`,
`godot/scripts/web_capabilities.gd`, `godot/scripts/web_file_transfer.gd`,
`godot/scripts/feature_navigation.gd`, and
`tools/web/modern_feature_scenarios.mjs`.

The complete advanced route passed 40 checks with actual three-style Gentek
composition, native Architecture preview/approval/session roundtrip, Wave,
Ambient handoff and local Art. Direct JSON drawing changed 8,633 cells; an
approved offline Art stage changed 4,903 of 4,933 checked cells. Original
redacted traffic contained 27 events and no provider request.
See [advanced evidence](browser-remote-qualification.md#extended-actual-browser-coverage).
The earlier 36-positive route remains failed for Traffic F2 and a real IDBFS
scratch deletion race. The corrected route closes those specific failures.

```sh
python3 tools/web_browser_smoke.py --directory build/web --browser firefox \
  --headed --scenario advanced-tools --render-quality efficient \
  --skip-native-probe --skip-core-interaction \
  --output validation/local/advanced-art-recheck --timeout-seconds 1200
```

**Work and acceptance:** Exercise additional representative local stages,
cancellation and imported historical sessions using the shared UI. Preview
must make zero native writes; execution needs a separate approval and
authoritative readback. Downloads stay original/redacted and temporary browser
files stay outside durable IDBFS. Focused child-window F2 must reach the existing
navigation owner. Provider-backed modes remain unavailable without a separately
designed/authenticated service boundary; no private credential may be embedded
in JavaScript/PCK or inferred from a desktop environment. A loaded panel or
offline example does not establish model-service or all-Art parity. Do not
incorporate held Art Workflow 003 merely to complete this task.

## P1-C: Profile-version continuation

**Files:** `godot/scripts/material_audition_controller.gd`,
`godot/scripts/web_capture_identity.gd`,
`godot/scripts/persistent_area_store.gd`,
`godot/scripts/persistent_areas_controller.gd`,
`godot/scripts/web_persistent_storage.gd`,
`godot/scripts/web_profile_archive.gd`,
`tools/web/persistent_backup_scenarios.mjs`, and the native checkpoint validator.

Two independent contracts need coverage. Material Audition profiles currently
require `web-native-wasm-sha256:<profile>:<hash>`; application-only changes
with identical native bytes differ from a new native module. Persistent area
records separately retain native format/hash versions, policy, physics, authored
source, completed ticks and strict native checkpoint bytes. Default compatibility/
threaded browser namespaces are separate. Namespace separation does not prove
arbitrary checkpoint versions or runtime profiles interchangeable.

```sh
python3 tools/web_browser_smoke.py --directory build/web --browser firefox \
  --headed --scenario persistent-backup --skip-native-probe \
  --output validation/local/profile-version-backup --timeout-seconds 1200
python3 tools/web_browser_smoke.py --directory build/web --browser firefox \
  --headed --scenario persistence-adversarial --skip-native-probe \
  --output validation/local/profile-version-ownership --timeout-seconds 1200
```

**Work:** Build an explicit table for unchanged native bytes/new application
source, changed native bytes/same advertised format, unsupported native format,
malformed identity, wrong browser profile and deliberately corrupted capsule.
Use copied independent profiles and original exported backups. Add a migration
route only if native validation proves its semantics; retain a recoverable
original and disclose the target identity.

**Acceptance:** Supported roundtrips preserve native SHA/physical hash, ticks,
area IDs and source identity after a fresh browser process. Unsupported versions
fail informatively without destroying the original, regenerating seeds or
applying a material draft. Concurrent writers still obey Web Locks plus atomic
IndexedDB generation/CAS and acknowledged durable commit. Material-profile
mismatches stay refused until an explicit tested migration policy exists.
Capture reports keep the actual WASM identity and disclose partial/unavailable
provenance instead of fabricated exactness.

## Admission gate: ObjectShard and held integrations

**Files/evidence:** live main history, PR #797 (ObjectShard M4), PR #796
(ergonomics), PR #798 (Art Workflow 003), `godot/scripts/feature_launcher.gd`,
`godot/scripts/web_capabilities.gd`, `tools/build_web.py`, and each admitted
subsystem's native bindings/tests. The mission admitted main
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`; those three PRs were unresolved
Draft/HOLD at the recorded admission checks.

```sh
gh pr view 797 --repo techrote/cybersand --json state,isDraft,mergedAt,mergeCommit
gh pr view 796 --repo techrote/cybersand --json state,isDraft,mergedAt,mergeCommit
gh pr view 798 --repo techrote/cybersand --json state,isDraft,mergedAt,mergeCommit
git fetch origin
git log --oneline --first-parent origin/main
```

**Acceptance:** Record the actual accepted merge/source disposition before
bringing a donor into the integration lineage. Once admitted, compile both Web
profiles and exercise creation, interaction, lifecycle, teardown, persistence
and publication with ordinary browser input and desktop regression gates.
Unsupported operations report their real capability limits. A compiled symbol,
visible menu or loaded scene does not prove M4 parity. Unresolved Draft/HOLD
code stays outside the delivered application. Merge into main still requires
the owner's explicit acceptance.
