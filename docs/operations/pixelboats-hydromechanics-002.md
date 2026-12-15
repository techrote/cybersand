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

**Draft/HOLD — HYDROMECHANICS-002.** Base: #1025 head
`a0b19ce5944ef4be9ab6a0dd04d975d7e0b21726`, tree `67d958b9c47ca6cece075af281172de5f9bdcb05`.
The native runtime is unchanged. The base Linux runtime rebuilds bit-identically to the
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

**Flotation calm** (`workbench_options.flotation_damping`, seconds 0–1, and the separate
`flotation_pitch_damping`, default 0) is a main-thread
[helper](../../godot/scripts/pixelboat_flotation_damping.gd) applied in
`WorkbenchBridge.apply_packet` from the actual Rapier state:

    K_heave = ρ·g·L,  K_pitch = ρ·g·L³/12          (2D per unit depth; cell, mass, s units)
    F_y = −τ·K_heave·w·(v_y − u_y),   M = −τ_p·K_pitch·w·ω,   w = clamp(4f(1−f), 0, 1)

Here ρ is the hull's Water density coefficient (0.02), g the coupled gravity (156 cells/s²),
L the body's longest local extent, f the wet fraction and u the sampled Water velocity.
Water-frame work is −τKwv² ≤ 0, so the control is passive. Each step removes at most half of
the relative speed. It supplies the radiation damping the cellular coupling lacks; it is a
gameplay assist sized from physics, not a hidden correction. It is GDScript only, with no
native, Water, save-format or default change. Saves admit the optional keys only when present.

**Bow-rise gain** (`boat.thrust_pitch`, 0–4, absent = 1) scales only the thrust line's moment
about the COM in `pixelboat_controller.gd`, like lowering the propeller line. Thrust force
is unchanged. It is intended for the "manage bow rise under hard acceleration" mechanic.

## Results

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
