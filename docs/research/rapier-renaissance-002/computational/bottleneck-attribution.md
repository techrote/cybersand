---
title: RR002 computational attribution and backend decision boundaries
status: Current
document-kind: reference
canonical-for: [rr002-computational-attribution]
scope: Synthesis of measured costs, mechanical counterexamples and unresolved application latency; Draft/HOLD
related-documents: [README.md, measured-results.md, advanced-results.md, callback-review.md, opportunities.md, ../application-findings.md, ../backend-requirements.md]
last-reviewed: 2026-11-30
---

# Computational attribution and backend decision boundaries

**The current evidence identifies several different limiting mechanisms.** The
ordinary mixed Workbench's observed throughput has an application scheduling
component; a complex shape replacement has expensive wrapper bookkeeping;
long connected assemblies increase solver work and error; unchanged body masks
can keep native Water work active; and local COM changes can invalidate the
meaning of retained contact data. Replacing a physics dependency does not
automatically address all of them. Conversely, a small steady solver time does
not make backend correctness, mutation cost or lifecycle behavior unimportant.

This synthesis uses the accepted runtime as control, source-matched research
variants where explicitly named, and independently reduced sibling evidence.
All measurements here come from retained mission runs on the shared Linux
executor, unless identified as external historical evidence. There is no owner
Windows/TITAN RTX capacity claim or production configuration recommendation.

## Which layer the evidence actually reaches

| Observed question | Strongest causal evidence | Responsible scope supported by the evidence | What remains unproved |
| --- | --- | --- | --- |
| Why does the local 24-body, 22-joint mixed workshop often complete about 29–30 steps/s? | Changing callback cadence while holding 1/60-second integration and the selected 600-step body/action/Wave traces fixed raises completion to about 33–37 steps/s. Inclusive step medians remain near 0.5 ms. | Application callback/sample-fence scheduling contributes to wall throughput. | Exact time in each gate; owner graphical behavior; whether a higher cadence improves latency or merely makes simulation run faster. |
| Does more native parallelism solve the application limit? | One native worker is slower; two/four/six reduce native time without a stable whole-application winner in mirrored controls. | Native work and the outer transaction are different bottlenecks. | A best worker count on the owner's six-core machine, brief oversubscription, or an adaptive allocation rule. |
| Why is replacing a many-rectangle compound expensive? | Same occupancy and moments, stage timers, reverse-index removal, retained-delta and detach controls. Exact source refreshes all collider filters after each shape operation and scans all shapes per filter refresh. | Repeated wrapper housekeeping is a source-supported contributor to the steep mutation scaling. | A measured profiler fraction for the named predicate scan, or a safe production batch implementation. |
| Can the fastest geometry variant replace the donor bridge? | Repeated delta edits develop a COM-related resting offset; detach breaks the actual pin although its Godot type remains PIN. | Preserving occupied geometry, RIDs or API receipts alone does not preserve mechanical behavior. | General repair, motors/limits, dense interacting mutations or integrated owner qualification. |
| Is COM-only mutation a new-delta problem? | The unmodified M4 public bridge's unchanged-shape Cargo path shows signed resting offsets; native admitted Cargo states match its moments; two refresh controls remove the offset. | The donor's existing dynamic mass-property contract reaches a backend contact-invalidation requirement. | Live World-to-Cargo transport frequency and consequences in a complete scene; production-safe narrow invalidation. |
| Is a long assembly just another body-count case? | Holding 128 bodies and 128 pins, a single 128-link chain costs more and has larger anchor error than many short anchored components. Equal-duration dt/iteration controls trade anchor error against energy loss. | Constraint connectivity, mass ratios and numerical integration belong in the workload definition. | Production actor quality with contacts, control assistance, motors, measured actuator work or fluid feedback. |
| Is sleeping a free workload? | Naturally sleeping bodies can produce an empty transform batch while all-body reads/packing continue. Source coupling explicitly wakes floating bodies on nonzero support impulses. | Solver sleep, registered ownership and application exchange are different activity states. | A safe policy to omit cellular sampling or floating-body updates. |
| Does retaining an unchanged dry body mask preserve semantics? | Common suffixes diverge after different idle-mask histories; changing only retained Wave phase removes the bounded difference. | Native wake/round state can affect future material evolution even with identical visible cells. | General exact mask-retention rules, chemistry, all pressure/cache state or live replay persistence. |
| Does an empty-world or many-space cost indicate slow collision solving? | Final-body retirement is much dearer than retirement with a sentinel; matched eight-body layouts create nine additional resident threads per live world on this host. | Wrapper reset/lifetime and per-world resource construction are distinct from steady solve cost. | Real adoption leaks, concurrent useful pool demand, owner allocator behavior or safe removal of staging owners. |

The underlying evidence is in [ordinary application findings](../application-findings.md),
[baseline results](measured-results.md), [advanced experiments](advanced-results.md),
[wrapper/contact source review](wrapper-mutation-source-review.md) and the
[independent cross-reviews](cross-review.md). These scopes should remain visible
when choosing a successor investigation.

## A joined timeline is stronger than subtracting unrelated timers

For each pair of adjacent physical completions in the callback experiment, the
independent reducer uses actual observed endpoints to partition the interval:

`previous physical completion → next native call start → native call completion → next physical completion`.

The three nonoverlapping endpoint intervals sum exactly to that adjacent physical
interval. In the two 60-Hz callback runs, their **total-time fractions** are:

