---
title: Hydromechanical quality measures and owner research procedures
status: Current
document-kind: reference
canonical-for: [rr002-hydromechanical-quality-owner-procedures]
scope: Draft/HOLD research procedures; no owner-hardware result or production qualification
last-reviewed: 2026-11-30
related-documents: [README.md, dynamics-and-quality.md, native-active-environments.md, pixelboats-research-instrument.md]
---

# Hydromechanical quality and owner evaluation

Physical quality should be assessed against a declared model, an unchanged physical object and the intended interaction. A boat that continues to float can still have biased support, excessive apparent stiffness, a delay caused by throttle slew, or a moving-boundary disturbance. The [executed dynamic controls](dynamics-and-quality.md) distinguish several of these mechanisms. They do not supply owner-approved quality thresholds.

## Quantitative measures and valid reference conditions

| Measure | Definition and suitable fixture | Required qualification |
|---|---|---|
| Buoyancy equilibrium error | In a connected still reservoir, compare measured submerged solid area with `m/ρ`; report `|ρA−m|/m`, mean pose and residual oscillation separately | Requires no other vertical force, unsaturated coupling, a supported solid-volume interpretation and a declared free surface |
| Cover invariance | Compare force, torque, equilibrium and local heave period for exact nonoverlapping partitions of one solid, with common COM, mass, inertia and raster occupancy | Collision contact differences and force-sampling differences are separate outputs; a different polygon union is not an equivalent-cover control |
| Heave and pitch response | Record response to a small reproducible displacement or impulse; report peak amplitude, period, logarithmic decrement where applicable, and residual mean drift | Use a locally linear interval; changing contact topology, midpoint bands or large waves invalidate a single fitted oscillator |
| Resting jitter | RMS position/angle about a fitted stationary mean over a stated final interval; retain velocity RMS and active/sleep state | A fixed or sleeping body can have low jitter because motion was suppressed; record applied support and wake operations |
| Resistance passivity | For stationary uniform Water, calculate `v·J_R + ωL_R + |J_R|²/(2m) + L_R²/(2I)` from the resistance component | Exclude buoyancy and thrust; for a uniform moving reservoir use its consistent relative frame. A spatially varying field needs an energy-flux model |
| Response latency | Record input time, semantic actuator step, native sample ID, accepted response ID, Rapier step and presentation time | Keep wall-clock latency separate from semantic-step age; ordinary Workbench fencing can slow both clocks without dropping support |
| Geometry-change disturbance | Compare pre/post linear and angular momentum, integrated external impulses, removed material mass and resulting body admission | An erosion event changes the physical object. Conservation targets require an explicit removed-mass and fragment-velocity policy |
| Fluid quantity closure | Use the native Water/Steam/ballistic quantity ledger and explicit production/consumption terms | Raw Water quantity need not remain constant during quenching or phase transitions; closure is different from identical spatial state |
| Wake representation | Record changed faces, sample attempts, refusals, proxy traversal, face-flux distribution and body wrench | Water conservation alone does not prove reciprocal momentum exchange; a budget-limited result may depend on representation |
| Timestep sensitivity | Compare matched simulated duration, state, source parameters and force/capacity decomposition at declared timesteps | The donor's `32m` capacity is per sample; saturation changes the equivalent force bound with timestep |

The mathematical definitions above are proposed analysis methods. Recorded values in this mission are linked from the [evidence index](README.md); an empty field is an unmeasured quantity, not a pass. The source bounds and frame assumptions are traced in [source-models.md](source-models.md).

## Concise owner physical evaluation

Use a separate research checkout/package whose source, Godot, native and Rapier identities are recorded. Preserve the accepted installation. The owner's Windows 11 / Ryzen 5 5600X / TITAN RTX system is the intended measurement target, but this mission's measurements are hosted Linux. These procedures are research instruments, not a production-qualified evaluator.

Run each comparison from a reset authored setup. Record the same camera, simulation speed, body tuning, Water law and driver state. Warm up to the same semantic event, not merely the same elapsed wall time. A two-minute bounded interaction per condition is sufficient to collect initial observations; repeat only when disagreement or a specific uncertainty warrants it. The duration is a practical observation limit, not an acceptance threshold.

