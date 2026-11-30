---
title: RR002 constraint quality, state transfer and resource experiments
status: Current
document-kind: reference
canonical-for: [rr002-computational-advanced-results]
scope: Accepted-runtime isolated measurements, source-matched packing variant and explicit limits
related-documents: [README.md, measured-results.md, constraint-energy-protocol.md, multiple-space-protocol.md, interface-inventory.md, callback-review.md]
last-reviewed: 2026-11-30
---

# Constraint quality, state transfer and resource experiments

**Measured research, Draft/HOLD.** These experiments retain the accepted Linux
Godot 4.7 and Rapier v0.35.2 binaries identified in the [dossier](README.md).
They do not change the application or select a production solver configuration.
The 123 new successful process runs supplement the 165 runs in the
[initial baseline](measured-results.md). Six are small apparatus smoke runs;
the principal comparisons below use three fresh-process repetitions per case.
All raw inputs, apparatus identities and failures are indexed in the
[evidence manifest](evidence/manifest.json).

Three conclusions matter for backend qualification. Tighter joint anchors do not
necessarily preserve mechanical energy better. Repeated per-proxy property reads
are a specific measurable interface cost, while an earlier broader direct-state
substitution was slower. Additional physics worlds create resident pools and
virtual-memory reservations even when their bodies do little work. None of these
findings alone establishes whole-application throughput or an owner acceptance
threshold.

## Equal-duration constraint and energy experiment

### Question, model and controls

Can a timestep or solver setting improve one mechanical-quality measure while
worsening another? The apparatus releases horizontal chains of identical 8-by-8
pixel squares under gravity `(0,156)` pixels/s², using actual installed pin joints
and an explicit static anchor. It disables self collision, contacts, motors,
fluid coupling, configured linear/angular damping and sleeping. Every retained
row checks that sleeping remains disabled. The first actual step supplies the
mass, inertia, centre of mass and gravity observations used by the independent
energy reducer. For a square of mass one, observed inertia agrees with
`(8²+8²)/12`; the heavy-tip variant changes the final mass to 16.

Each run covers **seven physical seconds**: two seconds of warm-up followed by
five measured seconds. Quality trajectories retain both intervals; timings use
the stated measured window. This avoids comparing the same number of steps at
different physical durations. The source extraction, actual-joint admission
checks and energy convention are detailed in the
[constraint protocol](constraint-energy-protocol.md).

The recorded ideal mechanical energy is

`E = Σ(½ m |v_COM|² + ½ I ω² − m g·x_COM)`.

Initial horizontal energy is zero in this coordinate convention. To report a
dimensionless decrease, the reducer divides `E_initial − E_final` by the positive
gravitational potential drop from the initial horizontal configuration to the
fully vertical chain. **This is not a percentage of initial energy.** It is a
fixture-specific normalization, not a universal quality score. Pin compliance or
other internal constraint energy is not separately observed.

### Timestep and outer iteration result

For the 32-body equal-mass chain:

| Mechanical rate | Outer iterations | Largest anchor separation over 7 s, px | Final energy decrease / reference drop | Inclusive step ms per simulated second, median [three-run range] |
|---|---:|---:|---:|---:|
| 30 Hz | 4 | 2.658515 | 47.2087% | 4.432 [4.1222, 5.5334] |
| 30 Hz | 8 | 0.681316 | 34.6884% | 5.3252 [4.9090, 5.9382] |
| 60 Hz | 4 | 0.976588 | 29.3079% | 9.7704 [7.3946, 10.0824] |
| 60 Hz | 8 | 0.349669 | 28.1255% | 15.4390 [8.6196, 18.8930] |
| 120 Hz | 4 | 0.403285 | 25.1581% | 15.3890 [14.0094, 17.2354] |

The 30 Hz/eight-iteration setting has tighter anchors than 60 Hz/four iterations,
but loses more of the normalized mechanical energy. An anchor-only ranking would
miss this distinction. Conversely, reducing the timestep increases the number of
outer calls per simulated second and changes the frequency at which an
application may apply controls and cellular feedback. The cost column is the sum
of inclusive `space_step` wall times divided by measured simulated seconds; it
is not pure solver CPU or total application cost.

All three fresh processes for each configuration produced exactly equal final
serialized mechanical states on this hosted platform. This is useful repeat
agreement, not a cross-platform bitwise determinism guarantee. Timing spread is
material even when observed final states agree. Raw and per-run reductions are
in [energy-analysis-v3-01.json](evidence/energy-analysis-v3-01.json).

