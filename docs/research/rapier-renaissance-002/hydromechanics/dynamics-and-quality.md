---
title: RAPIER-RENAISSANCE-002 isolated hydromechanical dynamics
status: Current
document-kind: reference
canonical-for: [rr002-hydromechanics-isolated-dynamics-research]
scope: Draft/HOLD applied physics research; not production qualification
last-reviewed: 2026-11-30
related-documents: [README.md, source-models.md]
---

# Hydromechanical dynamics and quality

The supplementary Pixelboats force sampler changes both floating height and small-amplitude heave response when an identical solid rectangle is represented by different exact rectangle covers. A bounded trajectory experiment isolates that effect with the accepted Rapier binary. An exact flat-plane buoyancy oracle removes the observed cover dependence in this restricted reservoir, while retaining the donor's surface resistance. This is evidence for improving force integration independently of collision packing; it does not select a general replacement coupling algorithm.

## Evidence and apparatus

| Record | Purpose |
|---|---|
| [Corrected run identity](evidence/dynamics-02/adapter-metadata.json) | Godot, accepted Rapier, supplementary native, source-input hashes and commands |
| [Full fourteen trajectories](evidence/dynamics-02/adapter-results.jsonl.gz) | Every force component, pose, velocity, angular velocity, capacity scale and correction |
| [Deterministic reduction](evidence/dynamics-02/analysis.json) | Final two-second descriptive statistics, model roots and measured peak intervals |
| [Lossless archive manifest](evidence/dynamics-02/archive-manifest.json) | Original and compressed byte lengths and SHA-256 identities |
| [Exact executed probe](evidence/dynamics-02/adapter-probe.gd) | Dynamic apparatus retained with the result |
| [Original Wave-confounded attempt](evidence/dynamics-01/adapter-metadata.json) | Preserved first attempt and its limitations |
| [Executable source](../../../../tools/rapier_renaissance_002/hydromechanics/hydro_dynamics_probe.gd) | Reusable isolated trajectory fixture |

The corrected run completed fourteen trajectories and 7,255 apparatus checks without refusal. It uses Godot `4.7.stable.official.5b4e0cb0f`, accepted Rapier library SHA-256 `566e68ae53bfb2eb7018c8e7d0dd3727121bf696462039b780a33d6b8369c66a`, and supplementary diagnostic native SHA-256 `1f970638adc33fcb8cd15d4d288d908d20ef6bb1f1f9b45f2c16b903c3d521dc`. Native inputs match committed Pixelboats source `59913b22bfd2bd653718c95fc203d3cb18967d03`; this is not accepted-main native behaviour or a production-qualified combined runtime. The exact binaries' provenance distinction remains explicit in the [source dossier](source-models.md).

Each dynamic body has the same 24 by 12 solid occupied area, mass 3.5, inertia 210 and centre of mass at its geometric centre. The inertia is the common analytic rectangle value, `mass*(24²+12²)/12`; it is not recalculated by summing float32 per-cover moments. All body shapes belong to a private, manually stepped Rapier space. The probe disables sleep and damping, sets body gravity scale to zero, and applies the common gravity impulse explicitly: `3.5*156/60 = 9.1` downward per step. A single current native sample supplies the response for that step. This isolates the force law and integrator; it does not exercise ordinary Workbench publication or presentation latency.

