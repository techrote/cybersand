---
title: PixelBoats neutral heave, drift and coupling (HYDROMECHANICS-002)
status: Current
document-kind: guide
scope: Causes of uncommanded heave and drift of ordinary Wave Flow boats, the opt-in flotation calm and bow-rise controls, and their evidence
canonical-for: [pixelboats-hydromechanics-002]
last-reviewed: 2026-12-15
related-documents: [pixelboats-owner-playthrough-refinement-001.md]
---

# PixelBoats neutral heave, drift and coupling

## Opt-in Workbench surface trial — 20 December 2026

From a fresh desktop launch use `-- --pixelboats --boat-harbour --boat-hull=pixelboat_motor`.
Omit `--boat-harbour` for the wavy inlet. In the launching process only, set
`CYBERSAND_BOAT_TRIAL=1` for the trial or leave it unset for stock. An ordinary
Workbench opening or expedition never activates the trial. The scene loads
paused at 768 × 512. Use P, W/S and A/D. Review the hull in Boating and the
Wave controls in Water Lab before mixing other actors.

`pixelboat_inlet.gd` supplies surface profiles to `pixelboats_panel.gd`.
The trial adjusts heave and pitch damping, thrust, bow rise, throttle response
and selected hull ballast. **Push by amount starts off for the entire Wave
World**, including other actors. This is an explicit comparison of a package
of controls. It cannot isolate an individual change. Subsequent loads retain
the player's Water choices. Reopening authored starts does not re-enable a
process flag. No native or backend update is required.

Windows x64 on base `7f34f8d926275ec1faac59af2bec31ccf77c2829` plus these
five Workbench files, Godot 4.7 stable, Rapier 0.35.2. Native DLL SHA-256
`da9ebcc6c89403a07cdf45cfb893c13473ec6658af5b84ba35afbe29809e5e14`.
The standard and trial harbour paths each passed 56 checks in
`--headless --script res://tests/pixelboats/test_inlet_fleet_launch.gd` with
the harbour arguments above, separate writable profiles and a 150 second limit.

For the fleet probe set `BOATS_OUTPUT` to a fresh writable folder per arm,
`BOATS_LIST=motor,skiff,hydrocraft,rescue,survey,tug,platform,barge,flood_test,motor:loaded,platform:loaded,motor:balanced:inlet,rescue:balanced:inlet`
and use `--headless --script res://tests/pixelboats/test_inlet_fleet.gd`.
The earlier 13 paired runs used 1,500 ticks per case, one worker and two
Wave rounds per tick. Water quantity was conserved. In the last 300 idle
ticks across nine balanced harbour hulls, absolute drift fell from 14.19–47.24
cells to at most 0.93 and heave range from 3.78–13.82 to at most 1.35.
Retain the negatives. Inlet Runner harbour reverse travel fell from 57.17 to
28.21 cells and Platform and Barge still hit wake sampler capacity. Keep this
trial optional. These measurements do not establish 60 Hz or general acceptance.



**Draft/HOLD — HYDROMECHANICS-002.** Base: #1025 head
`a0b19ce5944ef4be9ab6a0dd04d975d7e0b21726`, tree `67d958b9c47ca6cece075af281172de5f9bdcb05`.
The donor changed no native runtime. Its base Linux runtime rebuilds bit-identically to the
committed `ec1e363b20fd59717c7d8d0c17031f8d9bded7a9d703336c2e34fd95d442bd50`. Defaults, saves,
force models, Water laws and the [owner refinement](pixelboats-owner-playthrough-refinement-001.md)
routes are unchanged. Owner acceptance remains open. Evidence:
[record](../audits/pixelboats-hydromechanics-002/README.md).

## Findings

Measured on the authored Mechanical Basin (496 cells between walls, 150 deep). The route is the
ordinary native World and Rapier owner, gameplay Wave settings with two rounds, neutral input
and Inlet Runner unless stated. Late values cover the final 240 of 1,200 intervals at 1/60 s.

