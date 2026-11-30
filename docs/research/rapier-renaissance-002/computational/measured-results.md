---
title: RR002 computational measurements and interpretation
status: Current
document-kind: reference
scope: Retained hosted Linux experiments, their causal limits and subsequent research
related-documents: [README.md, wrapper-mutation-source-review.md, evidence/manifest.json, evidence/analysis.json]
last-reviewed: 2026-11-30
---

# Computational measurements

The accepted backend can spend appreciable time transferring and packing state
after its reported physics step has finished. Sleeping reduces engine work, but
does not remove application work proportional to registered bodies. The strongest
application-specific opportunities therefore require attention to the complete
transaction, actual activity and wrapper lifecycle, rather than a presumed need
for a faster solver.

These findings come from **165 fresh-process runs**, including **nine retained
failed joint-admission controls**, executed after the environment recovery. The
[archive manifest](evidence/manifest.json) identifies each losslessly compressed
raw record, its hash, schema and outcome; [analysis.json](evidence/analysis.json)
retains distributions across run medians. Source/header/runtime identities and
exact settings are embedded in each original experiment. This is isolated
research, not production qualification or owner-machine performance.

## Scope and statistical interpretation

The server experiments use the exact selected Godot 4.7 executable and accepted
Rapier library in a disposable project. They do not run a native cellular World,
Workbench transaction, scene renderer or GPU workload. The native pool experiment
compiles the unmodified accepted pool header with a small synthetic arithmetic
task and an independent serial result oracle. Its executable is experimental
apparatus, not the accepted application runtime.

The host exposed nine logical CPUs with affinity 0–8 on a virtualized AMD EPYC
7763 system. CPU quota files were unavailable and unrelated hosted activity was
not controlled. The owner's Ryzen 5 5600X, six physical cores, twelve SMT threads,
Windows scheduler and TITAN RTX were not measured. A scheduled quiet window
avoided this research team's competing CPU campaigns, not all host contention.

Unless stated otherwise, timing tables show the median of three **fresh-process
run medians**, in microseconds. Each server run has 120 warm-up steps and 300
measured steps; pile warm-up is 240 steps, lifecycle is 10 plus 100 cycles, and
smoke counts are shorter. Fixed integration dt is 1/60 second. The order is
shuffled reproducibly with seed 2002. Hundreds of samples within one process are
not treated as independent experimental replications. Timers have microsecond
resolution and distributions include scheduler tails.

## Server time is one part of the mechanical transaction

**Question.** How much work is omitted by a timer around `space_step`?

**Hypothesis and method.** Even simple noncontacting bodies require active-list
retrieval, transform copying, query flushing, state reads and sample packing.
Separate these phases around the exact accepted static server entry points.
Free bodies have zero gravity/damping, known linear velocity and checked finite
final state; all shapes and bodies are counted after installation.

| Registered free bodies | Inclusive `space_step` | Active-transform batch and copy | Three state reads per body | Eleven-value packet | Sum of timed phases |
|---:|---:|---:|---:|---:|---:|
| 0 | 31.0 | 1.0 | 0.0 | 0.0 | 34.5 |
| 32 | 56.0 | 22.0 | 33.0 | 24.0 | 151.0 |
| 128 | 116.0 | 47.0 | 77.0 | 54.0 | 312.0 |
| 512 | 327.5 | 183.0 | 317.5 | 214.0 | 1,130.0 |

The final column first sums timed phases within each actual step, then summarizes
those sums; it is not a sum of unrelated marginal medians. It excludes constraint
diagnostics, final validation, fixture creation and teardown. Individual columns
include their GDScript loops, conversions and storage, not intrinsic API call
latency alone. Exact raw source: [baseline archive](evidence/server-baseline.json.gz).

At 512 bodies, observation and packing are consequential relative to the
inclusive server step. This supports measuring interface work independently. It
does **not** establish that interface work dominates a real mixed CyberSand world
with a few actors and expensive native materials. The generic application bridge
already batches active transforms; its repeated velocity/angular/sleep reads are
the comparable pattern. Workbench packs a different, larger 17-double proxy
record plus history and dictionaries, so the eleven-value packet is a controlled
lower-complexity workload, not a faithful full Workbench cost estimate.