| Procedure | Owner action | Observation paired with instrumentation |
|---|---|---|
| Floating weight | In still flotation, leave controls neutral, then apply the same brief manipulation or release from a small height | Apparent mass, depth, rebound and settling; record COM, velocity, pitch, buoyancy/resistance components and sleep/wake state |
| Throttle, coast and reverse | From the same start, hold forward for a fixed semantic interval, release, then repeat with reverse | Distinguish actuator slew from drag and input latency; record requested action, actual throttle, thrust, propulsor wetness and accepted-sample age |
| Free pitch and trim | At moderate forward speed apply opposite trim inputs, then neutral | Direction and recovery should be understandable; compare mount torque with pitch response. Do not treat absent automatic self-righting as an engine defect |
| Waves and entry | Repeat a known driver phase, and separately enter Water from a dry release | Record peak rotation, vertical velocity, entry-resistance contribution, cap scales, Water displacement and correction impulses |
| Grounding and collision | Approach the same slope gently, coast onto it and reverse | Examine contact plausibility, friction, boundary sampling and retained thrust; compare a dry contact control with the wet approach |
| Nearby bodies and obstacles | Repeat beside a finite noncontact obstacle and in open Water; preserve clearance and visible connectivity | Observe support and pitch before contact. A sealed compartment is a separate condition |
| Paused editing and Step | Pause through the public application control, modify only an admitted authored property, advance one accepted step and reset | Check one transaction, no accumulated stale impulse, predictable body pose and explainable ownership; do not bypass normal pause/suspension |
| Active materials | Use accepted-main Water impacts or cascade fixtures, or a separately identified reactive diagnostic | Pair the impression of fluid/body stability with material activity, quantity ledger, hard-surface revision, CPU phase counters and semantic throughput |

For the supplementary Pixelboats donor, controls and actual launch/package conventions are described in its [source-pinned owner guide](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/docs/operations/pixelboats-evaluation.md). This RR002 lane has not produced or qualified that donor's Windows executable package. Do not relabel the hosted Linux diagnostic library as a Windows control. Accepted-main ordinary application evaluation is coordinated by the principal investigator's package.

## A matched Pixelboats piloting record

Use the donor's separate evaluation package only when its recorded source/runtime is available and verified. Its owner guide names `Open Pixelboats.cmd`; the shared Workbench route selects **Inlet Runner** and **Pilot inspected**. Record the actual launch route and source identity. A package from another branch is a new research condition. The public controls are D/Right forward, A/Left reverse, Shift gentle throttle, Q/E propulsor trim and P pause. Focus must remain with the simulation; entering a text field or revoking the pilot can cancel controller state.

For an initial comparison, choose **Still-water harbour**, **Balanced**, **Wave**, driver off. Wait for the requested setup and tuning to be reported as applied. Record mass, inertia, drag, density, entry coefficient, thrust multiplier and slew; the [vehicle reference](vehicles-and-ships.md) explains their interaction. Start a fresh authored scene for each condition. **Reset selected** repeats a body drop into the evolving Water and is a different experiment from restarting the whole scene. A hull-tuning application retains live terrain and poses while restarting the controller, so it does not by itself supply a matched physical initial state. [Panel transaction source](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/scripts/pixelboats_panel.gd)

| Bounded observation | Action and condition | What to record and compare |
|---|---|---|
| Neutral reference | Leave the newly admitted boat unpowered for a stated semantic interval, such as five seconds | Mean height/pitch, residual oscillation, native force components and wetness; record the chosen interval rather than calling it a universal settling criterion |
| Gentle launch | Hold Shift+D for one semantic second, then release both keys for two seconds | Requested input, throttle, thrust, forward speed and pitch. Note whether the response is predictable before deciding whether it is too weak or too strong |
| Full launch and coast | From the same authored start, hold D for one second and release for two | The default throttle needs about 0.4167 seconds to reach full and the same duration to return from full to neutral; the initial coast interval still contains positive thrust |
| Reversal | From a repeated full-forward state, hold A for one second | Full forward to full reverse takes about 0.8333 seconds; identify when throttle crosses zero, when velocity crosses zero, and whether the propulsor becomes dry |
| Trim direction | From repeated moderate-forward states, apply Q or E for one-half semantic second, then release | Compare force-vector and angular response signs. Equal opposing trim commands do not supply equal opposing torques because the stern mount is below the COM; record wetness and fluid torque |
| Entry and recovery | Load the Water-entry chamber; repeat one full authored start, then one Reset selected into the evolved pool | Entry-resistance and cap contributions, peak vertical/angular speed, spray/quantity accounting and any changing Water state |
| Driven Water | Load wave tank or opposing-current channel with one recorded sea preset and driver phase | Compare neutral, forward and reverse at matched driver phase; report failed matching instead of treating visually similar waves as the same forcing |
| Grounding | Approach the same shore at gentle input, release, then reverse | Identify the first hard contact, persistent thrust, friction/sliding and whether apparent loss of support precedes contact |

The example durations define a reproducible initial observation, not pass thresholds. If manual timing is approximate, retain measured input events and semantic sample counts rather than labelling the interval exact. Requested input, controller output, native component wrenches and presentation time are separate signals; fields absent from the current evaluator remain explicitly unmeasured.