### Inner PGS control

The follow-up changes the accepted inner PGS setting while holding the outer
rate at 60 Hz. It repeats the baseline within the same campaign:

| Outer iterations | Inner PGS iterations | Largest anchor separation, px | Final energy decrease / reference drop | Step ms per simulated second, median [range] |
|---:|---:|---:|---:|---:|
| 4 | 1 | 0.976588 | 29.3079% | 8.0156 [7.9438, 9.9936] |
| 4 | 2 | 0.451916 | 29.4316% | 7.6950 [7.1110, 7.8176] |
| 4 | 4 | 0.332049 | 29.6373% | 7.8800 [6.5732, 7.9684] |
| 8 | 1 | 0.349669 | 28.1255% | 9.4006 [8.5474, 10.4700] |

Additional inner work substantially reduces anchor error in this fixture without
reducing its energy decrease. The small inverted wall-time ordering is **not**
evidence that more iterations execute faster: hosted scheduling noise, changed
trajectories and only three independent processes remain competing explanations.
The heavy-tip case also changes the quality response: peak separation is
2.067496 px at 4/1, 0.909575 at 4/4 and 0.942747 at 8/1. Its normalized energy
decreases are 15.5807%, 10.3792% and 9.07431%, respectively. Different mass
distributions have different reference drops; these percentages must not be used
to rank the heavy and equal-mass chains against each other.

The two-body 60 Hz/four-iteration chain reaches 0.02049285 px peak separation
over all seven seconds. The earlier v2 result, 0.0199013 px, excluded warm-up
from its peak calculation. Their different observation windows explain the
small difference; the old result remains preserved.

### Freefall separates integration from constraint work

A 32-body no-joint control has the same initial state, masses and gravity. At
seven seconds, continuous constant-acceleration motion predicts `y=3822` px and
`v_y=1092` px/s. Recorded position exceeds this prediction by 4.5319824 px at
30 Hz/four outer iterations, 2.2980957 px at 60 Hz/four and 1.2080078 px at
120 Hz/four. The accepted engine's numerical integration is therefore visible
without joints.

Two exact final-state pairings discriminate the controls: 60 Hz/eight outer
iterations equals 120 Hz/four, and 60 Hz/four with four inner PGS iterations
equals 60 Hz/four with one inner PGS iteration, across all three repeats.
Outer iterations influence this free-integration control; inner PGS does not.
A semi-implicit equal-substep model predicts first-step energy error
`−M g² dt²/(2n)`. At 60 Hz/four, its −27.04 matches observed −27.0400009;
60 Hz/eight and 120 Hz/four give the corresponding −13.5200043 and −6.7600002.
This is agreement with a reduced mathematical model, not a measurement of an
internal substep counter. Equal freefall endpoints do not make two outer
native/actuator coupling cadences equivalent.

The hydromechanical investigator independently checked all 60 principal and PGS
runs, every no-sleep row, the seven-second duration, actual properties and final
energy reconstructed from serialized states. Its
[independent review](../hydromechanics/cross-review-computational.md) and
[machine-readable reduction](../hydromechanics/evidence/independent-energy-review.json)
retain the method and floating-point qualifications. The next useful quality
extension adds motors, contacts and explicit actuator work, with an owner
procedure for apparent weight and responsiveness. No solver preset is promoted.

## Constraint topology at constant body and joint counts

The topology control keeps **128 dynamic bodies, 128 rectangle attachments, 128
pins and one static anchor**, with identical initial positions and mass values.
Only joint edges at group boundaries change: they attach to the static world
instead of the preceding dynamic body. All chains remain collision-free, use
60 Hz/four outer/one inner iteration, and run seven seconds with sleeping off.

| Authored dynamic components | Links per component | Largest anchor separation, px | Median step μs | Step ms per simulated second, median [range] |
|---:|---:|---:|---:|---:|
| 64 | 2 | 0.0204969 | 178.5 | 12.2698 [11.5822, 12.6230] |
| 16 | 8 | 0.2979393 | 212.0 | 14.7208 [13.9488, 17.5638] |
| 1 | 128 | 2.8031824 | 668.5 | 41.5172 [41.2992, 42.2116] |

