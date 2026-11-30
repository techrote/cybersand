---
title: WEB-RENAISSANCE-001 delivery handover
status: Current
document-kind: guide
scope: Web convergence mission source, implementation, qualification and continuation
canonical-for: []
last-reviewed: 2026-11-30
related-documents: [docs/operations/web-threading.md, docs/operations/local-build-and-validation.md]
---

# WEB-RENAISSANCE-001

**Draft/HOLD. Owner browser evaluation and explicit acceptance are required before merge.**

This is the continuously updated delivery checkpoint for the Web restoration
mission. [Draft PR #805](https://github.com/techrote/cybersand/pull/805) contains
the sole integration lineage. A working, source-matched intermediate evaluator
has passed automated Windows Firefox and Linux Chromium execution in both
profiles. The mission continues into advanced feature and performance work;
an implementation, export or automated pass is not owner acceptance.

## Current delivery checkpoint

At 13:40 UTC the published source is
`028f378c4bad681da10eee1bc22a1b1c4dfaa200`, tree
`6b6850e137555fb8bcefd89f3dae61e622be1309`. Both source-matched builds,
all four core browser/profile jobs and cross-browser native-authority comparison
passed in [run 46425586718](https://github.com/techrote/cybersand/actions/runs/46425586718).
Each profile reports `has_local_changes: false`. Each core combination passed
22 Workbench, 16 persistent-area and 12 isolated Goblin checks. The
[checkpoint ledger](docs/audits/2026-11-30-web-renaissance/checkpoint9-browser-summary.json)
retains original report/artifact hashes and explicit failed extended routes;
the complete workflow is not an all-green aggregate at this checkpoint.

Clean-source Windows Firefox modern tools passed 34 checks: GEN-007 native
installation, Strata independent-plane authoring and original document restore,
actual Midge input with live/consumed/presented movement, and Material Audition
apply/download/reset/import/reapply. The
[modern-tools record](docs/audits/2026-11-30-web-renaissance/browser-modern-tools.md)
also contains the independently sealed local Firefox run. Separately,
[launcher gameplay](docs/audits/2026-11-30-web-renaissance/launcher-gameplay.md)
passed 35 Chromium compatibility checks and
[checkpoint transport](docs/audits/2026-11-30-web-renaissance/browser-checkpoint-transport.md)
passed 29 Firefox compatibility checks on their declared local manifests.
These local results are not relabeled as hosted clean-source qualification.
The same clean028 hosted Windows Firefox checkpoint subsequently passed the
complete 29-check native backup route and 24-check two-tab ownership route.
Its 1024 generated world installed, accepted an ordinary 2,629-cell material131
brush and progressed; its 2048 attempt was correctly refused because the
selected GEN-007 recipe declares a 1024 semantic region. The corrected envelope
route selects the existing global `strata-natural` profile for 2048.

Extended runs exposed an Art Traffic F2 trap, an actual IDBFS transient-file
race, Chromium text-entry delivery and Actor initial-terrain readiness timing.
Corrections and new qualification are in progress. The
[filesystem causal proof](docs/audits/2026-11-30-web-renaissance/browser-idbfs-scratch.md)
reproduces the exact legacy ENOENT error and verifies the MEMFS correction in
both actual browsers. Positive checks within an otherwise failed route remain
partial evidence, with the original failure retained.

The [runtime delivery ledger](docs/audits/2026-11-30-web-renaissance/runtime-delivery-028.json)
binds local and hosted packages. Engine, native and Rapier bytes match; all 118
native compiler inputs and 1,573 of 1,574 application inputs match. The one
application difference is the truthful compilation/reuse provenance record.
The compilation commit is never rewritten to imply a rebuild of reused bytes.

## Accepted baseline and admission

The mission starts from accepted `main` at
`2e8d81dd9510657e537e52a6e9e493e9576bf89c`, tree
`9a4b712956c51bed0d918cc4e8acac57206ab904`, verified against the live GitHub
branch on 30 November 2026. The sole integration branch is
`integration/web-renaissance-001`.

Accepted main already includes PUBPRES #767, RAMCACHE #745, Strata #785,
Art/Architecture #780, Goblin #781 and Ambient #779. ObjectShard M4 #797,
Workbench Ergonomics #796 and Art Workflow 003 #798 are still open Draft/HOLD
at mission start and at the 13:30 UTC recheck and are not imported. Recheck live
main before the final freeze and admit newly accepted changes. Source presence
is not inferred from a plan or an unresolved donor branch.

The recovery evidence is the actual October source
`dd00e49ac5b766cec970f8a23c3cc26830de4223` and the
[source-bound Web record](docs/audits/2026-10-25-lcb003-web-common-water.md).
The old `web-demo-m11` branch is not the baseline.

## Implementation decisions

- Use the current shared launcher and Workbench. Keep the historical Web
  controller available as an explicitly separate reference apparatus.
- Reuse `CyberSimulationWorker`'s complete command, replacement, painting,
  native tick and immutable-publication path. On Web, Main grants one
  synchronous owner turn per physics callback. Holds return to the browser;
  no Godot pacing Thread or busy wait is created. Native threaded builds
  still parallelize eligible cellular work inside that turn.
- Retain the ordinary desktop pacing Thread and all native authority,
  ownership, quarantine, publication and actor/terrain fences.
- The browser starts a 512 × 512 Workbench. Larger existing sizes remain
  explicit choices. The initial GEN-007 and Architectural Generator project
  also use 512 on Web. Imported extents and desktop defaults are retained.
- WebGL2 uses the bounded previous-frame palette crossfade already established
  for ANGLE. The shared toolbar additionally offers **Detailed** and
  **Efficient** material presentation. Efficient preserves the material table,
  material programs, coverage, contact relief and native authority while
  omitting procedural surface finishes, decorative particles and vapour.
  Optional glow starts off. Efficient is the browser default; Detailed remains
  selectable and remains the desktop default. Changing quality does not
  recreate the World. A retained source-token proof and independent review
  authenticate unchanged Detailed OpenGL/ANGLE behavior in the
  [palette transition](docs/audits/2026-11-30-web-renaissance/palette-transition.md).
- Web's visible **Pacing** choice defaults to two physics catch-up callbacks
  per display frame, with one-step and eight-step alternatives. The native and
  Rapier fixed time step is unchanged. Under load, fewer callbacks allow input
  and display to run sooner while simulated time can lag wall time. Desktop
  pacing is unchanged. Reversing this choice means selecting Maximum ticks.
- Browser persistent profiles use exclusive Web Locks and an atomic IndexedDB
  value with generation compare-and-swap. The application acknowledges a save
  only after the transaction's completion event. Browser quota, permission and
  lock failures are explicit refusals; a filesystem staging write alone is not
  a durable save. Ordinary Firefox compatibility save/travel/fresh-VM reload
  has passed exact all-area native checksum, physical-hash and tick checks.
- Compatibility and threaded exports have distinct, visibly identified default
  persistent profile keys at the same browser origin. Exact native checkpoint
  compatibility remains strict. Desktop paths and explicit profile overrides
  retain their behavior; no old checkpoint is translated or deleted.
- Evolved persistent worlds can be saved and downloaded as bounded original-byte
  checkpoint archives. Launcher import validates exact compatibility and writes
  an independent atomic profile; Continue imported profile reopens that copy.
  Existing profiles are retained and missing imports refuse seed regeneration.
  The native transport control passed 61 checks including all-area exact native
  restoration. Ordinary Firefox transfer passed 29 checks: original native bytes,
  corrupt archive refusal, independent-copy restoration, copy evolution/save,
  fresh-VM continuation and preservation of the default profile.
- Goblin is a separate, explicit developer entry, `goblin.html`, with a fresh
  in-memory filesystem and checked source/runtime bootstrap. It cannot open a
  normal durable profile. Returning to the product reloads `index.html`.
- Model-service credentials, subprocess compilation and external executables
  require explicit browser capability handling. No private desktop credential
  may enter the browser export.

## Source-matched intermediate browser qualification

The pinned environment is Godot 4.7, Emscripten 4.0.20, SCons 4.10.1,
godot-cpp `101ae38034304346a46ea9ea84ae156d3e860496`, and Rapier2D 0.35.2.
Compiler, export, native semantic checks, actual browser execution and owner
Windows/Firefox evaluation are separate evidence classes.

GitHub Actions run
[46403708343](https://github.com/techrote/cybersand/actions/runs/46403708343)
completed all six jobs successfully at committed source
`6cc7d542eafd170e792521dabf18e775b3f7dc3e`, tree
`6b545237a8a218690e48b80a9caa43a470506279`, with no local changes in either
export. Both builds exported and packaged successfully. Both browser profiles
then passed 15 ordinary interaction checks: rendered launcher and Workbench,
native availability, real pointer painting, actual tick progression, normal
navigation, warm reload identity and no engine/browser runtime exceptions.
The native in-browser probe separately passed 22 compatibility checks and 24
threaded checks, including Current/Wave exact physical-state parity,
malformed-input refusal, worker participation and isolated Rapier stepping.

| Browser environment | Compatibility | Threaded | Qualification limit |
|---|---|---|---|
| Hosted Windows 2022, headed Firefox 142.0.1, Microsoft Basic Render Driver through ANGLE | Passed | Passed | Automated software-renderer evidence; not the owner's machine or GPU |
| Hosted Ubuntu 24.04, Chromium 141.0.7390.37, SwiftShader | Passed | Passed | Automated software-renderer evidence; not hardware performance acceptance |

These intermediate builds precede the new Efficient mode and bounded pacing.
Windows Firefox compatibility observed 13.30 s cold launcher, 11.62 s warm
launcher, 67.45 s launcher-to-Workbench, 5.50 s whole-stroke-to-observed-revision
upper bound, approximately 2 presentation FPS and 21.92 native ticks/s in the
running sample. Threaded Firefox observed 17.81 s cold, 19.05 s warm, 73.53 s
transition, 5.29 s stroke upper bound, approximately 2 FPS and 22.23 ticks/s.
Chromium threaded was functionally correct but particularly slow on SwiftShader
(approximately 1 FPS and 3.79 ticks/s). These results justify ongoing rendering
and pacing work; they do not establish a usable performance envelope.

Intermediate evaluator downloads are retained in that run as
`cybersand-web-compat-6cc7d542eafd170e792521dabf18e775b3f7dc3e` and
`cybersand-web-threaded-6cc7d542eafd170e792521dabf18e775b3f7dc3e`.
The four browser artifacts retain original reports and screenshots. Each ZIP
contains its own complete input manifests and SHA-256 file seal. These are
recovery checkpoints, not a claim that later local edits have passed the same
hosted matrix.

The next clean published checkpoint,
`6cd7c9f2a7090bde8a98e82c2bf2a1f682344cdd`, also passed both builds and all four
browser/profile jobs in
[run 46407632363](https://github.com/techrote/cybersand/actions/runs/46407632363).
That adds actual Windows PowerShell preview-server checks and browser storage
primitive checks. Its Documentation/provenance failure identified the palette
source-custody registration requirement; the retained reviewed transition
addresses that specific requirement without altering the frozen material lock.
Both checkpoint startup measurements included private qualification work;
subsequent observer-only runs separate ordinary startup from those probes.

Local content-manifest-bound Firefox compatibility additionally passed the
full persistent-area application route: 14 checks, exact A/B/C native SHA-256,
physical hashes and completed ticks after a fresh WASM reload. The
[storage record](docs/audits/2026-11-30-web-renaissance/browser-storage.md)
retains the exact identities, screenshots, bounds and visible latency. Actual
isolated Goblin browser CONTROL passed 11 browser checks and an independently
verified 16-action transcript with 203 assertions and no failures; no profile
database was opened. These later snapshots still require final committed-source
hosted and owner evaluation.

## Expanded clean-source browser checkpoint

Source `f09e7edf186b6b7a7f23ab85dc3cc97602043b44`, tree
`b34ec17c715a23416819f46f25dd26f8b32d54ef`, passed all seven jobs in
[run 46414017347](https://github.com/techrote/cybersand/actions/runs/46414017347):
both pinned native builds/exports, Windows Firefox and Linux Chromium in both
profiles, and the exact cross-browser native-authority comparison. Each export
reports `has_local_changes: false`. The separate Documentation/provenance gate
[46414024961](https://github.com/techrote/cybersand/actions/runs/46414024961)
also passed, including the authenticated palette transition.

All four browser/profile combinations passed 18 ordinary Workbench checks,
14 real persistent-area checks and 11 isolated Goblin checks. The persistent
route saves, travels A→B→A, closes through the ordinary UI, creates a fresh WASM
VM, and compares all three native checkpoint hashes, physical hashes and ticks.
The Goblin route exports and independently verifies its original 16-action,
203-assertion transcript. Both engines also passed the browser-storage primitive
checks. Compatibility passed the ordinary Workbench on a plain host; threaded
exports refused that host with an informative isolation requirement before
application/native startup. Expected refusal is not a product execution pass.

The [machine-readable checkpoint summary](docs/audits/2026-11-30-web-renaissance/checkpoint6-browser-summary.json)
records original artifact/report SHA-256 values, source/application/native
identities, all check names and measured sample scopes. The downloaded evaluator
artifacts are `15374753928` (compatibility) and `15376310039` (threaded).
Their native side modules match the independently built local hashes:

- Compatibility: `8c504d09e4b24fcc94d6d14897c51edd59a165ae07302f50c42fd08b327b3375`.
- Threaded: `f8d75e903c7c073ff8f66cc722d1f8299c253aaf3ea3704af0ae8196a3921ed4`.

| Hosted sample, Efficient presentation / Responsive pacing | Firefox compatibility | Firefox threaded | Chromium compatibility | Chromium threaded |
|---|---:|---:|---:|---:|
| Warm launcher, no private probes | 12.84 s | 19.75 s | 4.37 s | 6.41 s |
| Launcher to ordinary Workbench | 19.64 s | 20.13 s | 9.83 s | 3.52 s |
| Single pointer release to submitted revision + two RAF callbacks | 0.68 s | 0.90 s | 3.17 s | 2.09 s |
| Sampled presentation FPS | 9 | 9 | 3 | 5 |
| Sampled native ticks/s | 20.87 | 19.73 | 5.06 | 8.54 |
| RAF median / p95 / p99 | 94 / 143 / 156 ms | 99 / 143 / 162 ms | 400 / 417 / 417 ms | 233 / 267 / 267 ms |
| WASM allocated linear capacity during running sample | 250,085,376 B | 300,154,880 B | 250,085,376 B | 300,154,880 B |

These are single functional samples on hosted software renderers, not controlled
benchmark distributions or owner hardware acceptance. The short input witness
includes up to 500 ms observer sampling and is not a GPU/display fence. Core cold
startup includes explicit native probes; observer-only cold startup is separately
available in the persistence and plain-host reports. Memory is allocated WASM
capacity, not live native allocation or process RSS. True native threaded
participation and correct authority do not establish a speedup on every fixture.

## Shared application and desktop controls

The later clean checkpoint `a2fff4b7abf64dc78a06dd1822f674e71c8eac6c`
passed all seven jobs in
[run 46421827977](https://github.com/techrote/cybersand/actions/runs/46421827977).
All four browser/profile combinations passed 22 core checks, 16 persistent-area
checks and 12 isolated Goblin checks. This adds real malformed-file refusal with
unchanged native owner and byte-identical authored-start re-download, plus visible
profile-namespace checks. Compatibility passed 21 plain-host checks; threaded
correctly refused missing isolation in three checks. The source-bound
[checkpoint summary](docs/audits/2026-11-30-web-renaissance/checkpoint8-browser-summary.json)
retains all original report and artifact identities. The preceding `f4502f3`
checkpoint's aggregate console gate failed on an absent launcher metadata read;
that defect was corrected without suppressing its original failed reports.

The [application control record](docs/audits/2026-11-30-web-renaissance-application-controls.md)
records actual native execution of the shared application with browser owner
scheduling forced on Linux: paint 64 checks, physical actors 61, generation 17,
inline generation 159, Strata 431, Architecture 178, batch execution 272,
Ambient 43, exploration 77 and isolated Goblin 1,108. Each had zero failures.
Those controls establish native behavior under the browser scheduling policy;
they are not browser rendering or input acceptance.

The synchronous-owner control passed 64 checks, including exact physical-state
comparison with an independently stepped native control, paused edits,
one tick per callback and stopped-owner refusal. Unchanged desktop controls
passed interest ownership 57, physics pacing 956, physics publication 64 and
presentation history 17 checks. The ordinary asynchronous Goblin control passed
1,108. Presentation quality and pacing passed 24 native checks, including
unchanged World hash, native image/revision and material-program bytes through
mode changes and restoration of desktop engine pacing on exit. These are
modified-source Linux observations, not a substitute for final-source gates.

## Subsystem disposition at this checkpoint

| Subsystem | Implemented Web path | Strongest completed evidence | Remaining qualification |
|---|---|---|---|
| Launcher, shared Workbench, navigation | Current accepted scenes and controls | Clean-source 028 checkpoint, all four browser/profile core jobs, Efficient/Responsive defaults | Owner evaluation and corrected advanced-route final freeze |
| Native cellular authority and Wave Flow | Shared synchronous owner; actual C++ WASM | Exact in-browser Current/Wave probes and ordinary painting/ticks | Extended dense-world performance |
| Native worker pool | Compatibility single worker; threaded native pool | Actual threaded task participation and shutdown; resident restore/cancel/retire returns native owners to baseline | Dense resident-world peak load on owner hardware |
| Rapier and physical actors | Accepted Rapier WASM; shared main-thread physics | Rapier probe; 61 native controls; Chromium Needle thrust, buggy/Water, Acrobat and Runner movement | Firefox Runner initial-terrain readiness correction; final-source route |
| PUBPRES | Shared immutable publication, fences and submitted mapping | Real Firefox Midge input advances live Rapier, consumed sample and presented pose; desktop pacing/publication/history controls | Broader owner-machine responsiveness and final-source route |
| Current materials and editing | Shared current catalogue and native edit transactions | Ordinary browser Sand/water strokes; 64 native controls including material 131; native effective-density apply/readback | Larger-world ordinary brush envelope and owner visual evaluation |
| Material Audition | Shared native prepare/apply and browser profile transport, actual Web runtime identity | 86 native controls; clean028 Firefox full apply/download/reset/import/reapply | Chromium ordinary text-entry correction and final-source route |
| Generation and Genteks | Shared generator; inline private preparation on compatibility | Clean028 Firefox GEN-007 install/progression; advanced route three-Gentek native composition/download positives | Complete corrected advanced route and larger extents |
| Architecture | Shared native construction, project/style/plan/history transport | 178 native controls; advanced browser route preview/no-write, accepted construction/readback and historical-session import positives | Complete corrected advanced route; imported history never claims fresh native admission |
| Strata Theatre | Shared four-plane authoring and presentation | 431 native controls; clean028 Firefox independent rear edit, physical progression, original four-plane roundtrip and screenshot witnesses | Broader scenes and owner visual acceptance |
| Exploration | Accepted scenes, native generation and ordinary editing | 77 native controls at 512/1024/2048; Chromium Deepworks four-plane native progression and district navigation | Ordinary generated 1024/2048 world envelopes and responsiveness |
| Ambient | Accepted inhabitants and shared physical integration | 43 native checks; advanced browser three-actor handoff preserves IDs/World and executes procedural control/movement | Complete corrected advanced route and broader inhabitant workloads |
| Goblin | Explicit isolated developer VM and downloads | 1,108 synchronous and 1,108 desktop controls; clean-source all-four-browser/profile 16-action CONTROL and verified original transcripts | Broader campaigns and owner evaluation |
| Persistent areas | Web Locks + atomic IndexedDB/CAS, shared continuation validators | Clean028 all-four-browser/profile16; clean028 Windows Firefox two-tab ownership24; both engines' storage primitives | Final-source rerun and dense larger profiles |
| Evolved checkpoint portability | Original native capsules, bounded CYSPBACK transport, strict validation and independent import profile | Native61, Store156, Workbench265; clean028 Windows Firefox29 including corrupt refusal, exact restore and fresh-VM imported continuation | Final-source rerun and profile-management UI |
| RAMCACHE | Accepted shared residency, synchronous prefetch where required | Actual 28-check WASM probe in both profiles, six-worker threaded transient ownership; ordinary Firefox area travel | Dense large-area workloads and final-source matrix |
| Browser files | User-selected imports; original validated downloads; temporary files in MEMFS | Clean028 authored-start/malformed refusal; Firefox material and Strata roundtrips; exact IDBFS race proof/correction in both engines | Corrected full advanced import/download run and Engine Lab capture download |
| Art interfaces | Shared local authoring and native construction; redacted traffic export | Native739 and mounted307 controls; browser local JSON/native edit, offline preview/no-write, explicit native approval and original redacted JSONL positives | Traffic focused-window F2 and transient-file correction require complete rerun; model credentials remain unavailable |
| ObjectShard M4 | Not admitted: PR #797 is unresolved Draft/HOLD | Live source admission check | Recheck main; include only after acceptance |

## Reproduction and owner route

The canonical [Web operations guide](docs/operations/web-threading.md) contains
pinned bootstrap, build, browser smoke, static-host and packaging commands.
Extract an evaluator ZIP before running its preview launcher. On Windows use
`Open CyberSand.cmd`; it starts the included loopback PowerShell server with
cross-origin isolation headers. Keep the server window open, then open the
printed URL in Firefox. No Python installation is required for that launcher.
The included Python launcher is the portable alternative. Opening `index.html`
through `file://` does not provide the required browser environment.

For the current test route, open Workbench, paint while paused, run and pause,
try the presentation and pacing choices, download a start, import it through
the browser picker, and return with F2. Use the shared Generator, Materials Lab,
Architecture and Strata controls for advanced evaluation. Persistent areas and
the isolated Goblin developer entry have separate qualification scopes. Do not
enter model-service credentials into the Web application.

## Continuation checkpoint

The principal owns integration and final qualification. The three specialist
lanes own native/build convergence, shared application convergence, and browser
platform/CI/delivery respectively. Keep one branch; no feature donor is admitted
solely to make a parity table look complete.

Before final delivery, bind the exact committed application and native inputs
to both exports, repeat ordinary Firefox and Chromium interaction, retain
visual/performance evidence, package both complete exports, and update this
file with final identities and a narrow executable backlog. Preserve failed
experiments and their original reports. The initial CI failure and first
persistent-area hash-check failure are not retroactively promoted to passes.
