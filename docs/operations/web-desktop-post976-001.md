---
title: Web/Desktop renaissance after post976
status: Current
document-kind: runbook
scope: Selective current-main browser recovery, executable evaluator qualification and remaining platform boundaries
canonical-for: [web-post976-recovery, web-post976-owner-evaluation]
last-reviewed: 2026-12-13
related-documents: [web-threading.md, workbench-water-lab.md, github-development-and-release.md, ../architecture/simulation-tick-and-threading.md]
---

# Web/Desktop renaissance after post976

**Experimental / Draft / HOLD.** This independently reviewable Web increment starts
from admitted main `521cf16d94e16e49811fd4707556b96fcc642c36`, tree
`d439bdd8d2e380bc6ef3feed17f3b437e688e8d8`. Source recovery and successful export
are distinct from actual browser qualification. No mainline merge or public
deployment is part of this mission.

## Architecture and source authority

Current `native/` and the current GDExtension implementation remain authoritative.
The recovery builds those exact inputs with pinned Godot 4.7, godot-cpp
`101ae38034304346a46ea9ea84ae156d3e860496`, Emscripten 4.0.20 and SCons 4.10.1.
The complete native source/header inventory, compiled side-module bytes, editor
runtime and staged application inventory have separate authenticated receipts.
A matching commit label alone does not establish input equivalence.

The ordinary current launcher and Workbench remain the application. A Web
execution policy supplies synchronous ownership inside bounded browser callbacks.
Threaded Web may execute native pool jobs concurrently; it does not claim desktop
asynchronous World/render ownership. Generation fences, retirement, immutable
observations and public Water configuration remain current shared contracts.

The first evaluator uses `--cellular-only --source-matched-editor`. Here
cellular-only means the current native World and all its material/Water laws,
with the Rapier plugin excluded. It is not the old scalar demonstrator.
Mechanical consumers requiring Rapier are explicitly unavailable until a current
backend has its own source-build and real browser evidence. No historical WASM
or retained desktop native binary is used as a replacement for a current build.

The eight-byte Cell, 198 allocated material identities (reserved ID 10),
32,768 rectangle capacity and 2048-side Web admission envelope are preserved.
Browser-specific defaults and restrictions do not change desktop launch behavior.

## Recovered product and qualification surfaces

The browser shell provides loading/progress/failure information, capability
reporting, fullscreen/focus assistance, file transport, storage/recovery status
and useful diagnostics. Ordinary Workbench controls remain the place to paint,
configure Water, edit, generate and control simulation.

Recovered storage adapters distinguish authored starts, persistent-area
checkpoints, backup transfer and IDBFS synchronization. Browser origin/profile
ownership, quota failures, repeated reload and two-tab contention require actual
browser witnesses. A JSON export alone does not prove durable persistence.

The scoped workflow is
[`web-post976-renaissance.yml`](../../.github/workflows/web-post976-renaissance.yml).
It builds the two profiles independently, packages them before browser execution,
and runs actual Chromium on Linux and headed Firefox through the Windows preview.
Separate core, persistence, feature and performance groups preserve original
reports and failed attempts. Future cellular-only builds use `cellular-features`
for offline Art, generation, Materials Lab and admitted STRATA in both profiles.
The original `features` group and all its physical/parity predicates remain
available explicitly; they are not replaced by the narrower cellular claim.
Core remains a separate required group. A build/package pass is not a browser pass. A
diagnostic-only exit is not a product pass. A deliberate isolation refusal is
credited only to the refusal case.

## Feature support register

The selected delivered baseline is
`ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6` (tree
`bda52c051fbcb2952f5a2b49269972c431fefaf7`), consuming admitted main
`bd060b2c8da15a69c1f00b68fdb26e88c92591c5`. The following named passes
belong to that immutable payload. Browser harness revisions are identified
separately in each retained case. These are functional-case predicates, not
counts of independent physics laws or whole-programme admissions.