The authored component count excludes the immovable static node. It is not an
observed engine-island count. These are **different mechanical systems**, not
an optimization of the same constrained problem. Their natural periods also
differ, so energy loss after seven seconds cannot be treated as a common quality
ranking. The result establishes that body, shape and joint counts alone omit a
consequential workload dimension: connectivity and component size. A future
vehicle or machine atlas should record joint graph structure and mass ratios.
See [constraint-topology-analysis-01.json](evidence/constraint-topology-analysis-01.json).

## Multiple physics worlds: threads, fixed work and virtual memory

### Matched mechanical work

One accepted physics world creates a nine-worker pool on this hosted nine-CPU
environment. The multiple-space apparatus first varies one body per world, then
holds the total at **eight bodies** while distributing them across one, two,
four or eight worlds. The same initial positions and free-motion states are
used in the matched control. Main steps the worlds sequentially at 1/60 second;
this does not test parallel independent-world execution. No gravity, contacts,
damping or sleeping are active. Every final recorded state is exactly equal
across the matched layouts and repeats.

| Worlds, eight total bodies | Resident process threads | Median summed step time, μs | Median increase in resident memory, KiB |
|---:|---:|---:|---:|
| 1 | 22 | 39.0 | 1,516 |
| 2 | 31 | 87.0 | 1,744 |
| 4 | 49 | 204.0 | 2,268 |
| 8 | 85 | 652.5 | 3,064 |

Before admission there are 13 process threads. Each world adds nine; after all
worlds retire and the declared ten-millisecond quiescence interval, every run
returns to 13. The original one-body-per-world control also shows increasing
fixed work, but its body count changes and must not substitute for this matched
comparison. The eight-world matched step median spans 535–767.5 μs across the
three processes, so the displayed aggregate should not imply precise capacity.

Resident workers are not simultaneously runnable workers. Ordinary Workbench
also fences much native and mechanical work, and prepared adoption deliberately
keeps a candidate owner alongside its current owner for reliability. These data
support accounting for pool multiplicity; they do not justify removing staged
adoption or claiming owner-hardware SMT oversubscription. Terrain chunks are
multiple bodies within one physics world, not one pool per chunk.
See [spaces-analysis-01.json](evidence/spaces-analysis-01.json) and the
[multiple-space protocol](multiple-space-protocol.md).

### A diagnostic allocator control explains much of the virtual reservation

Default Linux eight-world runs report a median **4,210,976 KiB increase in virtual
address space**, while resident memory increases by only about 3 MiB. A separate
diagnostic child environment sets `MALLOC_ARENA_MAX=2`, with the same accepted
runtime bytes and eight worlds. Its virtual increase is **147,744 KiB**. All six
default/diagnostic processes have 85 resident threads during the workload,
return to 13 after teardown, and have exactly equal recorded final body states.
Median resident increases are 3,232 KiB for the default and 2,596 KiB for the
diagnostic; they remain much smaller than virtual reservations.

Virtual retention after thread retirement also differs: median post-teardown
increase is 4,102,220 KiB by default and 38,988 KiB under the diagnostic setting.
This is evidence that the allocator configuration affects virtual reservation.
It is **not evidence of four GiB of physical RAM use or a live worker-thread
leak**. The diagnostic does not identify every allocation source or establish a
portable production remedy. `MALLOC_ARENA_MAX` is a Linux/glibc experiment, not
an owner Windows recommendation.

No allocator performance benefit is claimed. The short allocator batch overlaps
a sibling's approximately 16:09–16:10 UTC single-process Python geometry work;
this known shared-host contention is retained in
[execution-notes.json](evidence/execution-notes.json). Earlier principal quality,
topology, packing and matched-space batches had finished before that overlap.
The [allocator reduction](evidence/allocator-spaces-analysis-01.json) preserves
both resource and state checks. A longer within-process lifecycle with phase
receipts is the next appropriate test for persistent resource growth.

## Exact Workbench packing: repeated getters versus a local cache

### Method and semantic oracle

The interface inventory identified an application-specific repeated read. The
accepted `WorkbenchPhysicsBridge.pack_sample` method reads the body's linear
and angular velocity repeatedly while emitting its rectangle proxies. The
research runner extracts the exact accepted-main method through unique source
anchors and preserves it as control. A separate generated variant reads those
two values once per body during the same method call. It does not retain a cache
across calls or change owner/sample semantics.