1. **Self-excited heave, not a residual current.** With the true (finite-difference) hull
   velocity, native hydrostatic buoyancy does net **positive** work on heave and pitch. The
   rates are +1,076/s for v1, +1,105/s for maritime-v2 and +3,476/s for v1 without spray. Drag
   dissipates the same energy. Buoyancy does about zero work (−1.4/s) in the calm
   original-Water control. A least-squares fit of buoyancy F = F₀ − k·y + c·ẏ gives
   k ≈ 56 and **c ≈ +15 to +18** (negative damping) for v1, against drag c ≈ −11.5 to −12.8.
   For v2, k ≈ 33 and c ≈ +6.8 against −6.4. Buoyancy lags the hull by 6–14 ticks. A lagged
   restoring force F = −k·y(t−τ) has c = k·sin(ωτ)/ω ≈ +8, which matches the order of the fit.
   The heave is a limit cycle (period ≈ 1.7 s). It does not decay over 60 s (10–14 cells).
2. **The injected energy comes from the cellular hull boundary.** Each tick
   `CyberNativeCellWorld::reconcile_overlap` relocates Water cells swept by the hull mask to
   an ejection target, or launches them as spray parcels. The hull is not charged
   consistent work for lifting that Water, and the moving mound returns through the exterior
   hydrostatic gauges after a delay. A phase-lead compensator (B + τ·dB/dt, τ = 0.10–0.25 s)
   did not help, so this is not a pure delay.
3. **The basin itself is not still.** With the hull parked dry on the dock (wet area 0
   throughout), the flat authored Water settles about 2 cells and sloshes. Far-field surface
   std is 1.7–3.6 cells in the first 10 s and 0.3–1.4 cells after 50 s. The settling begins
   at the left dock within 10–30 ticks, identically with or without the boat. A boat that rides
   the Water can never show zero heave here. With the boat, the basin stays 2–5× more agitated
   than the dry control.
4. **Drift has two separate mechanisms.** In v1, legacy World Water-contact impulses, which
   v1 adds on top of hydrostatics, apply a steady **Fx ≈ −22 and Fy ≈ +172 (down)**. That push
   carries the hull to the dock in about 600 ticks (−42 cells), and it persists with spray off
   (−11, +121). It is a property of the original force model and is left unchanged here. In
   v2 those contacts are excluded and the hull follows a sampled surface current of +3 to
   +6.6 cells/s beside it (+42 cells). Moving Water may carry a boat; the current shrinks as
   heave falls.
5. **Wave knobs do not fix it.** Four or eight Wave substeps, and 16× or 256× more Wave
   damping, change heave by only 0–30%, leave the buoyancy velocity term at +14 to +16, and
   leave drift unchanged.
6. **Weight distribution matters for pitch.** The Inlet Runner's centre of mass sits about
   1.0 cell ahead of its centre of buoyancy, so it floats about 10° bow-down. One unit of
   ballast moved aft (trim −0.8) gives 3.2° and a pitch range of 0.24. Moved forward it gives
   17.4° and heave 16.6. This is an authored balance choice for the owner, not a numerical
   defect. Thrust is mounted at (−26, 8)·scale, aft and below the origin, so full throttle
   lifts the bow (≈5° over 3 s at the default gain in calm Water).

## Controls added (opt-in; absent means unchanged)

These are **authoring/API settings**, supplied in the actor's saved options or
through the existing boat-parameter API. This change adds no dedicated ordinary
Workbench sliders or toggles for flotation calm or bow-rise gain. The observer's
environment variables select test inputs, not an owner UI control.

**Flotation calm** (`workbench_options.flotation_damping`, seconds 0–1, and the separate
`flotation_pitch_damping`, default 0) is a main-thread
[helper](../../godot/scripts/pixelboat_flotation_damping.gd) applied in
`WorkbenchBridge.apply_packet` from the actual Rapier state:

    K_heave = ρ·g·L,  K_pitch = ρ·g·L³/12          (2D per unit depth; cell, mass, s units)
    F_y = −τ·K_heave·w·(v_y − u_y),   M = −τ_p·K_pitch·w·ω,   w = clamp(4f(1−f), 0, 1)

