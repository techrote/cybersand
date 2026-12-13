---
title: Cumulative vehicle integration 010C
status: Current
document-kind: guide
scope: Selected tank and boat donors, shared ownership interfaces, ordinary entry points and source-matched qualification for the 010C donor lane
canonical-for: [cumulative-vehicle-integration-010c]
last-reviewed: 2026-12-12
related-documents: [cumulative-feature-reconciliation-009.md, pixelboats-cumulative-010c.md, workbench-water-lab.md, ../architecture/mechanical-consumers.md, ../architecture/workbench-mechanical-material.md]
---

# Cumulative vehicle integration 010C

**Draft/HOLD; integration and application qualification are ongoing.** This lane
recovers practical tanks and boats for the cumulative product. Mission 010A,
[PR #976](https://github.com/techrote/cybersand/pull/976), owns the product branch
and its one owner-facing Windows executable. Mission 010B,
[PR #981](https://github.com/techrote/cybersand/pull/981), supplies shared mechanical
and native interfaces. The vehicle donor is
[PR #982](https://github.com/techrote/cybersand/pull/982), branch
`completion/cumulative-vehicle-integration-010c`, starting from actual 009 product
`b9c2bce5da53e061b402cc9865c7cfef3d58e0b7`.

There is no vehicle-only runtime promotion, mainline merge or competing evaluator.
Ordinary vehicles use the supported coherent physical representations; unfinished
M5 compact/debris transitions are not a prerequisite for travel, buoyancy or work.

## Selected implementations

| Programme | Selected source | Preserved reference and remaining limitation |
| --- | --- | --- |
| PixelTanks | `8928d12b9f106515f797bdd6bb443a140a67756b`, #943; pressure-support implementation `27595024e200898742512ac5514aec152a056b38` | Qualified renaissance `231d9d1e38cd620bc2ecc6aaec1d323579e826b7`. Stable defaults remain; Bearing V4 is explicit and retains the original Windows held-load restart failure. |
| PixelBoats | CP13 `519482693611b1d5602218f5b77219cc10b12a69`, #968, including CP10 maritime machinery `670855ce1442411cce0728fd4e4634bc682529c6` | Fully green CP05 `49bbb4b5eeeb67257dc59544782b0ff0c9004b36` remains a comparison. CP13 restored accessible Water controls and passed Windows source/extraction; original Reef failures and Windows full Cargo deadline remain open. |

The supplied old tank identity ending `e5d2f5` was not the authenticated commit.
The actual #860 Genesis identity is
`a75947578d2f3127b1eef6538b440aa7ae5d13aa`. Programme #841 is an issue, not a PR.
These are intake corrections, not new acceptance claims.

The [tank checkpoint](../checkpoints/cumulative-development-baseline-010c-pixeltanks.md)
records original campaign identities, owner observations and the selected
pressure-support default. The [maritime guide](pixelboats-cumulative-010c.md)
records CP13 qualification and all existing maritime controls and environments.

## Published implementation checkpoints

| Published commit | Exact contribution and qualification scope |
| --- | --- |
| `290888ae2f8729f5d4bc124c3ad2f13b46d685cb` | Mature tank/machinery/native consumer recovery on 009; tree `f736522bc37ae3427eeec7d46ce264a99f0babe8`. |
| `8eb104e5e34ed7c379aac3a11ca2ec0305c44897` | Terrain-helper lifetime correction and twelve accessible tank Water profiles; tree `50d858c6c4538b40c879b949dd8177a66409fe81`. |
| `456640482352aa3ea91c30535c5262aa0a8d95d6` | CP13 consumers, shared launcher/Workbench/worker seams, native adapter union, corrected tank reopen and exact tank-v1 sampling; tree `432c67800421f726da36af1d0985fc80e2316bf4`. Requires the separately coordinated 010B native API port; this intermediate source is not itself a complete compiled boat product. |

The third checkpoint includes the published 010B safety changes through
`65d25f453b33628184e2f2765d944538421f29d5` and the reviewed 010A Workbench/Fast Lip
interfaces `382257e9599f3a7acdcb9f8859dd04d911a5ae3e` and
`7997f643bc384e6a71fc973473171150049f2d8b`. Their authority and original evidence
remain with those lanes. Final combined source and runtime identities will be
recorded with the executed qualification below.

## Shared physical contracts

Each active application owns one native World. Tank `MechanicalTerrain` and
`TerrainLab` borrow that World; they are released before any replacement.
Main-thread Godot/Rapier ownership, immutable copied samples, generation/roster
frontiers and original body/rectangle limits remain. Ordinary sample geometry,
mass, inertia and local COM stay immutable. Explicit tank equipment and maritime
loading may change mass/COM between complete samples while preserving the
admitted physical silhouette and the existing bounded property changes.

The extension retains cumulative local-COM/origin checks, sparse owner/proxy
high-water arrays, angular impulse accounting and the prepared candidate hash.
Paused occupancy reuse is refused for an active shard owner. The exact original
tank-v1 Water sampler is selected by its existing mechanical terrain contract;
maritime-v2 observation is not silently substituted for amphibian behaviour.
Tank Pump/Unweight changes body loading while fluid gravity remains 156.

The core shared native interfaces are supplied by 010B commit
`2146dce5939647a7a32f1bc9936b579226d142fa`, with the tank arrival-witness
restore seam `d4401d863d6015855b6a4d98a51bf798cdd268ea`. The interfaces are:

- Finite `withdraw_water_quantity` and `deposit_water_quantity` exchange for bilge,
  ballast, breaches and pumping, with actual Water quantity and mutation tracking.
- Bounded `impart_wave_flow` and its outcome/limit types for native sea drivers
  and hull wakes, without new transport or solver policy.
- Separate transient Water contact impulse observations, avoiding duplicate
  legacy Water feedback only for maritime-v2 bodies.
- Read-only `pressure_bulk_fall_speed` from the existing PF carrier state.
- Transient obstacle checkpoint capture/restore and CYPS6 Wave continuation,
  preserving cumulative PF/material-primitives format and hash domains.
- The existing optional `transient_granular_arrivals` restore argument, rebuilding
  tank arrival observation before the saved native clock is adopted.

010C changes the consuming extension and helpers. It does not independently
replace World transport or overlay the older CP12 Wave mask cache: the cumulative
World already has per-column bounds and inert-column handling.

010B native-only capture/replacement guards remain authoritative. Shared map
changes and fresh Apply acknowledge owner retirement before replacement. A
retained Apply with full mechanical custody gives an actionable refusal.
Tank reset/Apply constructs a new private unbound candidate, retires the old
bridge and physical viewport, then adopts it. Voyage capture refuses any retained
coherent/M5 registry, including one requiring replacement after retirement.

Actual compartment Water is part of vessel custody. Retained Water Apply refuses
nonzero compartments at preparation and rechecks them before consuming the
prepared token. A direct adjunct restore after preparation cannot silently lose
that quantity. Original finite bilge recovery supplies the positive path.

## Ordinary owner routes

From the feature launcher choose **Pixeltanks** to open the recovered machinery
Workshop. **F1** opens Controls; **F3** opens Engineering; **F2** returns through
owner retirement. Existing vehicle, canvas and environment selectors expose dry,
loose and wet travel, loaded climbing, cargo and terrain modification. Useful
existing maps include **The Traverse**, **The Ascent**, **Amphibious Transition
Laboratory**, **Mechanogenesis Tracked Excavation**, **Quarry Works**,
**Floodplain Engineering**, **Mechanical Proving Ground** and **Swamp Recovery**.
**Bearing V4 (next build)** remains separate from the stable default.

The tank **Water settings** button opens its Water Lab, exposing all twelve shared profiles, advanced settings and
actual native readback. Apply explicitly starts the same scenario with those
settings; it is not an unannounced conversion of an ongoing saved voyage.

Choose **Pixelboats** for the existing **Wavy Boats inlet** in the ordinary
Workbench. The four original expedition entries are **Rocky Archipelago**,
**Coastal Trench**, **Reef Passage** and **Open Water Cargo Route**. Use
**Boating… → World / vessel…** for a compact **Mechanical Basin** before a full
**Long Coast** or 8192 × 1024 expedition. The ordinary **F2** navigation and
Workbench authoring routes remain available.

While boating, the persistent strip includes **Water Lab…**, **Physics Lab**,
**Save voyage** and **Open voyage**. **F9 → Flooding** controls real ballast,
trim, valves, breaches, repair and bilge. **F9 → Tow and salvage** controls actual
targets and cables. **Ctrl Pump** changes weight assistance; **V** operates the
bilge. Full exact controls, vessels, sixteen environments and eleven lab presets
are in the [maritime guide](pixelboats-cumulative-010c.md#controls-and-water-comparisons).

## Meaningful Water and performance evaluation

The existing historical profiles remain available, including FreeMass, PF,
B2 pour/inertia references, Gameplay Wave and original Fast Lip. Apply/readback
tracks the accepted current native generation. Staged or refused UI values do
not relabel the active solver or saved voyage. Historical maritime B2 identity
is used only within its actual original configuration domain; later cumulative
inertia, pour, gas or capacity choices retain their own truthful readback.

Compare the same map, dimensions, vessel/loading and duration across profiles.
Record completed native ticks and coupled physical turns separately from render
FPS and frame time. Keep native tick cost, worker cost and semantic simulation
rate alongside the actual applied settings. A fast presentation of a slowly
advancing simulation does not establish useful Water performance.

The owner previously reported 5–12 FPS on the ocean. Linux llvmpipe measurements
cannot close that hardware finding. This lane checks new integration costs and
preserves access to configuration; 010A's cumulative Windows package provides
the owner test on TITAN RTX/Compatibility.

## Executed evidence and remaining qualification

The source-built tank-core diagnostic module used local source `7a4e7fbe1`,
SHA-256 `3fe93f69d235d8dc313bf9210d1cd9382a631c0070bf166386aa2de1bd84483c`.
It passed original locomotion, machinery, equipment custody, amphibious travel
and fleet checks. The original 537-check loaded-equipment reopen fixture passed
after clearing stale sleep before bridge reacquisition. Its initial ten failures
are retained. Original terrain restore passed 122/123 and identified the missing
shared arrival-witness restore flag; its positive rerun remains required.

Independent original/extended cumulative seam checks total 1,886 assertions with
zero failures on that scope: roster lifetime/admission, raw property frontiers,
Workbench canvas and fresh-process reopen, mechanical custody, retirement and
file transactions. Original graphical Water accessibility passed 30/30 at
1280 × 720 and 960 × 640. Graphical tank Workshop passed 25/25.

A focused tank Water module from `cf142f6f2669042e7ba7c768f3e1746f42cc0c38`,
SHA-256 `6ecb6b84a036c3217cfad8f08694a6d4261f6fbae5421f2b9890f57271730905`,
passed 428 native checks across all twelve profiles, 96 conserved-Water ticks
and 180 coupled tank turns; graphical same-scenario Water/retirement coverage
passed another 116 checks. These precede the final combined boat runtime.

Unified pure hydromechanics passes 3,007 checks, including the original tank and
maritime predicates. Original compartment algorithms pass 188,819 checks; these
are algorithm evidence, not a substitute for coupled application operation.

Local diagnostic tooling is Godot 4.7.2, GCC 14.2 and pinned godot-cpp
`101ae38034304346a46ea9ea84ae156d3e860496`, with the authenticated cumulative
Rapier Linux payload. Toolchain drift is explicit; these runs do not promote a
runtime or establish the final pinned Windows campaign. The maritime native API source and tank restore flag are now integrated. The
final combined native
admission, graphical navigation, Water controls, flooding, persistence, original
scenario and ocean-cost results are still pending at this checkpoint.