A fresh corrective candidate,
`7120160bed54bf41e5716b2df268cd0517e1c162` (tree
`62c73458cf7658f56535520aa137ed5512c324c4`), contains a bounded Windows
preview queue and explicit all-family presentation propagation to the three
decorative STRATA surfaces. Its fresh producer
[49102707135](https://github.com/techrote/cybersand/actions/runs/49102707135)
successfully compiled and sealed both complete profiles and passed all 24
source/editor fixtures, comprising 2,072 checks. All 231 native inputs match the
baseline; the 2,198-entry application source manifest and all 2,043 PCK
entry digests are verified.
Each PCK is 19,008,768 bytes. Both packaged preview scripts exactly match the
actually tested corrected transport bytes. The freshly compiled WASM hashes
differ from ca174 in two code-function bodies per profile; deterministic builds
and instruction-semantic equivalence are not established. The source-matched
Linux editor binary is byte-identical, but host tests are not browser tests.
Fresh application Firefox reports are now authenticated. Both complete profiles
pass the original Workbench case (21/21) and ordinary persistent save/fresh-runtime
reload case (16/16) using their bundled corrected preview. Both original STRATA
cases still fail the unchanged 30-second process-frame progress wait after
activating layered presentation. No ca174 browser result is transferred.

### Fresh candidate application receipts

| Original case on 7120160 | Firefox compatibility | Firefox threaded | Fresh Chromium |
|---|---|---|---|
| Ordinary Workbench and authored start roundtrip | 21/21 PASS | 21/21 PASS | Both profiles 21/21 PASS |
| Persistent save, travel and fresh-runtime reload | 16/16 PASS | 16/16 PASS | Both profiles 16/16 PASS |
| Cellular STRATA layered activation and full roundtrip | FAIL after 12 retained checks, original 30-second progress gate | Same | Not scheduled in this focused correction |
| Isolated pinned-engine IDBFS scratch regression | 14/14 PASS | Compatibility-only preflight refusal, exit 2 | Not scheduled here |

The four passing application cases and two STRATA failures belong to producer
[49102707135](https://github.com/techrote/cybersand/actions/runs/49102707135).
Workbench wrapper durations are 137.219 seconds compatibility and 134.375 seconds
threaded; complete persistence cases are 308.953 and 269.922 seconds. These are
whole-case times, not individual save or input latency. All six cases verify
application identity, presentation choice, payload stability and report hashes.

Fresh Firefox artifact identities are compatibility 16672874039 (4,391,746 bytes,
SHA-256 7be0971a71dcb963b32ee6b3e37c71aeb1d58804f36e59b1a5690a17556f2571)
and threaded 16673348233 (4,259,098 bytes, SHA-256
f59151918588d2a0506f09360762c227c433677fa0d68a6db381248c4c684d6a).
The Compatibility IDBFS probe reproduces the old scratch/synchronization race,
then passes eight volatile-scratch iterations, remounts persistent storage and
retains the original durable file byte-for-byte. It runs the pinned engine without
Main, rendering or a native World; it is not an ordinary gameplay or native
IndexedDB checkpoint pass.

The separate [Chromium run 49106494738](https://github.com/techrote/cybersand/actions/runs/49106494738)
also passes Workbench 21/21 and persistence 16/16 in both profiles, using the
already compiled immutable packages and original predicates. All four fresh
browser/profile combinations therefore have their own core/persistence evidence.
The final fresh ledger contains ten actual application attempts: eight passes,
two STRATA failures and 172 recorded check rows. The isolated 14-check engine
probe remains separate. No fresh case is pending.

Chromium artifact identities are compatibility 16674170753 (2,926,394 bytes,
SHA-256 c6e6a9062b0e259ebbd1fd03da8cd88b87a0087c53080c5418f033fd3d9dffa8)
and threaded 16673368649 (2,928,621 bytes, SHA-256
bc2113ba575d636699e113e34c55355e3d001afceb36266c6011bee1daacc979).
Whole-case wrapper times are Workbench 401.743/493.226 seconds and persistence
502.772/559.430 seconds for compatibility/threaded. These do not measure a single
save operation. Actual Linux Chromium 141.0.7390.37 uses forced SwiftShader.

The fresh ordinary painted-world samples are Firefox compatibility 4.947 RAF/s
and 9.405 native ticks/s, Firefox threaded 6.441 and 12.727; Chromium compatibility
0.713 and 0.772, Chromium threaded 0.593 and 0.764. These are independent
shared-runner samples, not a speedup comparison or smooth-gameplay admission.
The five-population workload evidence below remains attached to ca174.

For owner testing, the complete fresh Compatibility package is the recommended
starting point for ordinary Workbench and persistence. The broader ca174 feature
population remains separately sourced below. The producer workflow remains
failed because both STRATA cases fail; successful independent routes are retained.

The focused candidate workflow initially scheduled the existing isolated IDBFS probe
for both profiles, although its original admission guard is compatibility-only.
That guard remains unchanged. Future workflow invocation and its required gate are
restricted to compatibility. The original 7120160 threaded attempt is retained as
a harness applicability issue; its separately executed Workbench, STRATA and
persistence case reports remain independent. No threaded IDBFS pass is inferred.

The successful application cases below use the explicitly selected experimental
desktop ANGLE presentation contract. The actual backend is recorded independently.
Windows Firefox 142.0.1 used Microsoft Basic Render Driver through ANGLE D3D11;
Linux Chromium 141.0.7390.37 used forced SwiftShader. These are software-rendering
environments, not owner TITAN RTX measurements or a controlled browser comparison.
Reference remains the unchanged default and retains its original startup/rendering
failures on these hosted configurations.

| Capability | Admitted desktop | Compatibility Web baseline | Threaded Web baseline |
|---|---|---|---|
| Current cells, material laws and Water implementation | Current admitted source | Same native source; representative native progression observed | Same native source; representative native progression observed |
| Painting, pause/resume and authored start roundtrip | Current Workbench | Firefox and Chromium Workbench 21/21 | Firefox and Chromium Workbench 21/21 |
| Expanded material catalogue and keyboard/native IDs | Current catalogue | Firefox 39/39; Chromium full case timed out | Firefox 39/39; Chromium full case timed out |
| Shell pacing, Step, focus, fullscreen and diagnostics | Ordinary desktop controls | Firefox C20 shell 39/39; Chromium original 39/39, later screenshot retry failed | Firefox C20 shell 39/39; Chromium original and C20 39/39 |
| Water configurations | Current accessible Workbench | Actual Water Lab open/close and owner retention; complete solver/parameter matrix unqualified | Same bounded scope |
| Authored native-world import/export | Current format | Real product file chooser/download and malformed refusal in Workbench cases | Same |
| Ordinary durable persistent-area reload | Current desktop semantics | Firefox and Chromium 16/16 | Chromium 16/16; Firefox 16/16 with separately qualified corrected external preview; original bundled-preview failure retained |
| Evolved checkpoint backup and independent restore | Existing native checkpoint format | Firefox and Chromium 29/29 | Firefox and Chromium 29/29 |
| Same-browser profile exclusion/transfer | Desktop storage authority remains | Firefox and Chromium 24/24 | Chromium 24/24; Firefox original contender reports an initialization OOM, corrected-transport retry stalls earlier without a captured OOM |
| IDBFS synchronization and import-scratch isolation | Platform-specific filesystem | Adapter implemented; isolated pinned-engine witness separately scoped | Same; native IndexedDB backup passes are not IDBFS proof |
| Offline Art and native approved application | Current authoring | Firefox 22/22; Chromium incomplete under original budget | Firefox 22/22; Chromium incomplete |
| Gen007 preview, install and progression | Current admitted generator | Firefox 16/16; Chromium partial preview/screenshot failure | Firefox 16/16; Chromium preview exceeded original predicate |
| Materials Lab draft/apply/reset/import/reapply | Current Lab | Firefox 23/23; Chromium partial download failure | Same |
| STRATA decorative editing | Current admitted slice | Chromium rear-only native paint and actor-free export observed, full case failed; Firefox frame-progress failure | Same bounded scope; full re-import and canonical roundtrip unqualified |
| Visible 512-square mixed/Water/living workloads | Desktop reference remains separate | Firefox Overview 37/37; measured responsiveness below target | Firefox Overview 37/37; no speedup established |
| Native worker pool | Desktop pool and ownership | One native worker, no pthread pool | Source-bound actual task claimants observed; no parallel-efficiency or speedup claim |
| Asynchronous simulation/render ownership | Current desktop owner | Deferred; synchronous bounded browser callback | Same |
| Rapier mechanical consumers | Existing admitted/experimental boundaries | Unsupported in cellular evaluator | Unsupported in cellular evaluator |
| External model providers and material compiler processes | Platform-specific capabilities | Unsupported; offline authoring is separately qualified | Same |
| 2048-side admission envelope | Existing contracts | Preserved cap; the representative measured workload is 512-square | Same |
| Unmerged post976 successors and public deployment | Independently owned | No implicit dependency or deployment authority | Same |

Core evidence is [49093573740](https://github.com/techrote/cybersand/actions/runs/49093573740);
offline authoring/generation/materials evidence is
[49094124365](https://github.com/techrote/cybersand/actions/runs/49094124365);
persistence/backup/contention and original STRATA attempts are
[49094859725](https://github.com/techrote/cybersand/actions/runs/49094859725).
The Firefox fresh-control shell retries are separately retained in
[49097308954](https://github.com/techrote/cybersand/actions/runs/49097308954).
Original producer failures, partial cases and failed retries remain failures.

The catalogue case covers 197 valid IDs across 198 slots, reserved ID10 exclusion,
five non-selectable separators, 13 actual keyboard selections across boundaries
and exact initial selection restoration. It does not prove every material law.
The authored-start format is not an evolved-state replay. The 29-check backup
case instead downloads original evolved native A/B/C records, refuses a corrupt
checksum before adoption, restores a separate profile, advances and saves that
copy, reloads a fresh WASM runtime and verifies exact continuation while retaining
the original durable profile. Checkpoints require their corresponding runtime;
cross-version migration is not qualified.

Offline Art covers direct JSON authoring, private preview and one explicitly
approved native repair stage. It performs no external provider request and does
not complete every stage of the historical conversation workflow. Gen007 covers
a 512-square generated proposal with 34,833 nonempty cells, one source receipt,
explicit installation and continued simulation. Materials Lab covers ordinary
draft/apply/reset/import/reapply; a material compiler service is not inferred.

### Visible workload measurements

The first workload campaign imported the correct native populations but left
most of them below a 480-by-270 free-camera view. Its native progression and
fixture identities remain valid; its screenshots do not establish representative
visible-population rendering. C21 selects the ordinary Overview camera after
each import, observes the selected option and unchanged paused owner, and retains
the original fixture bytes and eight-second native observation predicates.

Actual Firefox compatibility C21 evidence is
[49099097445](https://github.com/techrote/cybersand/actions/runs/49099097445).
All five populations are visibly framed and each Firefox profile passes the complete
37-check case. These are independent shared-runner samples, not a paired speedup benchmark:

| 512-square condition | Compat RAF/s | Compat native ticks/s | Threaded RAF/s | Threaded native ticks/s |
|---|---:|---:|---:|---:|
| Empty | 7.53 | 12.43 | 6.69 | 12.24 |
| Sparse | 5.72 | 10.04 | 5.01 | 9.31 |
| Mixed materials | 4.06 | 7.41 | 3.88 | 7.04 |
| Water and Sand | 3.59 | 6.63 | 3.55 | 6.50 |
| Early living habitat | 5.13 | 9.90 | 4.78 | 9.26 |

Compatibility native intervals are 8.13–9.17 seconds; its browser RAF intervals
are separately 10.63–11.31 seconds and include acknowledgement time. Threaded
native intervals are 8.31–9.23 seconds and RAF intervals 10.46–12.39 seconds.
RAF is browser callback frequency, not a measurement of GPU display completion.
The early-living fixture is not a mature forest. Water pause acknowledgement
upper bounds are 4.470 seconds compatibility and 4.257 seconds threaded; living
import-to-observed-ready is 69.988 and 74.777 seconds respectively. These results
establish working visible populations and expose poor hosted responsiveness;
they are not performance admission or evidence of a threaded speedup.

Linux Chromium ordinary Workbench intervals were approximately 0.6–0.7 RAF
callbacks/s, with 8.77–9.75-second click-to-native-submission-plus-two-RAF bounds.
Its successful persistence cases still took several minutes each. A separate
Windows Chromium platform-default comparison is
[49099900957](https://github.com/techrote/cybersand/actions/runs/49099900957)
used headed Chromium with no custom renderer flag or blocklist waiver. Both
profiles still selected Vulkan SwiftShader Subzero. Compatibility failed its
original authored-import chooser deadline after 14 checks; threaded failed its
authored-download deadline after 12. This obtained neither hardware acceleration
nor an independent backend performance control.

Whole-window native-owner, Main and observer elapsed regions, sampled tick
durations, browser scheduling, memory capacity and storage acknowledgements are
kept separate. Nested elapsed regions must not be added as CPU utilization.
WASM linear capacity is not process RSS or executable-code memory. The engine's
32 prewarmed browser workers are distinct from the native World worker request,
effective capacity and actual dispatch claimants. No parallel speedup follows
from pool availability alone.

### Remaining source-bound failure boundaries

The original threaded Firefox ordinary save/reload case recorded nine plain-text
worker-script MIME refusals during a 32-worker startup burst. The unchanged
eight-slot preview rejected excess accepted clients immediately. Actual Windows
controls in [49101742676](https://github.com/techrote/cybersand/actions/runs/49101742676)
then reproduced 16 successful requests, one HTTP 503 and 15 connection resets in
the old 32-request burst. The corrected server delivered 32/32 exact JavaScript
responses with required headers and hashes. The existing standard-user transport
gate passed 20/20; the new bounded burst witnesses passed 4/4.

The correction retains eight active transfers, at most 64 FIFO pending clients,
a five-second pending expiry with a 100 ms sweep, and prior parser/path/loopback,
payload, MIME, isolation, header and transfer bounds. The unchanged ca174
application then passed the full Firefox threaded ordinary persistence case,
16/16, including actual fresh-runtime reload: 171.047 seconds in the browser
report and 176.953 seconds in its wrapper. No request failures, non-2xx responses
or page errors were recorded. Twenty-six intentional-reload teardown
InvalidStateError console events are retained. The complete workflow remains
failed because its independent contender case still fails.

External transport source and executed bytes are separate from application
identity. The executed CRLF script has SHA-256
dc834ec4e88eb3019431ef4f50af10d66c80d489f112da13c8823a5690cf7d1f;
its normalized Git blob is 690ab7f02aff059cfbafec90a60cc7175c76cd9e.
It ran outside the sealed baseline payload with an explicit validated Root.
The fresh 712 candidate contains these exact corrected script bytes normally.

The original Firefox threaded contender did capture a real page exception:
`InternalError: out of memory`, in loadDylibs at scenario time 69,686.9833 ms.
It followed engine-side WASM acquisition and preceded any request for the
CyberSand native extension. An earlier audit's manually written claim that no
fatal OOM exception was recorded is superseded by the explicit correction
receipt (SHA-256 61672e10de94163e15815d8bed17fe115ac34c49fa316fb23f1340c96d20b0c7).
The original raw error and original sealed audit remain available.

The corrected-transport retry is a distinct negative. Nine asset requests finish
by 428.518 ms on its launch-monitor clock, but there is no engine-side or native
WASM request, Worker construction, runtime or scene before the unchanged
120-second launcher deadline. No OOM, non-2xx response, failed request or page
exception is captured in that retry. Its cause is not established. These two
attempts must not be described as the same failure or as a demonstrated OOM fix.
The successful threaded backup reload and compatibility contention cases remain
controls; no saved-profile corruption or native-owner leak is demonstrated.

Startup presentation also has a material residual: the loading bar measures
asset bytes, not runtime readiness. The shell handles ordinary startGame
rejections but has no bounded initialization watchdog. Engine worker/init
promises can remain unsettled, leaving the shell waiting for native capabilities.
The failed ordinary-reload screenshot really shows that full-bar splash; the
contender's own DOM screenshot was not captured. Preserve an already working
owner and downloaded backups before closing a failed extra tab. F2 cannot
recover a session whose application scene never initialized.

Original Firefox STRATA enablement admits three healthy decorative native Worlds
and preserves paused Play generation/tick/revision, then fails its original
30-second frame-progress predicate. Exact source tracing shows Main retaining its
all-family ANGLE opacity shader while the decorative surfaces independently
select the full reference shader from the actual Web driver. The fresh candidate
propagates the explicit all-family contract and freezes it in preparation
identity; it never borrows Play's material-domain certificate or expands the
existing 31/7 specialization policy. The three relevant source-matched producer
fixtures pass 78 checks within the fresh 24-fixture population. Actual fresh
Firefox evidence independently confirms all three decorative surfaces now bind
the intended all-family ANGLE variant, with requested/effective opengl3_angle,
actual driver opengl3, no specialization, and source/file/current binding checks
true. Native owners are ready with no pending work or errors, while Play retains
generation 3, tick 0 and simulation revision 3.

Despite that observed correction, both fresh cases still fail the original
30-second process-frame progress wait immediately after activating layered
presentation. Neither reaches rear painting or export/import. The terminal
observer snapshot is stale relative to harness wall time; its CPU totals do not
measure the stalled GPU or compiler interval. The route inconsistency is fixed,
but usable STRATA browser rendering remains unqualified.

## Donor disposition and retained negative evidence

The principal donor is #931
`a690929062a14621bf16a7e401c6bdf30fcfbbc3`, tree
`d766490d0f969f04008c9f5d21178edfcff94c5e`. Its browser infrastructure, explicit
platform interfaces and source-bound tools are selectively recovered. Its whole
integration tree is not imported and remains historically unqualified.

#927 `dc867ff9a22f0b8c12449a4fcf2984c697ce6779` and #912
`2c3fefa21f1aa89136345b124afae6afa4ca45e3` supply runtime/delivery and diagnostic
history. #925 `206c69e038791146073f5b04f771966946e31ebf` is a native architecture
reference only: current World/epoch/resident scheduling source is retained.
#926 `764e7c9ea660bbecd8def510fa2865946fef3eb4` remains a material/provenance
reference, not authority to replace current definitions. #895
`8e1b46056fdbf30cfc9b2b74c1791f80ab24ecc8` is a historical desktop reference.

The independently qualified historical Web checkpoint
`ebf454ca74a3e974824925c787e281722faa2a4d` retains its original scope. Original
Firefox same-browser contention, application/Art and material-provenance
failures are not relabelled by this recovery.

The retained Firefox diagnostics identify a second threaded instance failing
during the engine side-module load with executable-memory/OOM messages before
native World creation. Thirty-two prewarmed workers, an approximately 43.3 MB
side module, and separate-browser success are observations from that historical
source. They motivate current-source contention/memory tests; they do not prove
a new-source correction or a storage-lock-only cause.

Bounded private native-probe pacing preserves execution counts and result hashes.
Its reduced callback waiting is diagnostic throughput, not proof of interactive
gameplay FPS. Ordinary workloads remain separate from large PressureFlow/PF-gas
stress cases.

## Post976 coordination

The live #997 register and successors #998 through #1010 were read at intake.
At launch none had reached main. During the first build, admitted main advanced to
`bd060b2c8da15a69c1f00b68fdb26e88c92591c5` (tree
`2ee4cac36d80d55e6b7292f6ae6b0187cdc51da3`) through #1003, #1008, #1002 and
#1010. This branch consumes that entire admitted delta; the only shared-file
join is Main's exact 41-line ULTIMA capture change plus the isolated Web adapter.
No native implementation changed in that admission. Remaining unmerged interfaces
stay separately owned:

| Successor | Interface relevant to future Web convergence |
|---|---|
| #1000 Megaflora | Native botanical change requires rebuilt union and fresh material witnesses |
| #1001 / #1006 STRATA | Shared packed-row implementation is admitted once; optional hierarchy remains separate |
| #1002 Taper | Admitted and consumed from current main; retained original preview tests |
| #1003 / #1008 ULTIMA | Admitted and consumed from current main; existing transaction and storage contracts preserved |
| #1004 GEN006 | Predictive residency/seven-area profile remains separate from recovered legacy browser persistence |
| #1005 owner refinement | Mechanical corrections and save-path usability remain its owner; Web transport is explicit |
| #1009 CI | Existing provider policy is retained; no broad qualification workflow replacement |
| #1010 evaluator | Admitted and consumed; desktop evaluator ownership remains separate from browser shell lifetime |
| #998 / #999 docs/material laboratory | Current guides and authored environments may be consumed after actual admission |

## Build, evaluate and prepare a host

Use the pinned preparation script and a fresh separate native godot-cpp checkout:

```sh
python3 tools/web/prepare_toolchain.py --root /absolute/path/to/web-toolchain
# Export GODOT_BIN, GODOT_CPP_ROOT, WEB_TEMPLATE_ROOT and CYBERSAND_EMSDK_ROOT
# from the prepared paths; GitHub Actions writes them to GITHUB_ENV.
. "$CYBERSAND_EMSDK_ROOT/emsdk_env.sh"
python3 tools/build_web.py --profile compat --source-matched-editor \
  --native-cpp /absolute/path/to/separate-pinned-godot-cpp --cellular-only
python3 tools/package_web.py --directory build/web \
  --output build/evaluators/CyberSand-Web-compat.zip
```

Repeat with `--profile threaded` and `build/web-threaded`. The source build also
requires the hash-pinned `tools/requirements-build.txt` environment. Do not use
a changed source checkout with an older compiled module.

The extracted Windows package contains `Open CyberSand.cmd` and a PowerShell
localhost preview. Linux/macOS require Python 3.10 or newer and can use
`python3 serve_web.py --open`. The sealed ca174 owner text says Python 3
generically; the script and external owner guide carry the precise minimum.
Opening HTML directly with `file://` is unsupported. The bundled owner guide
and hosting examples document MIME, secure origin, COOP/COEP and file-size limits.
Public hosting is a subsequent owner decision.

## Checkpoints, failures and rollback

At initial recovery, the shared local workspace filled and its executor went
offline during checkout/toolchain preparation. No compile, application or browser
pass is claimed for those attempts. Source recovery continued through authenticated
GitHub objects; hosted qualification supplies the executable evidence. Initial
hosted run 49083345394 retained a Windows checkout failure on the historical
Megaflora evidence paths before any preview/application test. The successor sets
Git long-path support and preserves source bytes before Windows checkout.

No live deployment exists to roll back. Stop the local preview and close its tabs;
retain downloaded checkpoints with their exact evaluator before clearing any site
data. The unmerged Web PR and its separate authored-reader prerequisite can remain
held without changing main. A later source rollback must reverse the reviewed
Web-only delta relative to consumed main `bd060b2c8da15a69c1f00b68fdb26e88c92591c5`,
not the intervening admitted ULTIMA/Taper/evaluator merges. Retain prerequisite #1012
if another consumer uses its validated path interface. Browser assets, packaging
and workflows remain independent; desktop behavior follows its original branches.
No runtime publication pointer, mainline branch, donor or hosted site is replaced.

### Current-source recovery checkpoint, 13 December 2026

The first producer, source `8348b17e96b527ea0e69ad2e79a33d39b8c95454`,
built and packaged both Web profiles in [run 49083345394](https://github.com/techrote/cybersand/actions/runs/49083345394).
Its contract job passed 51 Python and 14 Node tests. The source-built Linux
editor passed all ten selected adapter scripts (370 predicates). These results
qualify the named build and adapter surfaces, **not actual browser behavior**.
The original Windows preview job failed during long-path checkout before tests.
With the explicit Windows checkout configuration, source
`f7b77331b3bf3bef171fb024e9ef293dc8d93bb0` passed the preview witness in
[run 49083642715](https://github.com/techrote/cybersand/actions/runs/49083642715).

The subsequent candidate adds a paced synchronous entry point. It services at
most one owner turn per callback, respects the selected native target rate,
services paused edits promptly and rebases excessive timer debt. Its additional
real-native test compares 100 controlled callbacks at 20 Hz with 20 independently
executed native ticks and exact state, then exercises pause, retirement and rate
changes. This deterministic test does not claim browser interactive performance.
Threaded Web requests are explicitly restricted to Automatic, 1, 2, 4 or 6 native
workers; compatibility Web accepts Automatic or 1. Invalid saved requests are
shown and refused before native construction, with an ordinary launcher selector
to recover. Desktop worker admission is unchanged.

[Shared prerequisite #1012](https://github.com/techrote/cybersand/pull/1012),
`48fccfa5875258a7e19b6197c4b7c7745da32c95`, exposes selected-path entry points
on the four existing authored readers. Named readers retain their original
validation and decoding. The Web transport uses volatile scratch storage instead
of racing temporary uploads against durable IDBFS synchronization.

The independent workload scenario imports source-identified 512-side empty,
sparse, mixed, Water/granular and early living-material fixtures through the
ordinary browser chooser, records separate eight-second observations, captures
screenshots and restores the original authored start. Native ticks, callbacks,
RAF observations, last-completed overlapping CPU phases and WASM capacity remain
separate metrics. Actual results and failures remain pending until their browser
jobs finish; the scenario's existence is not a pass.

### Independent review follow-up

The pacing witness now uses moving Sand and checks that its state actually
evolves. A separate ordinary 512-side Workbench install checks pause admission,
a fenced native Step before the previous one-Hz deadline, exact completion token
and serial, independent native-state equality and absence of a duplicate tick.
Paused steps clear timer debt. The original 67 synchronous-owner predicates remain
unchanged. Authored-transport cleanup additionally compares the actual scratch
directory before and after accepted and refused imports.

Offline Art preparation, Batch Lab, Architecture file dispatch, STRATA chooser
and module export, and material audition/profile transport now have browser
adapters on the current shared implementations. The compatibility Art witness
inherits the current desktop conversation-preparation test without removing any
admission, cancellation, redaction, journal or teardown predicate. Browser inline
value preparation is non-preemptible within each existing bounded work unit;
the preview's eight-millisecond budget is checked between units, not a promise
that every operation finishes within eight milliseconds. These later adapters
still require their own executable qualification.

### Executed host qualification and compiled-package closure

The [c22 editor witness](web-desktop-post976-001/editor-c22-witness.json) records
13 actual scripts and 687 passing substantive checks. It identifies the c22
application tree separately from the CI-produced 8348 native binary, verifies all
231 native input hashes without missing/extra/changed entries, checks the binary
digest, and uses the exact pinned Godot 4.7 executable. The original desktop Art
conversation test and compatibility-inline variant each retain 66 checks. The
host's approximately one-MiB conversation admission occupied 72.498 ms inline
versus 1.427 ms for background admission; these are host admission observations,
not complete CPU costs or browser interaction measurements.

Later capture-identity controls ran separately: 61 checks, preserving the original
27 and adding 34 adverse manifest controls. Do not add those 61 to the earlier
687 as if they were one coherent-head run: they replace one original test's
population and identify a later script delta.

Actual first-producer PCK inspection showed that raw GDScript and native side
module paths are unavailable through packaged FileAccess. Materials Lab's old
file-based identity gate therefore refused before construction. The Web-specific
adapter now validates the complete packaged input-map count and canonical digest
before selecting source fingerprints. Materials Lab's original case/identity/
retention validators remain, and Batch exports explicitly report unavailable
identity when declarations fail. These are manifest-declared source/runtime
identities, not an independent in-process rehash of executing WASM or bytecode.

The [runtime capacity and payload review](../audits/web-desktop-post976-001/runtime-capacity-review.md)
contains measured first-producer payload sizes, source-backed transient owner
counts and the retained Firefox limitation. A guarded PCK exclusion removes
standalone test entrypoints and editor-only dependents while preserving the full
source editor stage and production fixtures. The authentic source-built
`18774dc3abb1bae198ba62cac64d0b311a5e282e` packages from
[run 49088230143](https://github.com/techrote/cybersand/actions/runs/49088230143)
now establish PCK sizes of 19,001,716 bytes versus 26,966,440 on source f7:
7,964,724 bytes smaller (29.54%). All 2,041 PCK entries, required runtime fixtures,
2,195 application inputs and 231 matched native/editor inputs were independently
checked. Owner ZIPs are 24,287,924 bytes (compatibility) and 24,318,600 (threaded).
This qualifies that producer's packaging change. Its reference Chromium startup
still failed the original Workbench screenshot deadline; Linux Firefox refused
WebGL2 before native admission. Neither outcome is a browser functionality pass,
and the later selected product retains its own source/build obligation.

F9's previously reachable Boating Lab entry now refuses missing Rapier while
retaining the current World. Ordinary Water Lab remains accessible. A direct
Persistent Areas native-startup refusal now returns cleanly instead of attempting
to initialize storage against an absent Workbench. The browser shell scenario
retains its original focus/input predicates, follows the current pacing controls,
and checks the F9 refusal plus ordinary Water Lab access.

The 13-case native-host packet, source-build passes, actual sealed-package HTTP
header/hash witnesses and standard-user Windows preview fixture are distinct
from Chromium/Firefox application qualification. Hosted browser jobs were still
queued at the checkpoint; no browser FPS, persistence durability, multi-owner
threaded capacity or Firefox-contention pass is inferred. Current main remains
`bd060b2c8da15a69c1f00b68fdb26e88c92591c5`; unmerged #1004/#1006/#1009 and
other experimental successors are not silently incorporated. STRATA here means
the admitted implementation and its current browser-facing authoring adapters,
not the separately held #1006 native-hierarchy successor.

### Desktop hook correction and early browser execution

An existing desktop test exposed a genuine shared-script regression: its
`GatedWorker._worker_loop()` override no longer matched the adapter's optional
argument signature. The original c22 parse failure is preserved in the capacity
review. The correction restores the zero-argument desktop entry/override and
moves the unchanged loop body behind a separate bounded-turn helper. Four
unchanged desktop populations passed 74 + 148 + 24 + 43 checks; the existing
synchronous-owner and pacing populations passed 67 + 184. These are a separately
identified worker-delta witness, not a merged count with earlier host packets.

Both pinned browsers now execute one source-bound ordinary Workbench scenario
sequentially inside each allocated producer after its evaluator is sealed. Both
attempts run even if the first fails. A failed browser outcome fails that job;
the already sealed package and raw evidence remain available. The independent
Chromium and headed Windows Firefox feature/persistence/performance populations
remain intact, including same-browser contention. This avoids requiring a second
runner allocation before the first browser startup signal and does not substitute
Linux Firefox for the historical Windows comparison.

### First actual Chromium failure and rendering investigation

The compatibility performance case on source
`8348b17e96b527ea0e69ad2e79a33d39b8c95454` failed in
[job 150985927137](https://github.com/techrote/cybersand/actions/runs/49083345394/job/150985927137).
Chromium 141.0.7390.37 used forced ANGLE/Vulkan SwiftShader at 1600 × 1000,
not a hardware GPU. The genuine launcher screenshot, native extension startup,
two original 120-tick native-reference rows and Workbench installation passed.
The following Workbench screenshot exceeded its original 60-second deadline.
There were no reported page errors or request failures in that report.

The paused, empty 512 × 512 Workbench stayed at native tick zero. Across
105.084 seconds, only 13 process callbacks were observed. Recent RAF intervals
were approximately 7.35–7.62 seconds, with a 14.85-second maximum. Last-completed
Main and synchronous-owner CPU samples were below one millisecond; these samples
overlap and are not an accounting of all browser work. This points toward the
rendering/driver path, but does not by itself prove a particular shader or effect
caused the stall. Godot reports `opengl3` in Web, selecting the original
`full_crossfade` shader; the accepted Windows ANGLE path is selected only by
`opengl3_angle`. Controlled comparisons retain the original failure and source.

Artifact `16664883578` preserves the report, observations and launcher screenshot;
its outer ZIP SHA-256 is
`2239c25c22a8b195f2b44859ac2f8de4e6fd75b5bf9e754726c205bc33c7909e`.
The 480² and 960² native reference rows completed at 11.334 and 9.481 diagnostic
completions per second. Their fixed execution counts and terminal hashes remain
intact. Those diagnostic rates are not interactive frame rates and do not
discharge ordinary painting, persistence or Firefox qualification.

### Explicit presentation comparison without changing defaults

The Web launcher now offers the unchanged Reference route and an explicitly
experimental desktop ANGLE presentation contract for the next Workbench. One
Web-only policy freezes that request before Main registers its existing draw
guard. The same effective driver feeds shader selection, owner admission and
certificate binding. Actual Godot/WebGL driver metadata is reported separately;
it never automatically selects a contract. Native desktop behavior is unchanged.

The experimental route reuses the existing bounded crossfade and measured
material-domain masks 31/7. Original shader, selector and certificate source
remain unchanged. No compact construction, Q10 or full-history transport is
enabled. Existing source/resource/texture custody and fallback predicates remain
authoritative. Visible Glow and Vapour trails controls call the existing setters
without changing either default or native simulation.

An independent pinned-editor review passed the unchanged 34 compile-bound,
141 full-history and 686 material-domain/custody predicates, plus 123 malformed
request, native-isolation and read-only policy checks. These are source/custody
results, not GPU appearance or browser performance qualification. The producer
executes ordinary startup with both explicitly identified presentation routes;
the separate full browser groups identify the experimental route in their job
and artifact names and retain every original substantive application predicate.

### Current-control qualification and immutable package reuse

The selected product source is
`ca17410dab5b9a4a489fd5ba0df7dd280e7b0dc6`, tree
`bda52c051fbcb2952f5a2b49269972c431fefaf7`. Its two final observation-only
repairs mark the existing native material picker and name the existing pacing
dropdown. The [navigation audit](../audits/web-desktop-post976-001/workbench-navigation-audit.md)
records the current grouped controls, original validators, actual pinned-engine
separator roles, F2 confirmation, and supported actor-free authoring paths.
Its [API/parse receipt](../audits/web-desktop-post976-001/observation-validation.json)
is source and engine-API evidence, not a browser pass.

Recovered harness assumptions about popup Home handling, disabled separators,
hidden Details controls and immediate F2 navigation were corrected against that
actual interface. The current engine uses nonselectable separator roles even
when the separate disabled flag is false. Ordinary Workbench exit requires its
explicit discard confirmation; persistent profiles retain Save & Menu. Original
native counts, hashes, substantive checks and readiness deadlines are retained.

`tools/web/run_retained_package_case.py` can run a separately committed scenario
against a sealed, unchanged application. It refuses a mismatched application
commit, tree, profile, dirty application declaration or editor/native receipt;
records the independent clean harness commit/tree and tracked file hashes; and
checks exact served identity and all original case outcomes. It rechecks the
unchanged payload afterward. This supplements the strict same-source campaign
without relabelling the application or replacing its earlier failures.

The retained-package workflow uses only repository/actions read access and
authenticates the exact named producer artifact. It preserves each case's own
report and screenshots. A corrected test adapter does not by itself qualify any
feature. Broad historical scenarios requiring Rapier remain separate obligations;
new cellular cases identify their narrower functionality explicitly.