A later [four-case backend readback](surface-and-wake-controls.md#actual-accepted-rapier-body-property-readback) verifies actual common mass, inertia, COM, effective gravity, damping and sleep policy. Those observations are separately archived rather than retrospectively inserted into these original trajectories.

The three modes are deliberately different:

* **Frozen Current reservoir:** actual native Water occupancy is fixed, no native World tick runs, overlap resolution is disabled, and only the native hydromechanical wrench is applied. Current-law Water supplies zero fluid velocity. The probe verifies that wake feedback changes zero faces.
* **Flat-plane oracle:** the same frozen Current setup replaces only buoyancy with exact polygon clipping against the known flat surface at `y=96`. It retains native surface-resistance impulse and torque. Every step verifies that native capacity scaling is inactive before making that component substitution.
* **Live Wave control:** actual native World advances once per Rapier step, overlap resolution is enabled, and the total native packet, including contacts and any correction, is applied. This is a simple manually coordinated fixture, not the full Pixelboats pilot or ordinary application scheduler.

## Floating height depends on the cover

The body begins at `(128,96.5)` with zero velocity and angle. Four covers describe the identical rectangle: one rectangle; horizontal strips of heights 1 and 11; horizontal strips of heights 3 and 9; and vertical strips of widths 1 and 23. Corresponding occupied-union controls and common material geometry are established in the [static evidence](evidence/adapter-recovered-02/analysis.json).

Each run advances 1,800 steps at 60 Hz, or 30 simulated seconds. The following means and RMS deviations describe its final 120 steps. They are not owner-approved settling thresholds.

| Cover | Native midpoint-model root, y | Observed mean y | RMS y about mean | Oracle observed mean y |
|---|---:|---:|---:|---:|
| Single 24 by 12 | 97.1458333 | 97.1456187 | 0.0042428 | 97.2903041 |
| Horizontal 1 + 11 | 96.8939394 | 96.8937147 | 0.0049070 | 97.2903099 |
| Horizontal 3 + 9 | 97.6509259 | 97.6507393 | 0.0044261 | 97.2903152 |
| Vertical 1 + 23 | 97.1458333 | 97.1456187 | 0.0042428 | 97.2903041 |

The native cover spread is **0.7570246 cells**. The oracle spread is **0.00001119 cells**. All eight runs conserve Water quantity, have zero corrective translations and zero capacity-limited steps, and report zero wake-face changes. Initial linear and angular responses agree with recorded impulse divided by common mass/inertia to the expected numerical scale. Native root values come from the independent [source-matched midpoint model](../../../../tools/rapier_renaissance_002/hydromechanics/integration_model.py), rather than fitting the measured trajectory.

For an ideal flat reservoir with effective density `ρ=0.02`, equilibrium displaced area is `m/ρ = 175` square cells. A horizontal 24-wide body therefore has draft `175/24`, giving `y = 96 + 175/24 - 6 = 97.2916667`. The oracle's final-window mean differs by about 0.00135 cells because a small residual oscillation remains and the selected window need not contain an integer number of cycles. Its RMS displacement is about 0.0053 cells, slightly larger than the native values in this window. The result establishes cover invariance for this fixture; it does not establish universally faster settling or better damping.

The causal chain is specific: the donor places midpoint quadrature nodes independently inside each rectangle; changing the cover changes those nodes and weights; the reconstructed wet field is evaluated at those nodes; and resulting buoyancy balance changes. Contact solving, sleeping and scheduling are unnecessary to produce the difference. Actual Rapier dynamics translates the static force bias into a different equilibrium.

![Source-model support and actual accepted-Rapier plus supplementary-native trajectories for equivalent solid covers](evidence/figures-01/cover-force-and-trajectories.png)

The left panel evaluates the source-matched force model; the right plots retained actual trajectories with every second observation displayed. The dotted horizontal references are weight and ideal flat-plane equilibrium respectively. The native and oracle trajectories retain the same surface resistance. [Standalone SVG](evidence/figures-01/cover-force-and-trajectories.svg) · [Figure/data identities](evidence/figures-01/figure-metadata.json)

## The same representation changes apparent stiffness

Floating height alone understates the quality effect. For vertical displacement `δy`, local restoring stiffness is `k = ρ g dA_wet/dy`. The period of an undamped small heave is `2π sqrt(m/k)`. In the native source model, equilibrium slopes are 48, 44 and 43.2 cells for the single, 1+11 and 3+9 covers respectively; the correct flat-plane slope is the common width, 24.

| Cover or force model | Analytic local period, seconds | Mean of final five measured peak intervals, seconds |
|---|---:|---:|
| Native single / vertical 1+23 | 0.96054 | 0.95988 |
| Native horizontal 1+11 | 1.00325 | 1.00183 |
| Native horizontal 3+9 | 1.01250 | 1.01130 |
| Flat-plane oracle, all covers | 1.35841 | 1.35743–1.35776 |

These period calculations use common mass, source-model derivative and raw trajectory zero crossings retained in the reduction. Native resistance is still present, and finite timesteps remain, so the undamped formula is a reference rather than an exact runtime prediction. Early large-amplitude intervals for split covers are much longer and change as motion crosses different quadrature bands. Averaging all cycles would hide that nonlinearity.

This provides a mechanical-quality requirement: geometry representation should not unintentionally change equilibrium support or local compliance for an unchanged physical object. If stylised stiffness is desirable, it should be controlled explicitly rather than arising from a rectangle split chosen for collision convenience.

## A distant noncontact wall reverses the first acceleration

The fully submerged body begins at `(128,120)` with zero velocity. A thin finite vertical wall at `x=141`, from `y=110` through `y=129`, leaves immediate perimeter Water and body geometry unchanged. It obstructs a row gauge used by the donor's wet-volume reconstruction. Moving the same wall one cell farther to `x=142` restores the gauge. The static pair has equal total Water quantity and identical local material census and occupied body mask.

| Control | First-step vertical velocity | First-step angular velocity |
|---|---:|---:|
| Open Water | −1.6788571 | approximately zero |
| Wall at x=141 | +0.4605716 | +0.1307429 |
| Wall at x=142 | −1.6788571 | approximately zero |

Positive y is downward. The wall-gauge control changes first acceleration from upward to downward and introduces rotation before a solid collision can explain the response. Native hydrostatic impulse halves from 14.976 to 7.488, and torque becomes 27.456; `27.456/210` predicts measured angular velocity. This is a sampling/reconstruction limitation in the supplementary adapter. It is not evidence of an underlying Rapier hydrostatic defect. Ten-step wall records are short causal witnesses, not equilibrium measurements.

The finite wall is surrounded by connected Water above and below; a sealed or disconnected compartment is a separate physical case. The apparatus also retains mirror, bilateral, baffle and cavity controls. Extending gauges through arbitrary solids would be an unjustified remedy: it could incorrectly transmit support between disconnected fluid regions.

## Live Water is a harder qualification problem

Two 600-step live Wave trajectories use single and horizontal 3+9 covers. Both preserve Water quantity and complete without correction or capacity limiting. They also generate substantial wake feedback: 12,107 and 11,141 changed faces. Final two-second RMS vertical motions are about 2.497 and 0.855 cells, and they develop lateral motion and rotation. They have not settled into the simple flat-reservoir equilibrium used above.

These runs show why an exact static integral is insufficient to qualify a general replacement. Moving boundaries alter Water occupancy and flow; overlap ejection and pressure/contact feedback contribute to the total wrench; native fluid law has its own spatial and temporal approximations. An algorithm that fixes the isolated cover witness must subsequently retain conservation, bounded capacity, moving-boundary and active-material behaviour.

The first dynamic attempt used Wave-law Water even in the nominally frozen branch. Source inspection and runtime wake diagnostics showed that native coupling preparation can write wake feedback without a World tick. Those records remain in [dynamics-01](evidence/dynamics-01/archive-manifest.json), but are not cited as a strictly frozen fluid-velocity control. The corrected run switches that branch to Current and explicitly asserts zero changed wake faces.

## Reproduction and scope

Run isolated dynamics with exact source-matched diagnostic native and accepted Rapier libraries:

```sh
python3 tools/rapier_renaissance_002/hydromechanics/run_adapter.py \
  --godot /absolute/path/to/Godot_v4.7-stable_linux.x86_64 \
  --library /absolute/path/to/source-matched-diagnostic-native.so \
  --rapier /absolute/path/to/accepted-rapier.so \
  --probe tools/rapier_renaissance_002/hydromechanics/hydro_dynamics_probe.gd \
  --output /absolute/path/to/new-dynamics-directory

python3 tools/rapier_renaissance_002/hydromechanics/analyze_evidence.py dynamics \
  --input docs/research/rapier-renaissance-002/hydromechanics/evidence/dynamics-02/adapter-results.jsonl.gz \
  --output /absolute/path/to/new-analysis.json
```

These are Linux hosted research instruments. The runner rejects different library hashes, preserves exact source snapshots, and creates its own minimal project. No existing installation, production dependency, ordinary body implementation or active development branch is changed. Windows owner execution needs a separately identified matching native build; no Windows result is claimed here.

## Consequences for successor work

Prioritise force-geometry invariance before increasing solver quality to compensate for biased forces. Retain analytic flat-plane cases, mirror controls, equivalent-cover controls and first-impulse checks when evaluating a successor. Then add moving Water, wakes, body damage and compartment semantics. Measure both equilibrium and local response: apparent weight, compliance and damping can change even when a body broadly continues to float.

The oracle is a useful diagnostic intervention because it changes one component with a known reference. Its assumptions—known flat free surface, connected reservoir and exact nonoverlapping solid polygons—must remain visible. It is not a production proposal for arbitrary Wave Water, sealed air, flooding, moving boundaries or nonlinear reactive environments.