| Interval | First run | Mirrored run | Meaning |
| --- | ---: | ---: | --- |
| Previous physical completion to next native call start | 11.66% | 11.53% | Includes next body publication, owner work/preparation and scheduling before the timed material call |
| Timed native call | 36.37% | 38.78% | Inclusive source-bound native material-call region |
| Native completion to next physical completion | 51.96% | 49.69% | Includes response capture/publication/application, Main work, transaction gates and mechanical execution |

These are ratios of summed joined intervals over 599 adjacent-step intervals,
not sums or differences of marginal medians. They identify where more detailed
observation would be useful. The final row is **not 50% idle CPU**, and its entire
duration is not removable scheduling overhead. When callbacks increase, that
inclusive fraction falls in the observed runs; other intervals and process CPU
also change. [Exact reduction](evidence/callback-independent-review.json).

The measured bridge space-step region includes wrapper/backend work and relevant
synchronization. It is not a pure Rapier narrow-phase or solver timer. Main-thread
API readback, query flush, shape mutation and native coupling have additional
regions. A direct-engine architecture would need to demonstrate which of those
boundaries it actually removes while preserving their ownership and semantics.

No precise end-to-end speedup is obtained by hypothetically setting one timer to
zero. Callback and sample fences make the critical path discontinuous: shortening
one region can move completion across a callback boundary, or leave it on the
same boundary. The appropriate next comparison is a controlled implementation
variant with matched work and observed completion, not an additive budget assembled
from independent medians.

## Worker control and resource residency

Accepted native configuration has genuine worker controls, but their paths differ:
global automatic selection/hardware clamping and prepared-owner explicit counts
must be recorded separately. One worker executes the pool's serial path. The
accepted Rapier addon constructs an explicit positive count per world from its
CPU-count policy and exposes no public equivalent of the newer addon's assumed
worker selector. `RAYON_NUM_THREADS=1` does not override that explicit construction
in the observed accepted-runtime control. A proposal to compare Rapier worker
counts therefore requires a separately identified experimental wrapper or runtime.
[Source/control details](README.md).

The ordinary Workbench cycle joins native work before advancing its coupled
mechanics. It does not automatically run both pools' useful work concurrently.
Prepared candidates, inactive scenes and Godot services can add resident threads
without occupying cores simultaneously. The matched eight-body layout grows
process threads from 22 in one world to 85 in eight worlds, then returns to 13
after teardown. Those counts are lifecycle observations, not runnable-thread
samples. The separate glibc control shows why gigabytes of virtual reservation
cannot be reported as gigabytes of resident RAM. [Resource experiment](advanced-results.md).

The principal's process CPU/wall observations include startup, admission, warm-up,
measurement and teardown. They support whole-run occupancy comparisons, not
instantaneous utilization, subsystem attribution, absence of cache contention,
or a proof that oversubscription never occurs. The nine exposed hosted CPUs are
not a substitute for the owner's six physical cores and twelve SMT threads.
Windows poll behavior also remains a separate platform mechanism, with external
source-bound evidence in the [historical inventory](../recovered-evidence.md).

## Transfer and representation costs need current workload counts

The exact sample-packing cache reduces source calls from `8B + 3P` to `8B`, where
`B` is body count and `P` proxy count. Full packet/history equality and alternating
caller order support the many-proxy result. Current mixed Workbench has 24 bodies
and 24 actor proxies; it is not the 16-body/eight-proxies-per-body or
128-body/eight-proxies-per-body scaling fixture. The latter's 1,024 proxies
exceed default budgets but are within the accepted 4,096 authored/native ceiling;
full admission was not exercised by the packing scaffold. A large fractional saving in that prospective fixture
does not establish a meaningful present frame-rate gain. The broader direct-state
object substitution was slower in its controlled readback case and remains a
negative result. [Interface inventory](interface-inventory.md),
[packing experiment](advanced-results.md).

Shape counts require similar care. Exact rectangle diff can avoid creation and
retirement while still invoking per-operation housekeeping. Ordinary accepted
terrain already partitions shapes among chunk bodies, so its scan domain is a
changed chunk, not the whole world's terrain. A few simple actors, a naturally
perforated 512-rectangle plate and hundreds of one-shape fragments exercise very
different creation, contact, query, sleeping and native-mask paths. Their timings
must not be pooled into one average “cost per body.”

## What a successor backend should demonstrate

Backend candidates should satisfy the [requirements specification](../backend-requirements.md)
through paired **mechanical** and **completed-work** observations. Lower wall time
is useful only when the intended collisions, constraints, force exchange,
geometry acknowledgement and lifecycle still occur. The new contact counterexample
makes nominal property readback insufficient; the Wave counterexample makes
current visible-state equality insufficient; and the pin counterexample makes
nominal API type insufficient.

The most useful near-term interfaces are consequently narrow: reliable COM-aware
contact invalidation; bounded shape transactions with exact ownership/index
semantics; source-visible resource configuration; and completed-state observation
at a declared boundary. Their value depends on the workload and the current
integration cost. Broader direct engine access, world partitioning, heterogeneous
body representations and adaptive scheduling remain architectural hypotheses.

The unresolved whole-application latency question deserves an owner instrument
that joins input receipt, mechanical response, native publication, presentation
submission and actual visible response. Current sample age zero is an ordinal
transaction result, not zero milliseconds of delay. Headless callback rates and
CPU submission times cannot establish input feel or display latency. Owner
evaluation should pair those clocks with boat handling, actor motion, object
manipulation and editing, while retaining exact source/runtime and authored setup.