The 128-body local-transform and remove/add controls produced timed-transaction
medians of 352.5 and 350.0 microseconds respectively, versus 312.0 without
mutation. Thirty-two rays produced 436.0 microseconds. These simple one-shape
operations do not model the large-compound replacement investigated by the
structural lane; they cannot dismiss its nonlinear wrapper costs. An eight-shape
compound arm holds body count at 32 but changes geometry, illustrating why body
count alone is an incomplete workload description. Small cross-process timing
differences in unrelated phases remain host variation, not causal benefits of
more shapes.

**Next discriminating experiment.** Apply observation-level and narrow batching
controls to the ordinary application at equal completed work, with exact state
and ownership checks. A direct engine interface needs evidence that its proposed
batch removes significant whole-application cost and retains sleeping, callback,
mass-property and snapshot semantics.

## A direct-state object was not cheaper here

**Question.** Can one direct-state retrieval plus property accesses replace three
state calls more cheaply without changing the measured mechanics?

The observation-only variant changes the readback path for linear velocity,
angular velocity and sleeping state. Solver calls, body admission and simulation
duration stay equal. The table reports readback-phase microseconds from the
[readback archive](evidence/server-readback.json.gz).

| Free bodies | Three state calls | Direct-state object plus properties |
|---:|---:|---:|
| 32 | 32 | 35 |
| 128 | 77 | 92 |
| 512 | 331 | 396 |

The sleeping arms also favored the three-call path in this phase: 32 versus 35,
77 versus 92, and 331 versus 365 microseconds. All six scenario/count groups had
exactly equal recorded final positions, rotations, linear velocities, sleep
counts, body counts and shape counts across their six runs. Angular velocity was
read and packed each step but was not retained per body in the v2 final-state
array; this is not a complete bitwise-state-equivalence claim.

The negative result rejects the narrow assumption that fewer syntactic method
calls necessarily reduce this boundary cost. Direct-state object handling and
property access still cross implementation layers. It does not prove that all
direct-state uses are slower, nor predict a genuinely batched native interface.
No production rewrite follows from this comparison.

## Sleeping admission can mislead activity telemetry

**Unexpected observation.** The first sleeping fixtures reported every body as
sleeping with zero motion, yet `space_get_active_bodies` continued returning every
body. Treating that result as ordinary steady sleeping would exaggerate sleeping
transform-transfer cost.

**Causal controls.** At 128 and 512 bodies, compare three otherwise matched
admissions: force sleep before the first step; force sleep immediately after the
first warm-up step; or allow natural sleep. The latter two return an empty active
batch throughout the measurement window. All 18 runs retain sleep flags and zero
drift. The initial condition is preserved rather than removed from the archive.

| 512-body admission | Reported sleeping bodies | Wrapper active batch | Transform batch/copy | All-body state readback | Packet packing |
|---|---:|---:|---:|---:|---:|
| Forced before first step | 512 | 512 | 182 | 329 | 212 |
| Forced after first step | 512 | 0 | 2 | 329 | 212 |
| Natural | 512 | 0 | 2 | 328.5 | 215 |

Evidence: [sleeping admission archive](evidence/server-sleeping-admission.json.gz).
The precise active-batch result is repeatable; timing differences between the
after-first-step and natural arms outside that batch need more evidence before
attribution. Registered-body readback and packing persist after the active batch
has correctly become empty.