Keep the simulation running through the launch/coast/reverse sequence. Public Pause, loss of pilot or focus cancellation is not equivalent to releasing D: [rig cancellation](https://github.com/techrote/cybersand/blob/59913b22bfd2bd653718c95fc203d3cb18967d03/godot/scripts/physical_actor_rig.gd) clears future actuator state immediately while preserving momentum. A pause inserted to inspect a throttle transient can therefore change that transient. Use a recorded trace or conduct a separately labelled pause/resume comparison.

Evaluate one variable at a time before trying curated feel combinations. **Low-drag comparison** keeps the source mass/inertia/thrust factors unchanged; **Loaded** changes mass, effective inertia and drag together. After the isolated controls, the inlet and overtopping scene provide the practical question: can the owner anticipate the next motion while handling waves, contacts and presentation together? Retain a short explanation of each preference, especially when it conflicts with the quantitative measures.

## Observation record

Use [owner-observation-template.json](../../../../tools/rapier_renaissance_002/hydromechanics/owner-observation-template.json) for each condition. Populate exact source/runtime digests, chosen fixture, tuning and sample identities before interpreting the result. The template deliberately uses `null` for unmeasured values. It separates the owner's judgement from quantitative evidence and asks for a concrete competing explanation.

For subjective comparisons, hide the condition label when practical, alternate order, and retain disagreement. Useful questions are “Does the object respond like the same weight?”, “Can you anticipate the next motion?” and “Which event caused the unexpected rotation?” A single overall “feels better” score cannot identify whether the change came from inertia, controller tuning, damping, frame pacing or fluid sampling. No arbitrary numerical pass score is assigned here.

## Portable mathematical research apparatus

The standard-library Python models run on Windows without Godot or a native binary. From this research checkout, use a separately chosen output directory:

```powershell
py -3 tools/rapier_renaissance_002/hydromechanics/integration_model.py --output C:\RR002Research\flat-model
py -3 tools/rapier_renaissance_002/hydromechanics/row_field_integration.py --output C:\RR002Research\row-field-model
py -3 tools/rapier_renaissance_002/hydromechanics/wake_replay.py --raw docs/research/rapier-renaissance-002/hydromechanics/evidence/wake-order-03/adapter-results.jsonl --output C:\RR002Research\wake-replay
```

Each command executes a fixed bounded set of cases and refuses to reuse an existing output directory. It writes machine-readable observations, checks and source identities. These calculations test geometry and integration assumptions; they do not measure Windows physics throughput or reproduce the native Water solver. The source-pinned Pixelboat analytic model additionally requires Git access to the recorded donor object; its [dossier](pixelboats-research-instrument.md) gives the command and interpretation.

The wake replay consumes the committed native observations and independently reconstructs the twelve axis-aligned witnesses. Its counterfactuals are mathematical controls, not deployable Water variants. Windows execution can verify the apparatus and evidence reduction without implying that a Windows native runtime has been qualified.

Native adapters currently require the exact recorded Linux diagnostic library. Porting the adapter runner to admit a separately identified Windows source-matched build is a successor task; deleting its digest guard is not a valid port. Before calling a new run comparable, bind its native build inputs, toolchain and binary to the same fixture contract.

## Failure attribution and evidence needed

| Symptom | Plausible layer | Discriminating observation |
|---|---|---|
| Different float height after an equivalent cover change | Force quadrature, mass/COM change or collision contacts | Exact union proof, native wrench without Rapier, actual backend mass/I/COM readback, contact-free trajectory |
| Pitch beside a noncontact wall | Water observation or real disconnected-fluid loading | Gauge values, local wet perimeter, connectivity and same-quantity wall-distance control |
| Gradual response after a key press | Controller slew, sample age, application pacing or solver response | Requested action versus actual throttle, packet IDs and first applied impulse |
| Overdamped or frozen floating body | Surface drag, generic damping, sleep policy or cap scaling | Component energy change, body damping readback, sleep transitions and support-driven wake count |
| Water changes after an idle optimisation | Native continuation phase, cache/wake eligibility or changed boundary observations | Common-suffix experiment, exact cell/flux comparison and a narrowly isolated phase intervention |
| Sudden motion after geometry editing | Reconciliation, COM/inertia discontinuity, contact invalidation or stale packet | Geometry epoch, conserved quantities, correction/impulse decomposition and refused/accepted sample IDs |
| Good local physics but poor handling | Input/presentation latency, camera, controller design or task difficulty | Semantic trajectory replay with separate frame/input latency and owner observations |

This taxonomy guides subsequent diagnosis. It is not a claim that every listed defect was observed.
