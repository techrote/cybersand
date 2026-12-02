# Isolated translated-convex CCD experiment

**Experimental; not selected for production.** This work keeps Godot 4.7,
Godot Rapier 0.35.2 and Rapier2D 0.35.1. It is an auxiliary qualification branch
of RAPIER-PRODUCTION-CONVERGENCE-002, not a migration or a second production PR.
The principal candidate's `build.py`, runtime selection and published libraries
remain unchanged. The first broader experiment and its failures remain in
`production-ccd-causal-evidence.json`; they do not qualify the tightened source.

The reproduction tools, experimental patch and workflow described below live on
the [isolated auxiliary source](https://github.com/techrote/cybersand/tree/278ef32a67756ad9a873d5a16590c1023ef06bb1).
The principal branch retains this report and its evidence records; it does not
install those experimental build inputs or make them an evaluator dependency.

## Causal boundary

The selected Rapier CCD machinery accepts a proxy time of impact that includes
an allowed penetration distance. For sufficiently small fast geometry this can
place the first clamped pose past its geometric contact. The next solver turn
can move farther through the thin target before an ordinary contact impulse
arrests the body. The raw seven-specimen mirror reproduced all 336 original
Godot position/velocity values. Increasing CCD activation based on current
velocity was tried separately, worsened the static trajectory and was rejected.
Changing solver tolerances, speed limits, geometry or global substeps is not the
proposed correction.

The separate experimental patch refines only an already accepted proxy hit.
It first checks actual contact at the start, retaining departure/tangential
motion. It then requests an exact translated shape cast over the existing hit
interval. If the cast does not converge but the existing hit is an actual
overlap, at most 32 actual-contact bisections locate the last separated bound.
Unsupported/nonfinite query results retain the original selected hit.

## Tightened applicability

The complete refinement requires a non-pseudo 2D convex fast collider and a
`TargetKind::Proxy` target. The fast body's effective CCD angular velocity,
current physical angular velocity, effective torque and pending user torque
must all be exactly zero. The represented `Sweep.q1` and `Sweep.q2` must also
be exactly equal. Comparing normalized endpoint rotations alone is insufficient:
full turns and rounding can produce equal endpoints without excluding physical
angular motion. The experiment deliberately excludes rotating balls too; their
rotational symmetry is not used to broaden this qualification contract.

The selected Parry 0.30.2 `ToiProxy::from_shape` admits balls, cuboids, rounded
cuboids, capsules, segments, triangles, rounded triangles, convex polygons and
rounded convex polygons in 2D. Each represents a convex set. Composites,
half-spaces and custom shapes are excluded. For two convex sets with constant
relative orientation, the translations that produce an intersection form a
convex interval along the linear sweep. That is the geometric justification
for bisection after an actual separated/overlap bracket is established.
Bisection is not used to search for an unobserved collision interval.

Target motion retains the selected backend's end-pose approximation. Broad-phase
candidate coverage and the selected exclusion of bullet-versus-bullet pairs
are unchanged. This does not repair transverse moving-target misses or prove
reciprocal dynamic-target motion. Structural edits, target rotation and every
shape/radius combination remain separately qualified applicability questions.

## Evidence boundaries

The first experiment's local actual-engine run passed the retained 162 backend
observations and 108 required supplemental observations. The 20 supplemental
CCD observations retained four transverse misses. The unchanged default frozen
flight subset improved all six historical original-size thin-wall failures;
12 positive raw/node cases passed, six disabled/missing-barrier controls were
detected, and two both-CCD dynamic cases still failed. Six parameter treatments
were observed separately; the default was not retuned.

The expanded first raw-core matrix retained 201 required failures. Its
per-substep contact-force collector increased observed valid responses without
changing a single physical trajectory. That apparatus correction, its original
insufficient final-manifold readings and the rejected experiments are preserved.
A narrower actual-engine success cannot turn those 201 failures into passes.

The tightened source adds 198 one-step angular/full-turn/pending-torque controls
that must preserve selected trajectories, plus 54 initial-touch/overlap cases.
Required departing and frictionless tangential motion has a separate explicit
oracle. The raw runner retains all 758 translated cases and all control outcomes.
The removable cost diagnostic requires every instrumented physical row to equal
the corresponding uninstrumented row and records the actual number of contact
queries, cast queries and bisection iterations with full latency distributions.
Raw-core execution does not substitute for addon or owner-machine execution.

## Reproduction and admission

`build_experimental.py` is a separate builder with only the explicit
`experimental-translated-ccd` variant. Its manifest binds the original cumulative
baseline manifest/library hashes, selected compiler/engine/locks, all existing
corrective patches, the extra patch/applicability/builder bytes and resulting
core source hashes. The normal production admission helper is unchanged and
does not accept this variant.

`run_experimental_ccd.py` independently identifies the backend source checkout
and current application checkout. It privately reapplies the committed patch
to the verified selected core and checks the reconstructed result against the
built source. It then reuses the existing frozen-harness runtime override.
Thirteen positive/invalid admission controls cover disguised variants, missing
or wrong patch/core/baseline identity, altered libraries, failed core/join gates,
wrong trees and booleans masquerading as integer outcomes. The three boolean
acceptance defects in the earlier adapter were demonstrated and separately
corrected; their original failed control receipt remains preserved.

The hosted `rapier-production-ccd-experiment.yml` builds fresh same-host baseline
and experimental artifacts on literal GitHub-hosted Linux and Windows runners.
It retains original boundary, supplemental, frozen flight, admission, lifetime
and raw-control results. It asserts that the production builder and runtime
selection remain byte-identical. No experiment artifact is selected, published
to LFS or promoted by this workflow. Physical Windows owner acceptance remains
pending, regardless of hosted outcomes.

## Actual-engine cost and disposition

The tightened local runtime `57648bcb62f82b307cccb185867a0d072c868edf756771d87ca29349f9846d55`
was compared with the cumulative production runtime
`902f32a576defb153ef659783a69825dc1e3fc7a1d2cdd4f71ac015bd6e48baf`
in 32 actual Godot processes during a coordinated quiet interval. Each profile
used two ABBA blocks, 240 measured steps and 24 cold/warmup steps per process.
The isolated fixture sends 32 or 128 convex bodies into thin fixed terrain in
eight-step cycles. It preserves every authored reset, physical step, body state,
contact, impulse, normal and contact point. Missing-wall and omitted-step
controls were detected. No native World or renderer is loaded.

| Geometry / bodies | Median paired throughput ratio | Two ABBA ratios | Trace relation |
| --- | ---: | --- | --- |
| Box / 32 | 1.1084 | 1.2644, 0.9524 | Full body/contact traces identical |
| Box / 128 | 0.9435 | 0.8000, 1.0870 | Full body/contact traces identical |
| Ball / 32 | 0.9436 | 0.9371, 0.9501 | Corrected physical trajectories differ |
| Ball / 128 | 0.8818 | 0.8330, 0.9305 | Corrected physical trajectories differ |

Ratios above one favour the experiment. Circle ratios describe different
behavior and cannot isolate correction overhead. All within-runtime repetitions
produced identical complete traces. The complete transaction includes command,
step, flush and detailed observation costs; these components, cold/warmup,
collision, response, settled, construction and retirement distributions remain
separate in `experimental-ccd-contact-cost-evidence.json` and the raw capsule.

The 128-box contact-pulse physics p50/p95/p99 changed from
705/2504.8/3346.25 microseconds to 800/3620.5/9907.42 microseconds. Its worst
observed contact-pulse sample changed from 14311 to 11759 microseconds; the
complete-transaction worst samples, including unrelated phase costs, remain
retained too. These mixed results and order variation do not establish
performance equivalence. A quiet agent interval does not remove shared-host
scheduler effects.

The first pilot incorrectly required the public aggregate impulse getter alone
to retain every completed contact impulse. Actual motion and published
per-contact impulses showed the collision, while the aggregate getter read the
final narrow-phase substep and returned zero. The corrected apparatus preserves
both fields and verifies actual motion plus full per-contact delivery. All ten
before/after pilot physical-state projections were identical. The failed pilot
is retained separately; changing its reader does not correct the backend API.

The principal disposition is to retain this CCD work as an isolated experiment.
The 201 raw failures, dynamic-target and target-rotation limits, disabled-CCD
control semantics and 128-box timing tails remain reasons to withhold production
adoption. Neither the hosted gates nor the narrower thin-wall improvement erase
those findings. Production source `8ff43e35fb03c53ec469dced2e7cd9b66a006e41`
and its selected runtime remain unchanged by this lane.
