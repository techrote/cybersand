---
title: RR002 articulated quality and energy protocol
status: Current
document-kind: reference
scope: Executed controlled constraint experiment; apparatus is experimental and does not change application defaults
related-documents: [README.md, measured-results.md, advanced-results.md]
last-reviewed: 2026-11-30
---

# Articulated quality, energy and computational cost

The first accepted-runtime chain measurements establish repeatable anchor error
that increases with chain length. They do not establish whether the error comes
with excessive energy loss, whether smaller dt is better value than more solver
iterations, or how an unequal payload changes the response. This protocol tests
those questions with the same accepted binary and explicitly identified settings.
The principal, inner-PGS and topology campaigns have now executed; their results
and independent hydromechanical review are in [advanced-results.md](advanced-results.md).

## Physical setup

Use the existing chain of 8-by-8 square bodies, initially horizontal with centre
coordinates `(8*i, 0)`, zero velocity and a static world anchor at `(-4, 0)`.
Each body has mass 1 except the optional final body of mass 16. The actual
installed pin count is checked, and collisions between all dynamic bodies are
disabled. Gravity is `(0,156)` pixels/s². Linear/angular damping are zero, with no
actuation, fluid, moving boundary or prescribed transform after admission.
Sleeping is explicitly disabled in these energy variants, and the reported sleep
count is retained each step and checked to remain zero. This differs from the
initial v2 constraint corpus, which allowed sleeping. Hydromechanical cross-review
identified this necessary control: zero configured damping alone does not exclude
energy truncation when a body enters sleep.

The expected local COM is zero and each square's planar moment is

`I = m * (8² + 8²) / 12`.

After the first step the apparatus records actual mass, inertia, inverse values,
COM and total gravity. It checks the square moment against those values. The
energy calculation uses the observed properties rather than interpreting an
automatic-inertia request of zero as a physical zero moment.

Each case runs **two physical seconds of warm-up followed by five physical
seconds of measurement**. Both warm-up and measured energy/error traces are
retained. Different dt therefore has a different number of actual steps. The
experiment does not compare equal step counts as equal physical duration.

## Deliberately small comparison set

| Comparison | Purpose |
|---|---|
| 2-body chain, 60 Hz, 4 iterations | Short constrained reference |
| 32-body chain, 30/60/120 Hz, 4 iterations | Temporal resolution at constant solver setting |
| 32-body chain, 30/60 Hz, 8 iterations | More internal solver work versus more external steps |
| 32-body chain with mass-16 tip, 60 Hz, 4/8 iterations | Unequal payload challenge and quality/cost tradeoff |
| 32 disconnected bodies, 30/60/120 Hz, 4 iterations; 60 Hz, 8 iterations | Freefall integration/energy control with the same static sentinel; distinguish numerical integration from pin reaction |

Each case has three shuffled fresh-process repetitions with seed 2002. Settings
are written to a disposable project before each process starts. The observed
`physics/rapier/solver/num_iterations` must equal the requested value. No
production project setting or runtime byte is changed. A later backend candidate
must be explicitly labelled with `--runtime-role experimental-candidate` and its
own provenance; accepted-control mode verifies pinned executable/library bytes.

## Mechanical observations

At each step, observe maximum and RMS anchor separation. Independently read
authoritative transforms, COM velocities and angular velocities to calculate

`K = sum(0.5*m*|v_COM|² + 0.5*I*omega²)`

`U = -sum(m*g dot world_COM)`

`E = K + U`.

All bodies begin at zero height and zero speed, so the chosen energy reference is
`E(0)=0`. For a connected chain, the potential drop from horizontal to straight
vertical is `sum(m_i * g * (4 + 8*i))`; this geometric quantity gives an explicit
scale for reporting energy drift. It is not an acceptance threshold. In the
disconnected freefall control, use the exact continuous acceleration solution as
a reference and report its numerical integration error separately. Freefall has
no bottom equilibrium, so the chain's vertical-drop normalization has no physical
equilibrium interpretation for that arm.

Ideal fixed pin reactions do no continuous mechanical work. Discrete integration,
constraint stabilization and solver approximation can change the measured energy.
There are no explicit drag or motor terms to subtract in this apparatus. The
result must not be transferred to a reactive world with open material and energy
exchange. Long chains can have divergent trajectories at different numerical
settings even when their statistical quality improves; different final poses do
not by themselves invalidate a comparison.

## Computational observations

Retain inclusive `space_step`, bridge-like transfer phases and the extra energy
observer cost separately. The observer runs after the other timed phases; it
adds authoritative reads and arithmetic. It is deliberately visible in a named
timer. Report time per actual step **and summed measured time per simulated
second**, because doubling step frequency changes total work even if each step
gets cheaper. A metric named `timed_bridge_phase_sum_usec` excludes the extra
energy observation; `timed_transaction_sum_usec` includes measured observer time.
Neither includes every uninstrumented loop/validation instruction.

The baseline v2 corpus did not retain final per-body angular velocity. This v3
apparatus does, with explicit state-field names. Previous records remain intact
and use their original schema; they are not silently upgraded.

## Interpretation and qualification

A promising setting must show a useful balance of constraint error, energy
behavior and cost on the same physical problem. Lower anchor error alone can
conceal excessive damping; conserved energy alone can coexist with unacceptable
constraint drift. No pixel, joule-like or timing threshold is invented here.
These reduced, self-collision-free chains do not qualify a production runner,
machine or vehicle. The next application check should use actual joint
configuration, contacts, payload, actuation and owner-perceived response.

Reproduce with the same server runner:

```text
python tools/rapier_renaissance_002/computational/run_server_probe.py --godot PINNED_GODOT --runtime-repo CHECKOUT --profile energy --output constraint-energy.json
```

The profile fixes physical duration; its `steps` values intentionally override
the general `--steps` default. A process has a 90-second wall timeout. Failed
imports, unmet mass-property oracles, missing joint types and nonfinite state are
retained as failures, not interpreted as quality measurements.

## Follow-up controls

The `energy-pgs` profile holds 60 Hz outer stepping while comparing inner PGS
iterations 1/2/4 with four outer iterations, and eight outer/one inner as a
reference. Equal-mass and mass-16-tip chains distinguish payload dependence.
Freefall at four outer iterations and one/four inner PGS iterations tests whether
the inner setting changes unconstrained integration. The project setting is
recorded and read back; no application default changes.

The `constraint-topology` profile holds 128 bodies, 128 shape attachments, 128
pins, one static anchor and all initial poses/masses constant. It changes only
which predecessor is used at component boundaries: 64 two-link chains, 16
eight-link chains or one 128-link chain. A component starts at a fixed world
anchor at its existing left edge. The normalization uses each body's link index
within its own component. The component count is authored graph structure,
excluding the immovable static node; it is not an internal Rapier island metric.
These different mechanical systems expose a missing workload dimension rather
than optimize one mechanically equivalent problem. Their differing natural
periods limit comparisons of energy at a single final time.

```text
python tools/rapier_renaissance_002/computational/run_server_probe.py --godot PINNED_GODOT --runtime-repo CHECKOUT --profile energy-pgs --output energy-pgs.json
python tools/rapier_renaissance_002/computational/run_server_probe.py --godot PINNED_GODOT --runtime-repo CHECKOUT --profile constraint-topology --output topology.json
python tools/rapier_renaissance_002/computational/analyse_energy.py energy-pgs.json --output energy-pgs-analysis.json
```