For `B` bodies and `P` total proxies, the named getter count changes from
`8B + 3P` to `8B`. This is a source operation count, not a measurement of machine
instructions. The full 17-double-per-proxy packet, metadata, history and display
poses remain present. The explicit mass-parameter reads are retained, including
the existing provisional inverse-mass convention. The test uses actual
RigidBody2D/Rapier objects and the exact method in a field scaffold; it does not
claim full Workbench admission, native execution or rendering.

For each step, both methods read the same unchanged RID state after one actual
mechanical advance. Call order alternates. Sixty warm-up plus 300 measured steps
across 18 principal processes yield **6,480 complete packet-byte and history
comparisons**, all equal. Equality checks are outside the individual packing
timers. Their allocation/cache effects and first/second-call effects still exist
and are explicitly considered. One or eight rectangle proxies represent the same
8-by-8 occupied area in each body.

### Paired timing and the negative order control

| Bodies × proxies per body | Source median μs | Local-cache median μs | Median paired source-minus-cache μs |
|---:|---:|---:|---:|
| 1 × 1 | 16.0 | 15.0 | 2.0 |
| 1 × 8 | 24.0 | 21.0 | 5.5 |
| 16 × 1 | 128.0 | 120.0 | 3.0 |
| 16 × 8 | 277.0 | 225.5 | 54.5 |
| 128 × 1 | 967.0 | 913.5 | 50.0 |
| 128 × 8 | 2,268.5 | 1,863.5 | 406.5 |

Each entry is the median of three fresh-process run summaries. A difference of
aggregate medians need not equal the median of paired differences. Tiny one-body
measurements are close to microsecond quantization and should not carry a
performance claim.

Caller order changes the interpretation at 128 bodies/one proxy. Source-first
paired differences are approximately +117 to +134 μs, but cache-first pairs are
−49 to −26 μs: the second caller benefits enough to reverse the comparison.
The aggregate alone would conceal this confounder. By contrast, both orders
favor the local cache in all three repeats for 16 bodies/eight proxies
(source-first +60/+61/+65 μs; cache-first +38/+38/+30.5 μs) and for 128/eight
(source-first +435 to +459; cache-first +353 to +366 μs).

The 128/eight case has 1,024 proxies. It exceeds the default eight-logical-actor,
64-body, 64-proxy setup and the measured mixed-workshop's 24 bodies/24 proxies,
but remains within the accepted authored ceiling of 4,096 for each budget.
The native transient identity ceiling is also 4,096. This scaffold does not run
full authored admission or prove practical capacity at those limits. The
16/eight case is a smaller next application control, also requiring a declared
capacity expansion beyond default proxy/actor budgets where applicable.
[Accepted capacity contract](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/godot/scripts/workbench_sandbox_capacity.gd),
[native identity ceiling](https://github.com/techrote/cybersand/blob/2e8d81dd9510657e537e52a6e9e493e9576bf89c/native/include/cybersand/world.hpp#L208-L215).

**Interpretation correction, 17:30 UTC:** an earlier version incorrectly stated
a 128-proxy hard admission bound. Principal source review corrected that claim;
the timing/packet measurements and their ordinary-application limitations are
unchanged. Defaults, configurable ceilings and executed workload counts are
separate facts.

The conclusion is specific: a per-call local cache is promising for many-proxy
packing and preserves the complete observed packet in this apparatus. It does
not establish an application FPS gain, prove a persistent dirty cache correct,
or overturn the earlier negative direct-state-object substitution. The next
experiment should install only this narrow variant in the isolated ordinary
Workbench application and retain actual native/body-response traces, observer
cost and sample ownership. See
[workbench-pack-analysis-01.json](evidence/workbench-pack-analysis-01.json) and
[interface-inventory.md](interface-inventory.md).

## Scope and architecture consequences

The quality controls require a future workload atlas to describe graph topology,
mass ratios, forces and physical duration, in addition to body and joint counts.
The transfer controls require explicit proxy counts and packet identity. The
resource controls require world count and ownership lifetime in addition to
worker settings. A backend candidate that improves one cost while changing these
quantities has not run the same comparison.

All timing is hosted Linux wall time with a shared nine-logical-CPU exposure.
Internal broad-phase, narrow-phase, solver and worker-wait timings are unavailable
in the selected accepted binary. No results in this report are owner Windows,
graphical frame-pacing, production actor, coupled-fluid or long-lived-world
qualification. Mechanical observations are repeatable within the retained
fixtures; expected limits and negative controls remain part of the corpus.
