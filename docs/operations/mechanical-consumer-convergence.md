---
title: Mechanical consumer convergence and evaluation
status: Current
document-kind: runbook
scope: Opt-in cumulative mechanical consumer successor, qualification and Draft/HOLD Windows delivery
canonical-for: [mechanical-consumer-convergence, mechanical-consumer-evaluation]
last-reviewed: 2026-12-03
related-documents: [rapier-production-convergence.md, ../architecture/mechanical-consumers.md, ../architecture/mechanical-consumer-adapters.md]
---

# Mechanical consumer convergence and evaluation

[Draft PR #886](https://github.com/techrote/cybersand/pull/886) on
`integration/rapier-mechanical-consumer-convergence-005` is a cumulative successor
to #863, stacked on `integration/rapier-production-convergence-002` for focused
review. It remains **Draft/HOLD**. Physical Windows owner acceptance, Ready
promotion and mainline merge are separate decisions; none is granted by an
automated workflow or an in-application observation button.

## Source and architectural boundaries

The [authenticated source register](../audits/rapier-mechanical-consumer-convergence-005/source-register.json)
records production `44a31859`, donor #885 `1ac591e5`, ObjectShard #851 `7d8dee03`,
accepted main `7b991938` and the original qualification runs. The donor contributes
its additive research apparatus. Native M4 adoption is selective and described
in the [native adoption ledger](../audits/rapier-mechanical-consumer-convergence-005/native-adoption.md).
Vehicle integration uses common components and representative donor force laws;
complete PixelBoats, PixelTanks and PixelFlyers application histories are not merged.

The selected stack remains Godot 4.7, addon 0.35.2 and Rapier2D 0.35.1, including
the cooperative deferred-BVH join correction. Live physics remains main-thread
owned. Native workers and Rapier workers remain independent. Structures stay off
by default; material IDs, save schemas, renderer defaults, ordinary Workbench
compatibility and the 32,768-rectangle bound are preserved.

## Implemented consumer contracts

The [mechanical contract](../architecture/mechanical-consumers.md) defines
generation/roster-fenced dynamic membership, geometry revisions, detached
observations and 1–16 segments within one native semantic interval of 1/60 second.
Native prepare/commit/complete use the actual `CyberNativeCellWorld`; native
lease and generation readback replace synthetic caller acknowledgements.
An interval with neither consumed time nor committed native effects may cancel.
Actual native authoring, ignition, material transfer and fragmentation remain
committed even before the first solver segment. Native ownership and material
revisions are compared against the interval's initial frontier; a reversible
Prepared reservation alone is not a material commitment. Consumed time and
native effects remain separately recorded, and an unrecoverable partial interval
requires explicit owner/World replacement.

The scene-backed ObjectShard owner performs actual native inventory admission,
mechanical geometry readback, activation acknowledgement, motion continuation,
geometry acknowledgement, fragment admission and supported reabsorption. It
retains exact native material ownership; a mechanical capture alone cannot save
or reconstruct that material World.

The [shared adapter contract](../architecture/mechanical-consumer-adapters.md)
defines force/impulse application points, torque, completed velocity reads,
finite rotary/axial actuators and supported semantic reconstruction. Prepared
segment command reads distinguish the previous observed duration from the next
command duration. Synchronous delivery avoids a redundant capture boundary;
deferred plans retain independent preparation and submission validation.

## Qualification sequence

1. Build and verify native Linux/Windows libraries against every compiled input
   and the pinned compiler/dependency manifests. The selected backend archives
   are independently verified and remain unchanged.
2. Run the complete cumulative application registry, including all predecessor
   rows and the new native, roster, lifecycle, ObjectShard and vehicle cases.
3. Replay all eleven original #885 cases with their exact registry bytes,
   assertion populations, expected unsupported outcomes and differential rows.
   The original donor isolation runner remains unchanged.
4. Execute actual-native interval numerical controls and population/worker
   matrices. Keep semantic ticks, solver segments, mechanical/native costs and
   graphical presentation distinct. Component-level improvements do not imply
   end-to-end throughput gains.
5. Qualify graphical scenes and assemble the portable evaluator only after the
   complete Windows application, donor and interval gates pass. The independent
   Windows jobs download/extract the immutable artifact, verify its sealed
   payload and replay its complete application registry from unrelated paths.
6. Prepare committed runtime provenance from the original hosted archives,
   then rerun strict committed-runtime publication and final-source application
   qualification. Candidate execution alone is not runtime publication.

The scoped `mechanical-consumer-candidate.yml` workflow performs candidate
qualification before publication. It does not remove or relax the original
`rapier-production-application.yml` publication checks. All runners are
GitHub-hosted. The native pipeline also retains ordinary, ASan/UBSan and MSVC
families. Original failed executions remain evidence.

## Current evidence and limitations

The corrected native Linux and Windows builds at `b13c59f570` passed all five
jobs in [run 47210660408](https://github.com/techrote/cybersand/actions/runs/47210660408):
both exact builds, the ordinary native family, ASan/UBSan and MSVC. All 129 native
compiled inputs and six build inputs were independently checked against the
cumulative source. Linux SHA-256 is
`55b4387e1f62c46f68a0ef0b27fa9509e9c92ca2cb9e4bdaa1d4c824f43f594d`;
Windows SHA-256 is
`fe88c44f8dbaa8c5870789c9d69d6c766565b1dbfefb16f33949f18a4706b6f3`.
These build results remain distinct from full application and runtime publication
gates. Earlier runs 47198030560 and 47206602857 remain historical evidence;
they do not contain the final zero-time native commitment correction.
Local GCC 14 runs are development diagnostics and do not substitute for the
pinned-toolchain campaign.

The [backend ledger](../audits/rapier-mechanical-consumer-005/backend-intake.md)
and [performance baseline](../audits/rapier-mechanical-consumer-convergence-005/backend-performance-baseline.md)
retain historical adverse results. The latest fixed-target CCD experiment still
fails its original penetration threshold, and transverse-target misses remain.
No new CCD patch is selected. A green research workflow that preserves failed
child processes is not a physical pass.

The [actual-native segmented collision matrix](../audits/rapier-mechanical-consumer-convergence-005/segment-collision-development-001.json)
retains the four original Collision Bench fixtures and adds a fixed-wall gap
negative control. Its 50 local cases use 1/2/4/8/16 segments and 1/6 native
workers. The crossing target responds with two or more segments, while both
near-miss controls remain free motion. The small circle still fails the unchanged
0.25-pixel fixed-wall bound at every segment count; two segments increase measured
penetration from 1.5231 to 1.7842 pixels. The 56,384 passing apparatus checks prove
the execution and accounting boundaries, not general CCD correction. The full
application registry preserves each physical classification separately.

The [matched ordinary-route baseline](../audits/rapier-mechanical-consumer-convergence-005/owned-legacy-comparison.md)
retains 304 actual processes and 250,584 physical checks with identical original
observations. Its local median owned/compatibility throughput ratio is 0.953612;
18 of 38 profiles remain below 0.95. Shared-host timing contention is explicit,
and no claim of legacy-equivalent throughput follows from this result. The
[interval population campaign](../audits/rapier-mechanical-consumer-convergence-005/interval-numerics-and-populations.md)
separately covers 0–256 bodies, active/sleeping states, native workers 1/2/4/6,
segment accounting, independent mass/COM/inertia oracles and resource retirement.
The [actual material population campaign](../audits/rapier-mechanical-consumer-convergence-005/object-shard-performance.md)
adds 32 profiles with real Wood, native terrain contacts, naturally observed
sleep states, progressive geometry mutation and continuing fragments. Its
nested native/solver timings are labelled so they cannot be added as disjoint
costs. The complete application registry runs this campaign on both platforms.

The Architectural Generator A+B failure was a stale selected-backend identity
in its publication apparatus. The correction preserves independent byte pins
and original artifact/build-manifest verification. Its successor
[source qualification](https://github.com/techrote/cybersand/actions/runs/47198038508)
passes; no generator requirement was weakened.

The documentation failure at `b13c59f570` in
[run 47210668633](https://github.com/techrote/cybersand/actions/runs/47210668633)
identified two focused architecture documents missing from the current retrieval
corpus. Both documents are now indexed, along with this runbook. The original
documentation validator and its 33 frozen retrieval questions are unchanged;
this correction does not reclassify the failure as a physics result.

The first complete cumulative candidate, `5ae644a939`, passed all 81 application
cases and ten graphical cases on both platforms in
[run 47216745428](https://github.com/techrote/cybersand/actions/runs/47216745428).
The original process receipts and logs were independently reconciled; its fresh
Windows extraction also passed the complete 81-case registry. Its separate
graphical archive review failed, however: after deliberately cleaning generated
products, the new consumer check invoked a script without the cold project import
already performed by every shipped launcher. ANGLE rendering initialized, but
Godot's global script classes were unavailable. The corrected reviewer performs
that same extracted-engine import before each cleaned consumer case, requires
natural successful completion, and retains all graphical and payload-integrity
checks. A local paired control preserves the direct-script failure and successful
import followed by both ordinary consumer scenes. The failed archive review is
not an evaluator delivery pass. The successor source must run the complete gate.

The same candidate's
[documentation gate](https://github.com/techrote/cybersand/actions/runs/47216753166)
correctly refused an unrecorded protected `native/src/world.cpp` transition.
The cumulative native adoption includes shared lifecycle helpers, optional
material ownership hooks and an ordinary trapped-Acid wake-scheduling correction.
It therefore requires a reviewed compatibility transition and behavior evidence,
not a regenerated frozen lock or a claim that every legacy trace is unchanged.
The [candidate correction record](../audits/rapier-mechanical-consumer-convergence-005/candidate-001-corrections.json)
preserves these two distinct failures and the original artifact identities.

The [reviewed native transition](../audits/rapier-mechanical-consumer-convergence-005/material-world-transition.md)
now covers both the World change and the additive, read-only stored-material
census. It preserves the frozen lock, authenticates all 27 protected sources,
and retains 71,068,889 formula comparisons, six poison controls, 16 unchanged
complete chemistry traces, 36 unchanged negative World controls and the nine
reproduced trapped-Acid stalls corrected by the selected implementation.

Independent first-candidate timing readback retains median owned/compatibility
throughput ratios of 0.943932 on hosted Linux and 0.922679 on hosted Windows;
20/38 and 26/38 profiles respectively remain below 0.95. The common synchronous
consumer adapter improves its separate matched command-delivery boundary, but
that does not establish end-to-end legacy parity. The
[Windows process attribution correction](../audits/rapier-mechanical-consumer-convergence-005/windows-memory-attribution.md)
also records why the first interval campaign's console-wrapper counters cannot
be reported as engine memory. The successor requires a live authenticated GUI
child and retains unavailable samples explicitly.

The destructible glider's matched native-worker runs repeat within each platform,
and the original Windows trace repeats exactly after independent extraction.
Cross-platform trajectories are numerically sensitive: the retained late
four-segment checkpoints differ by up to 8.82 cells horizontally and 4.86
vertically, with different final fragment orientations. Material totals and
authored mass/COM/inertia remain exact, and both platforms meet the existing
landing/contact predicates. This does not establish platform-independent flight
trajectories; the original differences remain qualification evidence.

The second complete candidate, `321bb67ccd`, again passed all 81 application
cases on Linux and Windows, including the new 2,072-check chemistry suite and
its continuous same-World gravity, corrosion, separation, wake and return
sequence. Its documentation and protected-material compatibility gate also
passed. The Windows job still failed one of sixteen process-memory tests: the
miniature fixture never exposed its identity receipt, and its original child
diagnostics were lost. All 275 actual Windows interval, numerical and control
processes separately authenticated the real engine child and retained positive
memory samples. The [second correction register](../audits/rapier-mechanical-consumer-convergence-005/candidate-002-corrections.json)
keeps that failed gate distinct from the actual sampler results. The revised
fixture uses the exercised command-line transport and retains diagnostics before
assertions. Evaluator assembly now explicitly requires the memory gate to pass.

Independent image inspection also found that the original Windows material
smoke wrapper produced 1028-by-578 captures despite its command-line resolution.
The successor explicitly sets its actual root viewport to 1920-by-1080, as the
vehicle wrapper already does. This changes the capture viewport, not image
pixels after rendering or the ordinary renderer default. Fresh Windows images
and the unchanged independent size/integrity checks remain required.

A [focused native glider latency baseline](../audits/mechanical-consumer-convergence-005/vehicle-glider-latency-001.md)
retains a separate adverse consumer measurement on source `321bb67ccd`: one
native worker, four segments and the original 600-turn damage/landing sequence
produced 19.955 ms median, 60.500 ms p95 and 163.793 ms worst public-turn latency
on the shared Linux executor. The physical trace and exact 269 remaining Wood
cells passed. This neither measures graphical FPS nor predicts the owner's
machine, and it prevents the generic-body matrix from being presented as a
demonstration of interactive destructible-aircraft performance.

The selected [narrow allocation correction](../audits/mechanical-consumer-convergence-005/vehicle-glider-allocation-001.md)
retains the fresh native frame privately and gives the force planner a detached
shard-only view. Every native, live-property and command-frontier check remains.
The interleaved baseline/candidate/candidate/baseline experiment preserves all
600-turn physical traces exactly; mean median and aggregate-call ratios are
0.906 and 0.910. The p99 ratio is adverse at 1.113, and the earlier adverse pair
is also retained. The unchanged 40,420-check material-flight suite passes locally.
A separate eleven-check mutation-isolation driver is appended to the cumulative
registry, preserving all original 81 rows and requiring 82 cases in the successor
and its independent extraction. This is a bounded allocation improvement, not
interactive parity or a relaxed native observation boundary.

## Owner experience

The Physics Workshop links to Vehicle mechanics and Destructible matter plus
native segments, alongside its existing Workbench, collision and reconstruction
benches. The vehicle workshop has Water/propulsor, virtual-track, distributed
flight-force, finite-rotary, actual native Sand-boom and destructible Wood-glider
specimens. Pause, step, fresh World, worker
selection and supported capture/reconstruct exercise ordinary application paths.
The Water specimen is explicitly a pressure/propulsor interaction in zero gravity;
it does not claim complete buoyant-vessel equilibrium or full PixelBoats migration.

The glider uses actual native Wood inventory and the unchanged distributed flight
model through the shared adapter. Progressive explicit native edits replace its
geometry and mass properties; severing the tail admits another body with its own
surviving aerodynamic regions. Both continue through bounded mechanical segments
and contact native terrain. The specimen does not replace the complete
PixelFlyers structural-support, linkage or atmosphere application contracts.

The [destructible-material workshop](../audits/rapier-mechanical-consumer-convergence-005/object-shard-workshop.md)
provides 0/1/2/4/6/8/12 bodies, 1/2/4/6 native workers and 1/2/4/8/16 mechanical
segments. Its ordinary-scene smoke covers twelve bodies falling into contact,
a real split to thirteen, an impulse, repeated Acid through collider retirement
and an empty roster, Lava ignition, replacement and natural launcher return.
Optional diagnostics expose geometry, occupancy and interval boundaries. This
opt-in route leaves the ordinary Structures-off default unchanged.

The delivered `READ-ME.md` and immutable package manifest bind controls to the
actual candidate source. Target owner hardware remains Windows 11, Ryzen 5 5600X,
TITAN RTX and 1920×1080 with the Compatibility renderer. Hosted Windows execution
cannot establish physical owner acceptance or human handling quality.

## Integration order and disposition

Admit the selected #863 foundation and its explicit numerical limitations first.
Then review this successor's native ownership contract and coherent-material
adapter together: neither half alone grants material continuity. Shared vehicle
adapters can follow once their representative commands and lifecycle gates are
qualified. Each complete vehicle application still needs its own migration and
environmental interaction campaign. Independent material, native-performance,
Workbench and Web programmes require compatibility review, not branch unions.

**Disposition: Draft/HOLD pending the source-specific admission register in the
principal PR.** That register must separately record foundation,
ObjectShard, shared vehicle architecture, complete vehicle applications, runtime
publication, evaluator delivery, physical owner evaluation and mainline readiness.
