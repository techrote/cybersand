# HYDROMECHANICS-004 causal experiment record (2026-12-15)

**Lab evidence only, on the #1042 research branch.** This record grants no merge, Ready,
publication or default change. No production change is proposed: the experiments found no
safe causal lever beyond the existing opt-in flotation calm.

## Question and answer

**Which mechanism drives the PixelBoats heave?**

- **The driver is a buoyancy phase lag.** The native buoyancy, which reads Water gauges
  beside the hull, lags the hull's vertical displacement by a median **12–63°** at forcing
  periods of 60–150 ticks. It therefore does **positive work on the hull in every forced
  run**: +137 to +2,689 per cycle at 3-cell amplitude.
- **Resistance limits the amplitude.** At the hulls' own heave periods (about 100–185 ticks)
  that work exceeds wet-surface resistance at small amplitude. Resistance grows faster with
  amplitude (at 6 cells and P=110 the net work is −2,308 per cycle), so the motion settles
  into a self-sustained oscillation of a few cells.
- **Not pipeline delay, in the synchronous probe.** There, data age is at most one step,
  which is 2–6° at these periods. Adding 1–4 steps of delay changes heave by roughly −20% to
  +55%. The graphical Workbench orders the step differently and was not measured (see
  [Scope](#scope-synchronous-probe-versus-graphical-workbench)).
- **Not relocation.** Removing relocation makes heave *worse*.
- **Not ambient waves.** With the hull held still, ambient basin waves project to much less
  work in most cases.
- **The v1 contact bias is a separate cause.** It is a constant force that drives drift, not
  heave.
- **Calm already matches the pump.** The existing calm 0.4 damping is about the size of the
  measured pump, so calm is already the matched bound. Neither a pump-only canceller nor a
  change to the sampling geometry beat it.

These conclusions concern this basin, its Wave Flow surface and these two vessels. They are
not general laws.

## Identities and hashes

| Item | Value |
|---|---|
| Admitted main at start | `6d6859f319895a873bb15a1c39587063a15a6527` (#1041). Its drift from the `31eff9fb` lab base is Tower/ObjectShard only. No PixelBoats, coupling or Water source changed. |
| Lab branch | `claude/hydromechanics-003` (#1042), research commits on top of `17600707` |
| Committed Linux native at lab base | `0b59843aab4fe53bd3da845ac84ec6554f9bfa287d5ed6ece4358a138cb2e2e3` |
| Local rebuild of the lab base (same toolchain) | `64d102cc5fecc1d2c04f1298247da2acaceee391470140801d3d99b6d5d5ffb4` |
| Lab native `diag1` (#1042 counters, first build) | `9ec8e229c22192c177e542062e8cd91a26752699a01e6b07ba4d8e531f371fc0` |
| Lab native `diag2` (#1042 counters and Water moment): 299 runs | `7d6cdd01583805992595b2662f888856601736fd93ac8c0b20c465b9957e256a` |
| Lab native `diag3` (adds gauge-offset setter): 84 runs | `f6540d9562ed533aca2f2398a57c3d5053fc2a0518cfdedff1a211212ebd5110` |
| Rapier | godot-rapier2d as committed (Rapier2D v0.35.2 reported at start-up) |
| Godot | 4.7-stable official Linux, headless |
| Host | WSL2 Ubuntu 24.04, 12 CPUs. At most three Godot processes, pinned to CPU sets 2-5, 6-9 and 10-11. C: stayed at or above 8.4 GB free. |

[runs.tsv](runs.tsv) lists all 383 runs. Each line gives the label, every input, the native
sha256 prefix, the World physical hash and Water custody. **Water quantity was conserved in
all 383 runs.**

**Default-path equivalence.** With no `HYDRO4_*` input, and with `HYDRO4_GAUGE=1` on
`diag3`, the 300-tick Inlet Runner v1 run reproduces the committed-base World hash
`9d9a8453ef408fad` on both lab natives.

## Scope: synchronous probe versus graphical Workbench

**Every run here used the synchronous headless probe.** Its latency conclusions do not
transfer to the graphical Workbench, which orders the step differently.

**Graphical Workbench order** (traced in `godot/scripts/main.gd` at `31eff9fb`; not
exercised in this experiment):
1. Each physics callback first consumes the latest **worker snapshot** and applies its
   Workbench response (`apply_latest_rigid_body_results`, about line 3327 →
   `apply_workbench_results`, about line 4545).
2. Only then does it call `physical_actor_session.advance`.
3. The new pose is packed and handed to the simulation worker afterwards
   (`_publish_physical_body_state`, about line 7293).
4. The worker prepares coupling and ticks Water on its own, independently paced thread. Its
   response therefore reaches Rapier on a later callback, before that callback's advance.

**What that means for data age:**
- In the graphical route, data age is at least one step and depends on worker pacing.
- A response older than the bridge's `MAX_AGE = 1` is **refused**, not applied late. A slow
  worker can therefore drop hydro force for a step, which is a different artifact from
  delay.
- The probe's `HYDRO4_DELAY` arm imposes late application, so it does not model refusal or
  held responses.

**What the experiment does show regardless of route:**
- The forced-heave phase lag is measured against the prescribed pose, independently of how
  the response is scheduled. That buoyancy lags displacement and does positive work is
  therefore a property of the Water response.
- How much graphical latency or response refusal adds on top was **not measured**. It would
  need graphical/desktop evidence, which was out of scope.

## Synchronous probe step ordering and data age (traced in source)

Each synchronous probe step (`_timed_step`) does the following. This is not the graphical
order above.

1. **Rapier advance.** It integrates the impulses applied at the end of the previous step.
2. **`pack_workbench_sample`.** It reads pose and velocity from `PhysicsServer2D` state,
   after this step's integration.
3. **`prepare_workbench_coupling`.**
   - Rasterise the swept mask from the previous to the current pose.
   - `reconcile_swept_overlaps`: relocate or launch the swept Water.
   - Rasterise the final mask.
   - Sample contacts and boundary pressure (skipped for hydro Water owners).
4. **`simulation_tick`.** Native Water advances one tick with the hull mask as an obstacle.
5. **`workbench_coupling_results`.** Buoyancy and resistance are computed from Water *after*
   this tick, at the current pose. The `workbench_hydromechanics.inc` CP13 path reads one
   gauge cell beside the silhouette on each hull row.
6. **`apply_packet`.** The bridge accepts only samples at most one step old
   (`MAX_AGE = 1`). It applies the impulse and torque to the Rapier bodies, and they act in
   the next advance.

**Data age in the probe** is therefore at most one step (16.7 ms): the force uses this
step's pose and this step's Water. At a 110-tick period that is 3.3° of phase. **Physical phase** is a
separate quantity: how the Water surface at the gauges answers the hull's motion. The
experiments below measure it.

## Experiments

All runs use the Mechanical Basin in ordinary Wave Flow, at 60 ticks/s, with the paired
seeds x = 166 / 168 / 170. The diagnostic inputs are lab-only probe inputs, listed in
`godot/tests/probe_pixelboat_mask_transport.gd`:

| Input | What it does |
|---|---|
| `HYDRO4_FORCE=A:P:start` | Diagnostic controlled input. Prescribes the vertical motion of every rig part, y = y₀ + A sin(2πt/P), holding x and rotation. This opens the feedback loop. |
| `HYDRO4_FORCE=0:…` | Held-hull control: no change in forcing. |
| `HYDRO4_DELAY=k` | Replaces each applied coupling wrench by the one applied k steps earlier. The bridge refuses older packets, so the probe injects (old − current). |
| `HYDRO4_RELOCATE=0` | Calls `resolve_overlaps=false`: no mask relocation. It also skips contact sampling, so it is not a pure relocation knock-out. |
| `HYDRO4_CANCEL=g` | Lab-only adaptive pump canceller (see Results). |
| `HYDRO4_GAUGE=n` | `diag3` only. Puts the Water gauge n cells beside each hull row instead of 1. |

### Forced heave: work over whole cycles

The analysis fits the vertical hydro force over whole cycles, after the start window plus one
cycle. Work per cycle is ∮F·v dt, using the prescribed velocity. "Ambient" is the held hull
projected onto the same period at the same nominal 3-cell amplitude; it estimates the part
due to shared excitation (the basin's own waves). Medians are over three seeds, except P=30
and P=90, which used one seed.

| Case | P (ticks) | Buoyancy W/cycle | Buoyancy lag | Resistance W/cycle | Net W/cycle | Ambient \|W\| max |
|---|---|---|---|---|---|---|
| Inlet Runner v1 | 60 | +352 [272, 880] | 19° | −2,850 | −2,596 | 123 |
| Inlet Runner v1 | 110 | +1,303 [1,114, 1,492] | 46° | −1,000 | +229 [−11, 426] | 504 |
| Inlet Runner v1 | 150 | +2,214 [1,414, 2,306] | 54° | −612 | +1,480 [673, 1,586] | 745 |
| Platform v1 | 60 | +483 [137, 1,186] | 12° | −4,285 | −3,798 | 496 |
| Platform v1 | 110 | +1,524 [1,301, 1,642] | 33° | −1,570 | −61 [−279, 33] | 1,025 |
| Platform v1 | 150 | +2,516 [1,116, 2,689] | 32° | −947 | +1,569 [159, 1,646] | 444 |
| Inlet Runner v2 | 60 | +827 [468, 1,082] | 59° | −2,617 | −1,788 | 122 |
| Inlet Runner v2 | 110 | +1,520 [1,404, 2,119] | 63° | −981 | +539 [509, 1,117] | 92 |
| Inlet Runner v2 | 150 | +1,229 [983, 1,534] | 31° | −613 | +615 [445, 917] | 198 |

- **Amplitude.** At 6 cells and P=110, the Inlet Runner v1's buoyancy work is +4,299 per
  cycle, but resistance is −6,373 and the net is −2,308. At P=60 the net is −19,095.
- **Free periods.** The free-run heave periods are 103 (Inlet Runner v1), 115 (v2), 103
  (platform v1), 181 (platform v2) and 70 ticks (Wave Hybrid); see
  [periods.txt](periods.txt).
- **Ambient surface.** The basin surface is not still without a hull: with the hull parked
  dry, gauge std is 1.0–2.6 cells in every 300-tick window, with a period of about
  130–150 ticks.

Full per-run values are in [forced-heave.txt](forced-heave.txt).

### Closed-loop counterfactuals (1,200 ticks, three seeds)

Values are the median [min, max] of the last-240-tick heave (peak to peak). For throttle
cases the drive distance is also shown.

| Arm | Inlet Runner v1 neutral | Platform v1 neutral | Inlet Runner v2 neutral | Inlet Runner v1 throttle (distance) | Platform v1 throttle (distance) |
|---|---|---|---|---|---|
| Off | 10.82 [9.8, 11.2] | 10.38 [7.9, 11.5] | 7.72 [7.7, 10.8] | 9.99 (72.4) | 9.96 (92.5) |
| Delay +1 step | 10.96 [10.0, 13.1] | 10.23 | 11.78 [6.8, 12.7] | 8.98 (76.7) | 7.80 (89.9) |
| Delay +2 steps | 11.72 [6.0, 12.4] | 10.87 | 10.35 | 9.88 (61.7) | 10.56 (93.8) |
| Delay +4 steps | 13.02 [11.4, 13.2] | 10.10 | 11.97 | 9.81 (61.8) | 11.98 (80.6) |
| No relocation | 17.22 [14.9, 22.6] | 16.27 | 14.82 | 14.11 (68.0) | 12.11 (86.4) |
| Pump canceller (lab) | 3.79 [2.0, 3.8] | 4.28 [3.6, 5.1] | 4.65 [4.0, 5.9] | 3.75 (73.0) | 4.73 (104.7) |
| Gauge 3 cells (lab) | 6.32 [5.7, 8.6] | 8.80 | 9.45 | 7.84 (56.3) | 9.55 (87.8) |
| Gauge 5 cells (lab) | 6.42 | 6.58 | 9.81 | 6.72 (**−4.7**) | 8.84 (99.1) |
| Calm 0.4 (existing) | 2.04 [1.7, 2.6] | 2.93 | 2.65 | 2.42 (80.9) | 3.14 (101.5) |
| Calm 0.8 (existing) | 1.73 [0.7, 2.2] | 2.66 | 1.65 | 1.65 (91.6) | 1.45 (112.3) |

With a disturbance (Inlet Runner v1, +60 downward impulse at tick 600), heave was:
- Off: 11.97
- Calm 0.4: 3.76 [1.4, 4.1]
- Canceller: 2.69 [2.5, 3.0]

Full rows (peak |vy|, pitch, drift, step cost, late buoyancy work) are in
[closed-loop-medians.txt](closed-loop-medians.txt).

## Findings

1. **In the synchronous probe, data age is not the driver.** Four extra steps change heave
   by −20% to +55%, with overlapping ranges. A one-step age explains 2–6° of a measured
   12–63° lag. The #1042 closed-loop correlation peaks (22–38 ticks), also measured in the
   probe, were therefore *not* pipeline delay, and that wording in #1042 is qualified.
   This says nothing about graphical Workbench latency or response refusal, which were not
   measured.
2. **The buoyancy phase lag is causal.**
   - *What the canceller does:* it fits the buoyancy deviation to heave offset and velocity
     by recursive least squares with forgetting factor 0.995. It removes only the fitted
     velocity component, and only while that component feeds energy in (b > 0).
   - *Result:* this alone cuts heave by about 55–65% in every vessel and model.
   - *Control:* with the hull held still, ambient waves give much less work than the pump at
     most periods. The platform at P=110 is the closest case, at 1,025 against 1,524.
3. **Relocation is not the energy source.** Without relocation, closed-loop heave rises by
   40–90%.
   - *v1 buoyancy pump:* falls (Inlet Runner P=110: +1,303 → +417).
   - *v1 resistance damping:* falls more (−1,000 → −384).
   - *v2:* the pump is unchanged (+2,119 → +2,184).

   The lag therefore lives in the free-surface response at the gauges. Charging the hull for
   relocation lift would not fix it, and would double-charge buoyancy.
4. **The v1 contact bias is a separate, constant force.**
   - *In forced runs:* the non-hydro part of the Inlet Runner v1 force averages about +157
     with a velocity-phase component near zero (P=60 run, single seed). It is a steady push, not a pump.
   - *Without relocation and contact sampling:* the v1 drift changes from −42 to +34 (v2's
     baseline is +34). The v1 bias therefore lives in the overlap/contact path, and it
     drives drift, not heave.
5. **Calm is already the matched bound.**
   - *The pump as a damping coefficient:* W/(πA²ω) is 13–35 force per cell/s across vessels
     at P=110–150.
   - *Calm 0.4:* its coefficient is τ·ρ·g·L·w. Estimating ρ·g·L from the measured v1
     hydrostatic stiffness (k ≈ 58–83 per cell) gives about 23–33·w (w = 4f(1−f) ≤ 1). It
     is the same size as the pump.
   - *Calm 0.8:* about twice that, so it adds net damping. That matches its stronger
     calming without throttle loss.
   - *Canceller:* it cancels only the pump and leaves more motion than calm 0.4 (its one
     win, the disturbance case, has overlapping ranges). It is therefore a **redundant
     assist and is not proposed**.
6. **Coherent-footprint sampling (gauge distance) is negative.**
   - *Helps:* the Inlet Runner v1 when neutral (10.8 → 6.3).
   - *Barely helps:* the platform.
   - *Worsens v2:* heave 7.7 → 9.5–9.8 and drift 34 → 51–68.
   - *Breaks Inlet Runner throttle:* distance 72 → 56 (gauge 3) and −5 (gauge 5), a loss of
     control.

   Not proposed.

## Throughput at matched simulation time

Median step cost was 8.7–9.4 ms for Off, calm, canceller, delay and no-relocation (Wave Flow
native tick about 6.8 ms of that).

The gauge-distance runs measured 8.7–10.9 ms. That batch ran under different host load; it
was not separately controlled, and the gauge read itself is a per-row constant. Neither the
canceller (a 2×2 recursive update per step) nor calm adds measurable cost.

## Work to work (correction of #1042)

From [work-to-work.txt](work-to-work.txt). Inlet Runner v1, x = 168, same units:

| Interval | Relocation lift proxy | Buoyancy work on hull | Resistance work on hull | Total coupling work |
|---|---|---|---|---|
| Ticks 0–1,200 (20 s) | 58,381 | +2,210 | −25,743 | −19,196 |
| Ticks 960–1,200 (4 s) | 15,268 | +8,645 | −5,357 | +3,195 |

The lift proxy is energy given to Water by the mask. It is not work on the hull and is not
directly comparable with hull work.

## Reproduction

Scripts are in [tools/](tools/), copied verbatim.

- **Runner.** `probe.sh` runs one probe run. `job.sh` assigns runs to CPU lanes. The
  `jobs_*.txt` files are the exact job lists.
- **Batches.** `batch4.sh` (forced and counterfactual), `batch5.sh` (canceller),
  `batch6.sh` (gauge, with an equivalence check) and `batch7.sh` (forced seeds and the
  noise floor).
- **Analysis.**
  - `forced.py`: whole-cycle projection of one forced run.
  - `forcedsum.py`, `forcedtab.py`: summary tables of forced runs.
  - `cfagg.py`: closed-loop seed medians.
  - `work.py`: interval work.
  - `period.py`, `gaugewin.py`: free-run periods and basin surface.
  - `manifest.py`: the run manifest.
  - `ledger.py`, `table.py`, `agg.py`: the HYDROMECHANICS-003 aggregation reused here.
- **Export.** `export4.sh` regenerates every table in this folder.

The paths assume the lab layout: WSL trees under `/home/i/hydro-003` and the checkout at
`C:\cs-hydro-003\src`. Raw per-tick JSON (286 MB) stays outside the repository.

## Limitations

- **Scope.** One basin, the motor and platform vessels, v1 and v2. Wave Hybrid was used only
  for the free-period estimate. Not covered: the amphibious hull, Fast Lip, Windows, GUI
  frame cost and hosted CI.
- **Forced runs.** Every rig part moves rigidly together, so joints stay satisfied, but pitch
  and surge are held. Real free motion couples them. P=30 and P=90 have one seed. The
  ambient floor comes from one held run per seed.
- **No-relocation arm.** It also skips contact sampling (`resolve_overlaps=false`). It is not
  a pure relocation knock-out.
- **Delay arm.** It delays the whole per-body wrench, including the attached equipment's
  rows.
- **Canceller.** It acts on the hull part only, in heave only, as lab GDScript. Logged
  buoyancy work excludes its own impulse.
- **Phase-lag figures.** They are medians of a first-harmonic fit. The P=90 v2 value (112°)
  is a single run.
- **Missing quantities.** The model has no momentum for mask transport. The Water potential
  energy ledger is not closed against parcels (see #1042).
