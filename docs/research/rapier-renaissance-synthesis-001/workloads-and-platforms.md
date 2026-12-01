---
title: Rapier synthesis workload and platform evidence
status: Current
document-kind: reference
scope: Prior source-bound evidence and the real-World prototype corpus; Draft/HOLD
last-reviewed: 2026-11-30
related-documents: [../../../tools/rapier_synthesis/workloads.json, ../../../tools/rapier_synthesis/run_workloads.py]
---

# Workload and platform evidence

**Retain accepted patched Godot Rapier 0.35.2 for the production prototype.
Strengthen explicit owner-thread stepping with generation-fenced commands and
copied observations. Use one source/lock/patch lineage across desktop and Web,
with explicit target feature profiles.**

Godot Rapier 0.36.1 remains a credible upgrade target. Its independently reproduced
static-compound removal failure intersects CyberSand's actual terrain delta path,
so passing ordinary trajectory controls cannot qualify that replacement. A
general direct-Rapier rewrite or merged native/Rayon pool has no demonstrated
whole-application benefit sufficient to justify replacing working ownership.

## Exact evidence populations

| Investigation | Reviewed head | Actual contribution |
| --- | --- | --- |
| [#808](https://github.com/techrote/cybersand/pull/808) | 5e3c44ee47e9a183af25dd4af3a872ed5661bfa2 | Mechanical controls, version differences, compound-lifetime failure, prospective patch |
| [#809](https://github.com/techrote/cybersand/pull/809) | 9412623a92bf42e7130721d0a030b2a21379befb | Real Workbench cost, geometry/mass/constraint failures, fluid and continuation controls |
| [#810](https://github.com/techrote/cybersand/pull/810) | ac8cd18ce40d0a55d238e76f3324a5166b0066e5 | One-source native/Web builds and actual candidate interoperability |

All three used accepted main 2e8d81dd9510657e537e52a6e9e493e9576bf89c as their
control. R03's upstream candidate is 7bd25b62de20078419f059e6a157df5ded350902,
Godot Rapier 0.36.1. Accepted addon 0.35.2 contains Rapier crate 0.35.1; addon and
crate versions are distinct identities.

## Findings that decide the backend and workload boundary

[#808 foundation mechanics](https://github.com/techrote/cybersand/blob/5e3c44ee47e9a183af25dd4af3a872ed5661bfa2/docs/research/rapier-renaissance-001/experiments/foundation-mechanics.md)
retains 144 successful measurements: 16 cases, three runtime/worker arms, three
repetitions. Fourteen cases share recorded mechanical observables; fixed-wall CCD
response traces differ in two. Modern contact-impulse reporting corrects an old
approximately 1.25-times mass-times-gravity-times-dt result. Sleeping contact
reports remain cached. Force/damage consumers must retain the original solver
step and freshness instead of replaying cached impulses as new events.

[Static-anchor removal](https://github.com/techrote/cybersand/blob/5e3c44ee47e9a183af25dd4af3a872ed5661bfa2/docs/research/rapier-renaissance-001/experiments/query-anchor-removal.md)
is a direct migration blocker. Removing shape zero from a static two-rectangle
body in official 0.36.1 leaves both query-visible and physically supporting ghost
geometry. Removing shape one works. Accepted patched 0.35.2 passes matching
controls. Source explains an addon handle-lifetime failure: the anchor record is
erased before its collider is destroyed. The proposed destroy-before-erasure
patch was not built or qualified by that report. This is not a proved Rapier-core
deletion defect.

[#809 ordinary application controls](https://github.com/techrote/cybersand/blob/9412623a92bf42e7130721d0a030b2a21379befb/docs/research/rapier-renaissance-002/application-findings.md)
exercise public Apply/Play/Pause/Step on a 24-body, 22-joint mixed workshop.
Local throughput around 29–30 completed steps/s accompanies approximately 0.5 ms
inclusive Rapier steps and 11–14 ms native ticks. Raising callback cadence
yielded about 33–37 steps/s with fixed dt and equal selected mechanical traces.
Hosted campaigns observed approximately 30 or 60 steps/s on different virtual
CPUs and observer revisions. These identify scheduling/native work as important,
not owner-hardware capacity or a universal solver bottleneck.

[#809 computational evidence](https://github.com/techrote/cybersand/blob/9412623a92bf42e7130721d0a030b2a21379befb/docs/research/rapier-renaissance-002/computational/measured-results.md)
contains 165 fresh-process runs, including nine invalid-joint controls. At 512
free bodies, median inclusive step was about 327.5 microseconds; three state reads
per body took 317.5 microseconds and eleven-value packet packing 214 microseconds.
Naturally sleeping bodies still incurred readback and packing. Direct-state
object access was slower in the paired narrow experiment. Measure real transfer
cost before replacing an interface merely because another API has fewer calls.

The [structural synthesis](https://github.com/techrote/cybersand/blob/9412623a92bf42e7130721d0a030b2a21379befb/docs/research/rapier-renaissance-002/executive-synthesis.md)
preserves important independent failures. Detached rebuild retained a nominal
PIN type but lost its physical effect, reaching about 48 cells of anchor error.
Unchanged geometry with opposite Cargo COM shifts developed approximately
0.595-cell support gaps/penetration. One indivisible 2,048-shape terrain chunk
replacement took approximately 4.983 seconds despite a cooperative budget.
Equivalent collider covers changed buoyancy. Scheduler changes cannot by
themselves repair these contact, constraint, representation and fluid-model defects.

## Workload taxonomy and concrete handoff

| Workload | Authority | Mechanical boundary |
| --- | --- | --- |
| Sand, liquids, smoke, combustion, erosion, growth | Native cellular World | No per-cell Rapier bodies. Copied occupancy and bounded material-response packets. |
| Small loose debris | Native material policy | Promote only when coherence/contact warrants body and collider overhead. |
| Coherent vehicles and actor parts | Main-thread physics owner | Fixed-dt command admission, declared geometry/mass, copied observations. |
| Articulated machinery, suspension, turrets | Physics owner and explicit constraint graph | Preserve working joints, anchors, limits, motors and collision exclusions through replacement. |
| ObjectShard structures and large fragments | Native material identity plus staged mechanical ownership | Native owns material; promoted coherent shards own live Rapier poses. Acknowledged demotion/retirement returns material by declared policy. |
| Destructible vehicles and filled containers | Hybrid transaction | Recompute material moments and qualify COM/contact refresh before geometry acknowledgement. |
| Buoyancy and aerodynamic fields | Native/coupling model | Integrate declared forces over physical geometry, then apply once through the owner. Rapier is not the fluid/atmosphere field. |

**ObjectShard's next implementation is a geometry/mass transaction**, not a pool
rewrite: preserve or explicitly rebuild its working constraint graph; invalidate
affected contacts on COM change; install geometry completely; acknowledge the
native revision only after valid publication. Pair unchanged-mass/opposite-COM
controls, actual pin-anchor measurement, first-shape deletion, failed
reconstruction, repeated retirement and capacity recovery. Charged native area
and fragment demotion remain independent native policy. Increasing solver threads
does not release native area.

Pixelboats, PixelTanks and PixelFlyers should consume the same generation-bound
command/publication session. Their adapters contribute bounded impulses/forces,
geometry revisions and constraints. They must not invent their own step authority,
worker-thread Godot calls or fresh interpretations of cached contact impulses.
Hull buoyancy, wheel/track contact and aircraft damage remain workload-specific
policies over this common owner boundary.

## One sustainable source lineage

[R03's final report](https://github.com/techrote/cybersand/blob/ac8cd18ce40d0a55d238e76f3324a5166b0066e5/docs/research/rapier-renaissance-r03/platform-architecture.md)
supports one pinned source/lock/ordered-patch lineage with target features. It
does not support identical Cargo features on every platform.

| Platform | Execution policy | Established evidence and limits |
| --- | --- | --- |
| Windows/Linux native | Owner-thread step; native Rapier parallel only under a qualified reliability policy | R03 built both targets; Linux passed 100 reset cycles and 36,000-tick endurance. Windows desktop execution remained unproved by R03. |
| Web compatibility | Same authority, commands, identities, fixed-step laws; no pthread/Rapier-parallel assumption | Candidate ran in Linux Chromium and Windows headed Firefox under isolated and plain hosting. |
| Web threaded | Same semantics; engine/native shared-memory participation is allowed; Rapier initially sequential | Candidate ran under isolation; plain hosting correctly refused before startup. Browser worker counts do not prove solver parallelism. |
| Profiling | Explicit separate diagnostic artifacts | Feature provenance and measurement overhead require independent qualification. |

R03 recorded zero numerical delta at 61 samples between accepted/candidate in its
bounded native RID fixture. This coexists with #808's changed CCD trace and ghost
collider because the workloads exercise different operations. No universal
cross-version/platform bitwise equality follows.

Git commit/tree/blob identity is primary source identity; R03 observed different
raw Cargo text hashes across hosts despite the same source lineage. Artifact
hashes remain raw-byte SHA-256. Keep built, structurally valid, runtime-smoked,
qualified and accepted states separate.

## The new real-World prototype corpus

[workloads.json](../../../tools/rapier_synthesis/workloads.json) defines zero,
one, eight, 32, 64 and 256 bodies; resting fragment proxies; coupled sand;
an actual PIN mechanism; a three-body vehicle; released-joint breakup;
native terrain-anchor removal; and 2,048-cell-wide terrain. It runs
CyberNativeCellWorld, the new owner-session subclass of the production bridge,
real scene-tree bodies, real constraints and real native terrain publication.
The empty case uses a real empty Rapier space because the bridge intentionally
refuses an empty body list.

The probe admits velocity/impulse commands through generation/sequence/step
envelopes, verifies no immediate physical mutation, advances the owner, validates
publication identity and completed step counts, and measures native work and
coupling. The breakup specimen releases actual pins while preserving immediate
pose/velocity; it is not ObjectShard material fracture. Circular wheels retain
the accepted conservative rectangular native occupancy approximation.

The fresh-process runner verifies selected runtime hashes, records source/Git/
engine identity and exact commands, rejects runtime diagnostics, missing terminal
markers and incomplete work, and preserves failures. Timing phases include
geometry mutation, inclusive bridge step, packing/native preparation, native
tick, response application, command admission-to-execution and publication.
Broadphase cost, worker occupancy, scheduler wait, rendered frame tails and GPU
completion remain unmeasured. No values are invented for them.

## Completed local workload evidence and custody

The first completed corpus passed **56 of 56 fresh processes**: all 13 cases,
two repetitions each, at native worker counts one and four, plus matched legacy
bridge controls for 32 and 256 bodies. Every case repeated its selected body
trace exactly; those selected traces also matched between one and four native
workers. The two legacy control traces matched their owned-session equivalents.
This is a bounded sampled-body comparison, not proof of full cellular-state or
cross-platform determinism.

The eight-body PIN mechanism's maximum measured anchor separation was
0.496677160263062 pixels; the vehicle's was 0.00809367652982473 pixels. Terrain
anchor deletion passed both query and physical-support checks: removing the
first rectangle dropped its body while the retained second rectangle continued
supporting its body. Joint release preserved immediate pose and velocity.

The ownership boundary has measurable cost. These are the medians from the two
separate fresh processes in each arm, in microseconds; runs were not a controlled
hardware qualification and the whole bridge measurement includes more than the
Rapier solve.

| Bodies | Legacy inclusive bridge | Owned inclusive bridge | Legacy complete coupled transaction | Owned complete coupled transaction |
| --- | ---: | ---: | ---: | ---: |
| 32 | 196 / 217 | 301 / 301 | 1497.5 / 1476 | 1601 / 1745 |
| 256 | 729.5 / 734.5 | 1139 / 1190 | 5433.5 / 5598 | 5829 / 5805 |

The architecture is a correctness and lifecycle choice. This prototype does not
demonstrate a solver speedup. Publication allocation/copying and validation
should be optimized only with these semantics retained and the owner's Windows
workload measured. These transaction times do not describe Workbench display
cadence, rendered frame tails, or the owner's target system.

All 56 processes used owned-session source SHA-256
1dcf98380fe7696db0cdc1a2a3c98ee4210cb233ba9b1979c747a410bb7e5637.
Later adversarial owner testing found and fixed admission while native terrain
publication remained pending. None of these 56 cases advanced with pending
terrain, but their results remain bound to the earlier source.

**Custody limitation:** the complete local JSON corpus (approximately 5.739 MB)
was collected and checked before a second executor loss. This lane did not
complete a durable remote transfer of those original files. The
[recovered observation record](../../audits/2026-11-30-rapier-renaissance-synthesis-001/workloads/recovered-observations.json)
preserves only fields actually observed in tool output; it is explicitly not
a substitute for original raw receipts. No lost per-run hashes or distributions
are reconstructed from memory. The legacy comparator was recovered from its
retained pre-comparator source and requires fresh execution.

The final-source orchestration attempt subsequently passed import, backend
preflight, manual coupling, the native Web-host suite and owner-session suite.
Execution transport was lost during reconstruction. That attempt is incomplete
and supplies no passing final-source campaign or physical qualification claim.

The orchestration gate verifies the selected engine and native/Rapier artifact
bytes, all 115 retained native inputs, and the Rapier backport's source/build
provenance. It hashes tracked Godot/native inputs and mission apparatus before
and after execution, excluding generated caches; CI additionally requires the
relevant source to match its declared Git commit. Linux and Windows jobs preserve
failure logs and bounded timeouts. Four local runner controls passed before the
reset: ordinary success, error text with exit zero rejected, missing terminal
marker rejected, and intentionally blocked child terminated and joined. Those
controls too require durable hosted reproduction if relied upon as release
evidence. A native Web-host fixture does not count as actual browser execution.

## Preserved initial interruption

Before the shared executor was lost, the first bridge-based specimen's Python
runner compiled and its whitespace check passed. Exact Godot
4.7.stable.official.5b4e0cb0f loaded accepted Rapier, then the one-body process
ended with SIGKILL (-9) after 4.93555 seconds without runtime diagnostics or a
terminal result. The runner's timeout was 60 seconds and did not cause that
termination. A later check-only process had not completed before transport loss.
No cause was established; this is neither a backend diagnosis nor a passing test.

Verified engine SHA-256:
f85bbc6b15e22416c7d797cd60b63286dd67b9cb13498847056c18520ae55a75.
Verified selected Linux Rapier:
566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a.
Verified native:
c35f1b936b1bb68a3a386cf7b2f2bb1be71e00e5402908935805a54fdbc62c4d.

Temporary files were lost with the executor. The observed attempt fields are
preserved separately; a complete lost receipt/hash inventory is not invented.
The reconstructed specimen now targets the owned session and is a new source
identity. Later completed executions must retain their actual source and runtime
identities and must not relabel this interruption.