Here ρ is the hull's Water density coefficient (0.02), g the coupled gravity (156 cells/s²),
L the body's local X span across its rectangles, f the wet fraction and u the sampled
Water velocity. L is an authored geometry approximation, not the longest extent or a
measured instantaneous waterline.
Water-frame work is −τKwv² ≤ 0, so the control is passive. Each step removes at most half of
the relative speed. It supplies the radiation damping the cellular coupling lacks; it is a
gameplay assist sized from physics, not a hidden correction. It is GDScript only, with no
native, Water, save-format or default change. Saves admit the optional keys only when present.

**Bow-rise gain** (`boat.thrust_pitch`, 0–4, absent = 1) scales only the thrust line's moment
about the COM in `pixelboat_controller.gd`, like lowering the propeller line. Without
finite shaft power the thrust force is unchanged. With finite shaft power, force may
be reduced to keep the actual gained wrench within the same rating. It is intended
for the "manage bow rise under hard acceleration" mechanic.

## Integrated finite shaft-power correction — 15 December 2026

Current local correction starts at `codex/admit-assists`
`597881165abc19420dc98cafc6efe2cf64a6956f`. It changes only the controller,
`test_pixelboat_flotation_damping.gd`, the damping helper's length description and
this guide. It changes no native/Water law, default setting, save schema, runtime
library or owner control. These four uncommitted files are the local delta; the
retained donor results below are not new integrated-source execution.

The donor multiplied propulsion torque by gain g after limiting force for the
original mount. Its finite-power work/readback therefore omitted gained rotational
work. At zero velocity, m=3.5, I=1000, mount.y=8, g=4, dt=1/60 and shaft power=1,
it reported 0.016667 work while the returned force/moment imparted 0.0624183,
3.745 times the available step work. This negative control remains retained.

Current `pixelboat_controller.gd::advance` uses the actual propulsion wrench:

    r_eff = g · mount.y
    s = propulsor_speed − (g−1) · angular_velocity · mount.y
    W = dt · F · s + 0.5 · dt² · F² · (1/m + r_eff²/I)

The original bounded quadratic solver now limits this W to the same shaft step
budget. `propulsive_power` and `propulsive_step_work` report the actual gained
propulsion wrench; `propulsor_speed` still describes the original sampled physical
mount. Steering, brace and other independent forces are outside this isolated
propulsion work bound. Opposing motion can still do negative work; reverse keeps
its original force/power scaling. A non-unity gain requires finite angular velocity.
Absent gain and exact gain 1 retain the original arithmetic path and settings.

Local isolated validation uses official Godot
`4.7.stable.official.5b4e0cb0f` console SHA256
`d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c`.
A minimal headless project copies the actual profile/controller/damping scripts
and the new regression helper functions verbatim; it loads no native or Rapier
extension. Its APPDATA and LOCALAPPDATA are scoped outside the worktree, and the
retained engine package is read only. New controls compute work independently
from returned world-space force and torque, covering stationary gain 4, gains
0/1/2.5/4, rotated forward/reverse motion with both angular signs, exact
unity/absent equality, nonfinite rotation refusal and local X span.
The command is `godot --headless --path <isolated-project> --script
res://power_regressions.gd`: 72 checks, zero failures. The identical observer/test
against the retained uncorrected controller fails 33/72 checks, including actual
work and finite-work readback for the stationary counterexample. It is an expected
adverse result, not waived validation.

A separate `default_probe.gd` runs absent gain with shaft ratings 0/1/8800,
forward/reverse, both angular signs and two orientations: all 24 complete response
JSON records are byte-identical before/after. Their common serialized line SHA256
is `f9ea2301b78a754d021074496f0c3cb74d7cd9e2591ccec4ceb0139fc9502f0b`.
Logs (`before.log`, `after.log`, `power.log`, `adverse.log`) and the copied-helper
identity remain in the external assessment at
`Consolidation-001/assists-power-readers-20261215`. These are isolated controller
results, not the full Rig/Setup, native, graphical or owner qualification; full
integrated Windows runs remain a separate gate. Existing neutral-limit failures
and owner HOLD remain unchanged.