**Source interpretation.** In the exact accepted addon,
[`set_space_after`](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_body.rs#L2176)
can add a body to the space active list while the body's active flag is false.
[`set_active`](https://github.com/appsinacup/godot-rapier-physics/blob/172c66f5a88bf1164c2b8cf2d775ed889edefd75/src/bodies/rapier_body.rs#L1324)
returns early if the requested flag already equals the stored flag. Initial
sleeping can therefore leave a list entry that normal activation followed by
sleeping clears. This is a specific bookkeeping explanation consistent with the
admission control, not a general claim that Rapier fails to sleep bodies.

Both normal sleeping-state reads and direct-state `is_sleeping` consult the
wrapper body's active flag. Their agreement is not an independent inspection of
underlying Rapier island activity. Likewise, the active-body batch is the
wrapper's list, not measured runnable CPU demand. Qualification telemetry should
retain registered count, reported sleeping count, wrapper active-batch count and,
when a separately identified diagnostic build permits it, actual underlying
island activity. A useful follow-up tests production admission sequences and
callbacks before deciding whether this initial state occurs in CyberSand.

## Contact scaling needs actual activity, not just counts

The 16-wide pile controls illustrate a common benchmark confound. After four
seconds of warm-up, all 32 and all 128 bodies were reported sleeping and their
active batches were zero. At 512 bodies, the active-batch median was 512 and only
six were reported asleep at the end. Inclusive step medians were 33.5, 43 and
1,052 microseconds respectively. The last case therefore includes sustained
mechanical activity that the smaller cases no longer perform.

These data show a consequential workload transition, not a clean contact-pair
complexity law. The current apparatus does not measure underlying contact pairs,
penetration or stack acceptability. Every run remained finite, which is necessary
but not a mechanical-quality pass. The complete final poses are retained in the
[contact archive](evidence/server-contacts.json.gz). A successor should hold active
body/contact work comparable, retain settling duration and geometry-aware jitter
or penetration metrics, and compare equal physical time rather than inventing a
universal body-count capacity from these three samples.

## Articulated chains expose a quality axis

The pin fixtures install an explicit static anchor and verify every installed
joint type. Each dynamic body is an 8-by-8 square of mass 1; adjacent centres are
8 pixels apart. Gravity is 156 pixels/s², linear/angular damping is zero, and
self collisions are disabled to isolate constraints. These are reduced
mechanical assemblies, not production actor reproductions.

| Dynamic bodies and pins | Inclusive step median, microseconds | Maximum anchor separation during measured window, pixels | Maximum RMS anchor separation, pixels |
|---:|---:|---:|---:|
| 2 | 47 | 0.0199013 | 0.0140727 |
| 8 | 66 | 0.2961360 | 0.1428841 |
| 32 | 137 | 0.9765883 | 0.3958635 |

The error maxima are identical across the three fresh-process repetitions at the
pinned runtime and platform. This is useful repeatability evidence for this
small corpus, not cross-platform determinism. The unconstrained 32-body control
had a step median of 96 microseconds. Its zero reported joint error is vacuous
because it contains no joints; it is an overhead/freefall control, not superior
mechanical quality. [Corrected constraint archive](evidence/server-constraints.json.gz).

The initial fixture supplied an empty second-body RID for the world anchor.
Accepted addon joint construction did not install that pin. The type assertion
caught all nine constrained runs, while three unconstrained controls passed.
Those failures are retained in the
[negative admission archive](evidence/server-constraints-unanchored-negative.json.gz).
The corrected fixture uses a real static body. This establishes why successful
API submission is insufficient evidence of an installed constraint; it does not
establish a current production actor failure or a Godot API compatibility defect
without separately checking the intended empty-RID semantics.

**Next experiment.** Compare equal physical duration at different dt and solver
iteration settings, retaining energy and anchor error as well as cost. A higher
iteration count is justified by a quality/cost tradeoff on the intended assembly,
not by an assumption that more iterations are always preferable.

## Empty-space retirement is a distinct lifecycle workload

Each lifecycle cycle creates one body and rectangle attachment, executes a manual
step and flush, verifies the finite stationary pose, and retires the body. The
paired arm retains a distant static sentinel, so the same dynamic retirement
does not empty the space.

| Condition | Three run medians of dynamic retirement, microseconds | Largest observed single retirement, microseconds |
|---|---|---:|
| Static sentinel retained | 6, 6, 7 | 77 |
| Last body removed | 1,638.5, 896.5, 940.5 | 23,246 |

All 660 warm-up/measured cycles completed. After a stated 10 ms teardown
quiescence interval, every run returned to 13 observed OS threads. Transient
immediate post-teardown counts alone would have produced an unreliable leak
claim. [Lifecycle archive](evidence/server-lifecycle.json.gz).

Source review identifies empty-world reset and temporary pool construction as a
specific explanation to investigate; this timer does not isolate their exact
shares. The body-free path can visit reset twice. A retained sentinel avoids
empty-world reset but also changes lifecycle semantics, so it is a control, not a
proposed production optimization. ObjectShard normally keeps terrain alive while
fragments retire. The measured transition therefore matters to owner replacement,
world teardown and prospective many-space designs more directly than ordinary
fragment churn. A diagnostic allocation/thread trace could confirm the source
mechanism without changing the accepted control runtime.

## Native worker allocation depends on useful work

The primitive uses the accepted `PersistentWorkerPool` header. All workers remain
outside Godot, and each task's output is checked against an independent serial
oracle. Each fresh run has 40 warm-up and 400 measured dispatches. Both completion
barriers already exist in the accepted source; the experiment does not add an
alternative scheduler or alter a default.

| Task workload | Policy/workers | Median dispatch, microseconds |
|---|---|---:|
| One tiny task | All-worker barrier, 2 | 25.027 |
| One tiny task | All-worker barrier, 6 | 47.1185 |
| One tiny task | All-worker barrier, 12 | 77.425 |
| One tiny task | Actual-task barrier, 6 | 19.056 |
| Two tiny tasks | All-worker barrier, 6 | 48.8365 |
| Two tiny tasks | Actual-task barrier, 6 | 27.391 |
| 24 tasks, 8,192 arithmetic rounds each | Serial | 562.930 |
| Same substantial work | All-worker barrier, 2 | 350.602 |
| Same substantial work | All-worker barrier, 6 | 142.6825 |
| Same substantial work | All-worker barrier, 12 | 160.4655 |
| Same substantial work | Actual-task barrier, 6 | 144.381 |

All result oracles pass. The tiny serial control is approximately 0.03
microseconds, below a useful granularity for application comparisons; it is
retained as a measurement-floor/control observation. The one-task dispatch is a
primitive control below the native adapter's two-task parallel threshold. The
two-task arm addresses that boundary. [Pool archive](evidence/pool-principal.json.gz).

More workers improve the substantial arithmetic case up to a point but increase
tiny-dispatch synchronization work. The actual-task barrier helps the tiny case
and has no established advantage on the substantial case. This does not select
six workers for the owner or prove a real cellular speedup: task distributions,
memory access, phase joins, merge order and competing native/render work differ.
Use actual World fixtures, exact semantic outcomes and process CPU/latency before
promoting a scheduling policy. Process CPU/wall and participation counts remain
available per run for that analysis.

## The accepted Rapier worker count is not an environment knob

The source explicitly builds each physics world's Rayon pool with a positive
performance/physical-core count. In three default and three
`RAYON_NUM_THREADS=1` fresh-process controls, the process had 13 threads before
space creation, 22 after space creation and warm-up, and 13 after the stated
teardown quiescence. The environment variable did not override the explicit
nine-worker pool in this accepted build.

Evidence: [default topology](evidence/topology-default.json.gz) and
[environment negative control](evidence/topology-rayon1.json.gz). Resident thread
count is not simultaneous runnable activity. Source predicts six Rapier workers
per space on the owner's six physical cores, subject to actual detected topology;
that prediction is not an owner-machine observation. Newer addon controls require
a distinct runtime identity and cannot be attributed to the accepted backend.

## Consequences for the application investigation

The evidence prioritizes measurements of real completed work, sleeping/admission
state, post-mutation costs and whole-transaction ownership. It does not support a
backend replacement decision, universal worker recommendation, production
batching redesign or extrapolated maximum body count.

The principal investigator's ordinary application fixtures supply the missing
native, coupling and publication context. Their render-callback cap is an
explicit experimental parameter: an apparent approximately 30 Hz completion
plateau with a 60 Hz cap must be tested against other caps, observation levels,
CPU demand and sample fences before it is called intrinsic application capacity.
Historical Windows polling evidence remains a different platform/runtime
investigation. The isolated measurements above identify mechanisms to test in
those application controls; they do not replace them.
