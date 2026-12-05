---
title: PUBPRES mainline convergence and Windows evaluation
status: Current
document-kind: runbook
scope: Draft integration of the owner-evaluated PUBPRES architecture with accepted RAMCACHE and Strata; source-specific qualification and separate physical acceptance
canonical-for: [pubpres-mainline-convergence-001]
last-reviewed: 2026-11-28
related-documents: [pubpres-playability-final-001.md, ramcache-strata-integration.md, ../architecture/rendering-and-gameplay-bridges.md, ../architecture/simulation-tick-and-threading.md]
---

# PUBPRES-MAINLINE-CONVERGENCE-001

[PR #767](https://github.com/techrote/cybersand/pull/767) contains the executable
reconciliation with accepted main `50e3bcb839211eac2abe1e065750cbcba4d36f8c`.
The merge retains both parent histories and the accepted RAMCACHE, Strata Theatre,
Actor Compose, Ambient adapters, Art, generation, Water, SWARM and persistence
callers. On 28 November the owner authorized promotion and merge after fixing
actor strobing. The exact corrected application must pass the Workshop regression
and applicable promotion gates. The packaging campaign records technical
qualification independently of this owner decision.

The owner positively evaluated application
`9f2127256a555d177536cbb5fad2be7dcb322c8e` on 28 November 2026: earlier flyer
flicker and hitch chains were no longer noticeable in ordinary play. A brief
spawn slowdown remains a genuine observation. Newly appearing material is a
hypothesis about its cause, not an established mechanism. That physical result
belongs to the original application and cannot qualify this reconciliation.

## Running Actor Workshop

The A621 Windows evaluator omitted parts of real, moving actors when its shared
material-clearance deadline expired. The resolver rotated the first body it tested
each frame. All six Workshop actors consequently disappeared and reappeared during
ordinary play. The owner observed the flashing on a TITAN RTX. All 24 parts were
present together in just five of 2,624 consecutive running presentations.
[Target machine observation](https://github.com/techrote/cybersand/blob/ea71c252dc6382b249eb844255806cd995b02b28/docs/audits/pubpres-delivery-recovery-20261128/actor-workshop-owner-incident.md)

The owner approved drawing physical actors in front of material to keep a real,
completed body visible when a material check runs out of time. Native collisions,
World ownership and material publication retain their independent authorities.
Follow and picking use the geometry actually accepted for that presentation.
An old or foreign World cannot supply a substitute body. Authored starts and
the first completed step have distinct identities.

The reviewed physical overlay submitted all 24 parts in each of 12,181
consecutive running draws on Windows 11 with the TITAN RTX. The 203-second
run reached physical step 12,130. A separate graphical test also exercised
picking without a material mask, manual Step, fresh-owner adoption and refusal
of failed and retired owners. These tests ran on a private desktop.
[Target-machine results](https://github.com/techrote/cybersand/blob/2a07963430767faec9543a8ec14d37a6a0ccff34/docs/audits/pubpres-delivery-recovery-20261128/actor-workshop-physical-owner-local.md)

## Selected architecture and production authority

The ordinary evaluator launchers explicitly select official Godot
`4.7.stable.official.5b4e0cb0f`, Stock Safe, Full two-slot material publication,
Early coherent physical delivery, Water composition and all-worker native
completion. Flight pacing, independent coupling clock and empty-effect
classification retain the three flags of the positively evaluated application.
The package clears conflicting inherited diagnostic selectors before launch.
This is the selected candidate configuration; it does not authorize a global
mainline default promotion or the previously rejected Separate, target,
combined-mailbox or actual-task completion experiments.

| Stage | Production owner and invariant |
| --- | --- |
| Input | Main/Workbench captures real keyboard and mouse requests; actor/session/epoch/control-lease admission remains authoritative. Picking uses the selected presented frame. |
| Native admission | SimulationWorker exclusively owns its native World, applies admitted mutations and actor masks, and preserves failure/quarantine and retirement fences. |
| Material/coupling | Native all-worker completion processes the actual material state and derives body feedback; no semantic ticks or body samples are fabricated. |
| Physical packet | The worker publishes exact owner, geometry and native identities. Early packets explicitly lack material identity; combined packets carry their actual material envelope. Main validates the packet before physical admission. |
| Physical completion | The Main-owned Rapier bridge records genuine completed steps. A new native tick or render callback is not a physical completion. |
| Material publication | Immutable Full2 payloads update current/previous material histories. Acknowledgment follows actual accepted publication and respects World generation. |
| Actor presentation | Ordinary play draws actors from the installed physical owner. Its current completed pose supplies the rendered transform. The retained clearance diagnostic measures the older material-dependent path. |
| Camera and manipulation | Follow, free camera, picking and grabbing use the accepted presentation identity; unpublished physical poses cannot silently replace it. |
| Drawing | Renderer submission and frame-post-draw callbacks are observed separately from CPU submission costs. Neither measures GPU execution or physical monitor scanout. |

The shared worker retains one production authority. The accepted RAMCACHE
resident handoff retires the previous World and its publications, resets
presentation ownership, and installs the new generation under its existing
lease. Its worker-stop path also retains PUBPRES mailbox retirement. The
extracted persistent pool exposes read-only resident-storage accounting; its
all-worker completion policy is unchanged. Strata keeps its optical composition,
ambient tile bounds and material histories. The persistent-area host still
refuses layered Strata saves because its accepted persistence format owns one
Play World. That admission policy is not a new PUBPRES incompatibility.

## Ambient and separate publication envelopes

The accepted Ambient consumer now distinguishes native completion from material
delivery. Early physical packets carry their true native World, tick, revision,
backend and failure state. Their absent render generation is `-1`; the
historical zero render serial continues to mean no material publication. They advance native freshness and retire a replaced World's
sensor cache without allocating, copying or claiming material bytes.

A genuine later material envelope may update that same World even after a newer
physical envelope has arrived. Its earlier native metadata cannot move the
consumer's freshness backward. Full-baseline, patch bounds, material sample
identity, current owner, backend, failure and age checks remain authoritative.
Default-OFF policies return before material sensor work. No Main scheduling,
native evolution, physical authority or publication acknowledgment changes.

The original accepted 130-check native perception test, 49 additional immutable
owner/material controls and the original mounted activation/disable/handback
workload qualify this boundary separately. The original integrated activation
timeout and its source are retained in the
[Ambient reconciliation audit](../audits/pubpres-mainline-convergence-20261128/ambient-publication-reconciliation.md);
source review alone is not runtime acceptance.

## Spawn latency, transport cache and bounded diagnostics

Place, Reset and Restore prepare an actual physical session and native setup.
They can reconstruct the physical graph and revalidate the same transport
profile; fresh emitted pixels are not the only work on that path. The new
bounded observer records model/rig/body/bridge construction, physical-space
preparation, frozen-pose verification, terrain delivery and physical adoption
through the existing owner gameplay recorder. Nested CPU phase durations can
overlap and must not be added together or interpreted as GPU time.

`CyberTransportProfiles` retains one deeply copied, recursively frozen valid
profile and independently owned 39,529-integer packet/hash under a short mutex.
Every call still validates schema, ranges and pair policy; any changed profile
uses the unchanged compiler and carrying-law checks. Output copies cannot
mutate the retained value. Script-created Object keys bypass retention, so the
cache cannot extend a live object's lifetime. No World, RID, physical owner,
material history or publication is cached. The original three preset packet
hashes, mutation controls, invalid inputs, concurrent callers and weak-reference
lifetime control are checked by the 20-assertion focused regression.

**Current on branch `perf/workbench-native-admission-phases` (converged from `perf/workbench-restore-authored-runs-cache`):**
`Setup.rectangles` (`godot/scripts/workbench_setup.gd`) memoizes the last
successful authored-run compilation, keyed by exact extent and a deep copy of
the stamps. Only the Main thread uses the memo. Restore of an unchanged
Mixed2048 start no longer recompiles 2048 rows on Main. On the physical owner
machine its synchronous request fell from about 221–239 ms to 12–20 ms, and its
frame gap from 228–247 ms to 67–69 ms. The roughly 0.9 s native admission of every
Mixed2048 spawn, which remained when the memo was measured, is addressed in the next
paragraph. See the [dated evidence](../audits/2026-11-29-workbench-restore-authored-runs.md).

**Current on branch `perf/workbench-native-admission-phases`:** the worker,
host and native prepared candidate report diagnostic phase timings in the
`terrain_packet` and `physical_adopted` spawn rows (never receipt or hash inputs).
The retained-World native facts are captured only when a construction refusal
needs them. Prepared Workbench terrain installs with the existing lock-step
budget (128 chunks / 4 ms). On the physical owner machine the Mixed2048
Place/Reset/Restore halt fell from about 0.93–1.05 s to 0.76–0.80 s. Construction
SHA-256 then moved to x86 SHA extensions with bulk payload bytes, and two redundant
whole-World hashes were removed. The capture now streams bulk stored rows, and
prepared collider tiles come from stored hard-surface bits with bit scans and reuse
the receipt's candidate hash. The halt fell to about 0.57–0.60 s with every digest
and refusal receipt byte-identical. Two further exact changes followed. The World
physical fingerprint uses zero-run FNV-1a, with a permanent per-byte oracle in native
tests. The runtime-file evidence SHA-256 is streamed natively.

In the matched WB800-06C physical B-C-C-B the median Mixed2048 admission fell from
about 0.55 s to **0.41–0.42 s**, with a worst frame of about 39 ms. Wave512 fell to
about 0.14–0.16 s. The 250 ms objective remains unmet.

All of these figures use local DLLs. Source-matched runtime publication, CI and
owner acceptance are still outstanding; see the
[delivery handover](../audits/wb800-admission-2026-11-30/delivery-handover.md) and the
[dated evidence](../audits/2026-11-29-workbench-native-admission-phases.md).

The [spawn witness](../../tools/pubpres_mainline/README.md) runs actual production
Place/Reset/Restore, a real bounded keyboard pulse, coherent draw observation and
real Rapier completion in Wave512 and Mixed2048. Recording-on and recording-off
are distinct arms. It records request, physical admission, first coherent draw,
input admission/application, completion and draw gaps, and return to cadence.
Initial cold compilation and remaining handoff work remain measurable. Local
improvements do not establish hosted Windows or TITAN RTX performance.

Owner telemetry is bounded and loss-accounted. Launch with `--recording off` to
measure without the owner gameplay writer; startup identity still remains.
Close normally before **Collect Results.cmd** to flush the final records. The
collector exports logs and gameplay evidence locally; it excludes authored
starts and private Art conversations. The optional tiny net graph in #792 is
deferred while integration and Windows qualification take priority. Its
[implementation handover](../audits/2026-11-28-pubpres-netgraph-handover.md)
maps the existing counters, bounded display design and required overhead checks.

## Missing native responses and retained submerged Barrel visibility

If the ordinary strict retained endpoint check fails solely while waiting for a
new native proof, the candidate can revalidate the last submitted Water endpoint
against the actual current/previous material images. It must retain the exact
bridge, session, epoch, member, RID, geometry, World and original physical/native
proof. Clearance shares the existing 24,000-cell/2 ms budget. The original
100 ms hold deadline is never renewed, and no new physical step is admitted.
These withholding and occlusion results describe the A621 material-dependent
path retained for comparison. The owner subsequently selected the physical
actor overlay for ordinary play.

The focused mounted witness uses a real manual Step and suppresses one current
native proof at the new material draw. It checks actual held/hidden/restored
framebuffers, ordinary mouse picking and a deliberately expired negative
control. This controlled reproduction is distinct from proving every possible
scheduler-dependent Barrel omission absent. The unchanged broad Water,
material-history, multipart, actual placement and owner suites remain separate
gates; their failures are retained and investigated rather than relabelled.

The first integrated Windows Water campaign also exposed a Select coordinate
quantization bug: converting the accepted pointer to an integer material cell
could place it outside a thin, clipped Scooper collider. Select now uses the
continuous world coordinate from the same accepted-frame camera, as Grab already
does. Unpadded geometry, opaque-material and foreign-owner refusals remain. The
new mounted witness authors the exact recorded pose through ordinary native
setup, uses real Play/Pause to establish accepted contact, and sends real Select
mouse events without advancing that paused physical count; full legacy and selected-owner Water
arms remain required. The missing multipart control in the original failed run
was downstream of the first picking failure, not an independent diagnosis.

## Qualification, runtime publication and delivery

The sealed request fixes three roles: accepted main `50e3bcb839211eac2abe1e065750cbcba4d36f8c`,
physically evaluated PUBPRES `9f2127256a555d177536cbb5fad2be7dcb322c8e`, and the
resulting candidate. Original independent native builds share exact godot-cpp
and pinned toolchain inputs. Script-only descendants must prove complete native
and build-input equivalence against those original receipts. An explicit build
overlay is not a production runtime publication.

The guarded publisher authenticates original source/run/attempt, successful
unskipped native and application jobs, archive digests and raw native/graphical
receipts. It may create only a normal fast-forward child changing the two native
LFS pointers and their two provenance files on the principal Draft branch.
Fresh remote LFS retrieval independently checks the uploaded bytes. Branch
movement or any unqualified production-byte change refuses publication.
Publication cannot merge, mark Ready or grant physical acceptance.

Final delivery reruns the complete resulting-source feature population and
critical presentation gates after publication. The Windows evaluator carries
its exact application Git history, both production provenance records, matching
Windows native/Rapier bytes, exact official engine, portable Python/Git/C++
authoring tools and licenses. A second Windows job independently downloads,
hashes and extracts the actual owner archive, invokes the shipped launcher,
exercises RAMCACHE/Strata/Lab and authored-start fresh-process reopen, observes
loaded modules and runs the actual collector/verifier. Spaces, parentheses,
Unicode and nested extraction paths are included.

The registered Windows comparison orders M/P/C/C/P/M without changing the
original fixture and input semantics. The separately sealed comparison uses
the observer and input checks described below. Five-minute sessions and 90-second Fire-on patrols
retain actual physical completion, material/actor ages, input, CPU, memory and
draw-gap evidence. The original approximately 100 ms p95/250 ms maximum physical
gap objectives remain unwaived. Hosted ANGLE and local llvmpipe results never
stand in for physical NVIDIA acceptance. Draft-skipped broad PR gates remain
skipped, even when this scoped source-owned campaign passes.

## Delivery recovery qualification status

**A621 delivery record, 28 November 2026.** The
complete [independent Windows extraction campaign](https://github.com/techrote/cybersand/actions/runs/46182063990)
passed for application `a621611baeb6ff442954e402300c6e576b8a010c`, tree
`b138e9361826ec6f7e0f73196c08021ed2540f9b`. It exercised the actual uploaded
archive, shipped cold launcher, persistent close and fresh-process reopen,
all twelve RAMCACHE and ten Strata entries, Materials Lab authoring and real
Build + run comparison, Lab reopen, loaded native/Rapier/VC modules, Collect
Results.cmd, Verify Evaluator.cmd, and final payload/source integrity.

[Archived A621 evaluator with the running Workshop flashing defect](https://github.com/techrote/cybersand/actions/runs/46175797719/artifacts/15276792408):
inner ZIP `CyberSand-PUBPRES-Mainline-Windows-a621611baeb6.zip`, **1,480,354,691
bytes**, SHA-256 `407a2de491af081bc7542fab0a1ff32fa6c9e3291fd744e5e35ba0e121a00d13`.
The manifest and all dependencies are in that single evaluator. The [original
execution evidence](https://github.com/techrote/cybersand/actions/runs/46182063990/artifacts/15279641622)
includes the additional passed LLD command/source/dependency audit.
The [final custody ledger](https://github.com/techrote/cybersand/blob/ebf9a089592b5a1e01074a7ab4d56821a60d92b1/docs/audits/pubpres-delivery-recovery-20261128/delivery-custody-final.md)
and [physical evaluation/promotion route](https://github.com/techrote/cybersand/blob/ebf9a089592b5a1e01074a7ab4d56821a60d92b1/docs/audits/pubpres-delivery-recovery-20261128/owner-evaluation-and-promotion.md)
bind the immutable manifest, original observations, independent audit and
outstanding owner decisions. The full extraction's legacy `offline_authoring`
label establishes compiler/source custody, not network isolation; the focused
firewall witness supplies the separate offline proof. Future driver receipts
state that boundary explicitly. The observed Lab resource-sampler warnings
leave its resource coverage partial; no missing process sample receives credit.

Qualification driver `4f1e2978e7ecc9666f8114cd93772f4f65faf328` is separate from
that frozen application. Its eleven-file infrastructure delta changes no
runtime application, native, authoring, packaging or launcher inputs. It repairs
the GITHUB_ENV step handoff, canonical compiler filename comparison, and the
fresh-process witness: numeric PID reuse is valid only with distinct OS creation
times and ordered nonoverlapping lifetimes. Seven original application semantic
readers remain byte-bound to the separate A621 checkout. Earlier failed runs
remain failed; their partial results do not replace the complete new execution.
All 26 core gates passed at A621. Native objects retain original build source
`b7c79f072d8d389fb3cc0e3ae0e933e9bc5a9d34` through exact 123-input equivalence,
including an independent check that the driver delta intersects neither
platform's native/build inputs. Hosted Windows software rendering does not
establish physical Windows 11/TITAN RTX owner acceptance. The subsequent
Workshop observation and owner decision are recorded above.

The principal comparison driver now binds its runtime reader implementation to the
measurement source while passing the measured application's explicit root to
the original native verifier. Synthetic publication fixtures retain canonical
LF bytes on Windows. The spawn workflow carries the successful isolated
follow-up's 1,800-second aggregate allowance and 40-minute job ceiling; each
individual process retains its 240-second watchdog.

The delivery workflow explicitly skips the general three-source performance
matrix until the observer/input contract is repaired and its controls pass.
Skipped comparison jobs provide no performance acceptance. This does not remove
any application, packaging or independent extraction prerequisite. The
[observer repair boundaries](../audits/pubpres-delivery-recovery-20261128/performance-observer-repair-boundaries.json)
record the exact step/input-admission, semantic tick, physics-only publication,
held-completion origin and reader-role corrections still needed. A separately
reviewed [isolated Python adapter](https://github.com/techrote/cybersand/commit/8adfdd25a99e3ecd201eeb82d4e4d92f4be3cc10)
passes twenty synthetic controls, but is not wired into this campaign. Actual
Godot positive/negative controls, complete input-boundary equivalence and
pause/manual-Step/resume evidence remain NOT RUN; no new comparative result or
broad non-regression claim exists.
See the
[initial recovery review](../audits/2026-11-28-pubpres-delivery-recovery-review.md)
for local validation limits and the
[residual correctness review](../audits/pubpres-delivery-recovery-20261128/residual-correctness-review.md)
for the retained history-exhaustion omissions, repeated poses and legacy budget
refusals. These inspections grant no new physical owner acceptance.

The [exact original compiler reproduction](../audits/pubpres-delivery-recovery-20261128/original-compiler-reproduction.json)
admitted all 13,764 compiler files against the failed archive and reproduced
`collect2`'s missing-linker error on Unicode installation paths, including the
real Materials Lab World build. The linker exists and GCC's program readback
resolves it; inherited GNU search overrides were empty. Successful binary
execution in the spaces/nested controls did not earn qualification when the
original observer lacked complete process evidence.

**Earlier UTF-8-only candidate, before the LLD correction:** the shared Windows
copier applies a per-process UTF-8 Fusion manifest to the exact copied GNU 14.2
UCRT tools. It does not change system locale, owner PATH or compiler instruction
sections. The [resource transformer](../../tools/ci/portable_compiler_utf8.py)
pins originals, preserves other resources and records derived hashes; portable
verification works independently of the extraction directory. Compiler search
and include overrides are cleared from the package environment. Production
native runtime inputs and Materials Lab's isolated World backend are unchanged.
The focused witness compares six corrected paths with an untouched original
Unicode negative control, and executes the real Lab backend with verified
outbound blocks for its tools and both generated World probes. Neither that
candidate implementation nor a local resource-API control is an extracted
evaluator pass. The complete newly built archive remains a separate gate.

The [first hosted candidate attempt](../audits/pubpres-delivery-recovery-20261128/utf8-first-hosted-refusal.json)
refused preparation because Windows resource updating changed a non-resource
section identity in `bin/as.exe`. No corrected compiler or Lab execution was
credited. A bounded PE mismatch receipt now preserves before/after section and
header diagnostics while retaining that refusal. The
[observed resource insertion](../audits/pubpres-delivery-recovery-20261128/utf8-resource-insertion-diagnostic.json)
shows that Windows added `.rsrc` to the originally resource-free assembler and
moved the final, byte-identical `.reloc` table together with its loader-directory
pointer; all preceding compiler code/data sections remained identical. That
observation does not authorize unrelated PE changes. Original Unicode retries
grant only failure-behavior evidence, with unobserved `collect2` paths explicit;
every successful candidate control still requires the actual complete compiler
chain. The original core PE population is now inventoried before preparation so
later refusals retain the other tools' original section/resource identities.

The candidate transformer now admits only that exact structural transition for
registered original executables: a new read-only `.rsrc` immediately before an
intact terminal `.reloc`, with a coherent relocation-directory move and bounded
header deltas. Every preceding section and the entire relocation payload remain
byte-identical. Preparation records unmodified-header and payload proofs;
independent verification binds them to the prepared PE, full resource inventory
and derived hash. All unrelated changes still refuse. The
[local correction controls](../audits/pubpres-delivery-recovery-20261128/utf8-relocation-correction-local.json)
provide local evidence only; focused Windows and complete extraction remain
separate required gates.

The [next focused run](../audits/pubpres-delivery-recovery-20261128/utf8-linker-file-open-refusal.json)
passed those metadata proofs and four non-Unicode compiler paths. On Unicode
paths `collect2` now starts bundled GNU `ld`, which then fails opening the
bundled startup objects and libraries. This is a further real linker failure,
not a successful portable authoring control. The exact original linker reports
GNU Binutils 2.44; its source contains the documented multibyte-path/wide-buffer
separator defect. The candidate repair retains GCC 14.2 and its runtime libraries
and adds a source-pinned GNU-compatible LLVM linker selected only for verified
packaged Materials Lab commands. No production native runtime input changes.
Its bundled DLL closure, licences and command selection require independent
verification and the same complete focused/extracted qualification.
The [LLD local controls](../audits/pubpres-delivery-recovery-20261128/lld-candidate-local-controls.json)
record successful real compile/link/execute from a combined Unicode path,
actual DLL-complete linker staging/version readback, and positive/negative
receipt tests. They do not establish a hosted or complete extracted-package pass.

**Hosted focused compiler/authoring gate passed:** the
[source-bound Windows witness](../audits/pubpres-delivery-recovery-20261128/focused-windows-success.json)
compiled, linked and executed in all six installation layouts, observed the
packaged GCC/assembler/collect2/LLD paths, and completed the real reference and
candidate Materials Lab World comparison. Verified per-executable outbound
blocks covered authoring tools and both generated World probes. The three
untouched original Unicode controls reproduced their expected failure and
provide negative-control credit only. The corrected archive's separate complete
extraction campaign now passed as recorded above. The
[infrastructure failure ledger](../audits/pubpres-delivery-recovery-20261128/infrastructure-failures.json)
retains the initial workflow/fixture/lint failures; no skipped check is counted
as passing.

The three-source performance comparison runs from a committed
[`pubpres-measurement-request.json`](../../.github/pubpres-measurement-request.json)
on the dedicated `codex/pubpres-measurement` branch. Its
[Windows workflow](../../.github/workflows/pubpres-measurement.yml) binds the
candidate to the exact frozen and Water producers, checks out each source,
and admits the original native objects and official engine before launching. Each registered case runs accepted main, the previously owner-evaluated
application and the exact candidate in M/P/C/C/P/M order. A transaction records
the real Rapier completion clock separately from a later observer callback.
The review retains exact step-addressed input, early physics-only packets,
held-work ownership, repeated native ticks and all fifteen equal-step pair
comparisons. The accepted-main comparison times the same post-completion
hook on both applications. Both PUBPRES sources also expose a common physical
completion clock. [Clock evidence and interpretation](../audits/pubpres-delivery-recovery-20261128/measurement-completion-clocks.md). A timing comparison requires all six original arms. The original
[failed performance campaign inspection](https://github.com/techrote/cybersand/actions/runs/46148434896)
and the [reader controls](../audits/pubpres-delivery-recovery-20261128/measurement-reader-scope-review.json)
record the failure boundary and the independently checked correction.

## Owner route and subsequent ObjectShard integration

The [complete Windows owner playtest](../audits/2026-11-28-pubpres-mainline-owner-route.md)
provides the sixteen-step route, exact launcher and control names, recorder
switches, saved-start semantics and residual manual-Step reproduction limits.

Start with **Open Wave 512.cmd**, spawn and pilot Needle, enable Thruster fire,
try Follow/free cameras, and compare initial/warmed spawn and respawn. Paint
while running, pick and manipulate visible actors, then use **Open Mixed
2048.cmd** for active Water/Fire and sustained play. **Open Persistent Areas.cmd**
exercises fresh and prepared area travel. Return to ordinary Workbench for
Strata optical/layered authoring. Save start, close normally, reopen the same
launcher and load start. Collect diagnostic evidence after closing.

ObjectShard M4 remains a separate active development branch. The
[shared-contract handover](../audits/pubpres-mainline-convergence-20261128/objectshard-integration-handover.md)
identifies frozen source, shared files, anticipated conflicts, transaction and
presentation fences, recommended integration order and uncertainty. A read-only
merge preview is not combined-source execution qualification. PUBPRES adds no
competing transaction owner and does not absorb unfinished M4 or unrelated M5.

Consequential implementation, independent review, local, hosted, extracted and
physical results must remain separately identified in the dated mission ledger
and PR description. Explicit owner authorization, resulting-source acceptance,
applicable Native/GDExtension/Documentation/Palette gates and runtime custody are
required before any later mainline promotion.