## Results

These are retained donor measurements, not new integrated-source qualification.

Three alternating matched pairs ran through the official flotation observer with the same
runtime, headless and synchronous. Outcomes were bit-identical within each arm across pairs.

| Inlet Runner | Late heave | Peak heave speed | Pitch range | Drift | Wall s / simulated s |
|---|---|---|---|---|---|
| v1 base | 9.78 | 17.18 | 0.360 | −42.1 | 0.520 (0.497–0.541) |
| v1 calm 0.4 | **2.58** | **4.81** | 0.234 | −40.8 | 0.514 (0.492–0.600) |
| v2 base | 7.72 | 14.52 | 0.148 | +42.3 | 0.508 (0.505–0.512) |
| v2 calm 0.4 | **1.77** | **5.19** | 0.275 | +40.1 | 0.510 (0.497–0.517) |

Sweep (single runs): v1 heave at calm 0.2/0.4/0.8 = 2.47/2.58/1.73; heave 0.4 + pitch 0.2 =
1.62 with pitch 0.106. Floating Engineering Platform: v1 11.50 → 2.66, v2 9.08 → 2.27, with
pitch range 0.26 → 0.15 and 0.21 → 0.13. On a settled original-Water start, heave-only calm
keeps bow rise (4.9° → 4.6°), distance under W (54.2 → 54.5) and pitch-key response
(8.76° → 8.70°). Adding pitch calm reduces pitch-key response to 5.75°, which is why pitch
defaults to off. On gameplay Wave from x 260, calm at the default gain reduces post-release
pitch range from 22.0° to 9.3° and lets the hull travel farther (42.7 → 50.5 cells). With
`thrust_pitch` 2.5 or 4, bow rise reaches 18–34° and heave under throttle falls from 6.8–11.8
to 2.9–3.2 cells with calm. Water quantity was exact in every run.

The preregistered neutral limits (1.5-cell late heave, 4 cells/s peak, 0.08 rad pitch,
10-cell drift) are **still not met** on gameplay Wave. Heave and peak speed come close at
calm 0.8 and with pitch calm; drift does not. The basin's own surface noise floor (point 3)
and the v1 contact bias (point 4) remain.

## Not changed, and next steps

* Energy-consistent mask displacement (charging the hull for relocated Water) is the root
  repair for point 2. It changes native coupling and the Water exchange and needs its own
  review, native rebuild and runtime publication.
* The v1 Water-contact bias needs an owner decision: v2 already excludes those contacts.
* The authored hull balance (bow-down trim) and a default `thrust_pitch` are owner
  feel choices.
* Graphical frame cost, Windows behaviour and per-stage coupling profiles (candidate search,
  quadrature, Rapier, spray, draw) were not measured here. Native tick time on this basin
  was 5.8 ms (Linux, one worker).

### Integrated Windows control on 15 December 2026

For the same [integrated Windows source and binaries](fragment-contact-004.md#integrated-windows-verification-on-15-december-2026),
`Godot --headless --path godot --script res://tests/test_pixelboat_flotation_damping.gd`
passed all 100 checks, including the Rig and Setup paths. The separate
hydromechanics, checkpoint, hydro geometry, maritime hydrodynamics and mechanical
boat boundary fixtures also passed with those controller and damping scripts.
No local per-test timeout was set. Neutral heave and drift still require
independent assessment. The optional authoring controls leave defaults intact.

## Harbour tuning on the Workbench — 17 December 2026

In PixelBoats → Hull and propulsion, stage **Heave calm (s)** and
**Pitch calm (s)** independently (0–1 s, stock 0). Try 0.8 and 0.2 in
Still-water harbour. Leave **Bow rise ×** at 1 initially. Use **Apply hull
tuning** and wait for the owner replacement. Terrain and pose survive,
controller state restarts. Pitch calm resists pilot input too. Restore
0, 0, 1 and apply to remove the three optional keys. The existing voyage
format carries these settings. This does not anchor the boat.

For a separate Wave Flow experiment, open Water Lab → Wave tuning.
Set **Push by amount** to 0 and apply with **Apply solver / tuning**.
This changes Water reaction for the **whole World**. A thin wet cell can
then push as strongly as a full one, including against other actors.
Use a separate voyage for experiments. For a quieter surface too, stage
**Harbour calm · whole World** and apply. It sets body_push_by_mass 0,
calm 512, calm_damp_shift 3, stick 512, coast 16, damp_shift 7, deep_gain 0,
floor_gain 0, flux_smoothing 0 and sleep_after 30. Other staged values
including spill remain yours. **Gameplay default** also resets spill.
Keep a copy of custom values before replacing them.

### Windows observations

Local scratch delta on integrated main 3cf317b34831f457bc486a61361f20b41e7a6f6b
with the PixelBoats panel, Water spray panel and flotation UI test changes.
Windows evaluator 17064547600 from application f8f6e9dde3c2425fd7deb76d4ed286982b5bb8f0,
Godot 4.7, Rapier2D 0.35.2. The graphical test
`Godot --rendering-method gl_compatibility --path godot --script res://tests/test_owner_playthrough_flotation_ui.gd`
passed 34 checks on TITAN RTX 581.80, including a loaded profile switch, staged and acknowledged
changes and restore. Separate fresh-process voyage readback retained
0.8, 0.2, 1.5 and the Wave preset.

An external headless Workbench probe started each vessel fresh at x=354
in Still-water harbour, 768×512, Balanced, Wave Flow, six workers, driver
off, original wet-surface forces. Sample the first hull every 30 physics
steps through 2,400 (2,399–2,400 native ticks). Signed horizontal change
and sampled vertical range in cells over steps 1,200–2,400 follow.
Stock, Off plus calm hull and Harbour calm plus calm hull were repeated
in an isolated profile. All six repeats agreed to the precision shown.
Other rows are single trials per hull. Calm hull means 0.8/0.2/1.

| Setup | Runner Δx | Runner y range | Platform Δx | Platform y range |
|---|---:|---:|---:|---:|
| Stock | −171.93 | 10.02 | −93.88 | 8.54 |
| Calm hull only | −124.52 | 2.03 | −122.40 | 2.47 |
| Push by amount off | −3.04 | 6.02 | +1.11 | 6.57 |
| Off plus calm hull | +0.02 | 1.23 | +0.14 | 1.35 |
| Harbour calm plus calm hull | −0.13 | 0.58 | −1.04 | 0.81 |

Selecting maritime forces in the same panel, keeping stock Wave settings
and retaining the displayed density, drag and slam, yielded +17.81 and
+4.41 cells of late drift respectively. With calm hull those became
+38.31 and +40.59 even as vertical ranges fell to 1.10 and 1.58.
Changing the contact model alone does not guarantee station keeping.

With push by amount off and calm hull, the Runner pitched from 6.9°
to 15.0° during D (steps 90–150), then 9.9° to 3.0° during A (180–240).
W (300–540) moved x from 354.4 to 411.0 and S (720–1,020) from 419.2
to 378.2. This checks response in one basin. It leaves current-following,
loaded voyages, mixed actors and owner handling acceptance open. The
original neutral qualification remains failed. Defaults are unchanged.

The Loaded / deliberate profile (1.6× mass, 1.4× inertia, 1.15× drag)
gave late Δx of −42.05 and −58.29, vertical ranges 13.41 and 13.09
for Runner and Platform. With Push by amount 0 plus calm hull, those
became −0.73 and +0.62, ranges 0.49 and 1.90. Harbour calm plus calm
hull gave −0.51 and −0.11, ranges 0.47 and 0.59. Each loaded case ran
once. The profile changes several parameters together and does not test
cargo pickup, shifting payloads or unloading.
