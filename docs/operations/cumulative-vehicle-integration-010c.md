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

**Draft/HOLD; recovered consumers have passed the coupled diagnostic application campaign.** This lane
recovers practical tanks and boats for the cumulative product. Mission 010A,
[PR #976](https://github.com/techrote/cybersand/pull/976), owns the product branch
and its one owner-facing Windows executable. Mission 010B,
[PR #981](https://github.com/techrote/cybersand/pull/981), supplies shared mechanical
and native interfaces. The vehicle donor is
[PR #982](https://github.com/techrote/cybersand/pull/982), branch
`completion/cumulative-vehicle-integration-010c`, starting from actual 009 product
`b9c2bce5da53e061b402cc9865c7cfef3d58e0b7`.

There is no vehicle-only runtime promotion, mainline merge or competing evaluator.
Ordinary vehicles use supported rigid and articulated Rapier representations; unfinished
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
remain with those lanes. The final shared implementation is published at `544f9aa195d28358c225623be6dbe22d734a9eb7`,
tree `db0b0c0d320190829f09a2ed63ca705cda24f415`; the portable class registry follows
at `431c0d0e7fe7ef28ec139e006e36e25464e055cb`, tree
`5aa5b592751945f944e4b65aab0417165069de1e`. These are exact tree equivalents
of local build source `cb00a33e008fc418bbbf1ccf28edb7c203925adb` and tested
application `0be0eaf1a7a30e714e8d55819696434d829f5d13`, respectively.

GitHub recorded #982 merged when 010A consumed the earlier `45664048` checkpoint
through `19d5f726`. Later commits remain on the same assigned donor branch; the
closed PR snapshot is not its current branch head. The final product and any
mainline decision remain with 010A.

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
restore seam `d4401d863d6015855b6a4d98a51bf798cdd268ea`. Final admission also
requires `bd90d8523ab28185baec319c15c78675080cf724` for paired compartment
custody and driver/capture ownership, plus
`c8f5625833b0df2ec3aab7c8024552ab55313642` for schema/Water-law agreement.
The interfaces are:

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
prepared token. Public nonzero compartment restore is refused; nonzero inventory reopens
only with its paired native checkpoint. Original finite bilge recovery supplies
the positive dry-Apply path.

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

## Executed application evidence

The final common diagnostic module was compiled from `cb00a33e0` / public tree
equivalent `544f9aa1`. SHA-256 is
`2ad7566c69252155834033b91b1fb8347fb009acf2a0c5298cf580c430f439a8`
(9,070,960 bytes). All twenty translation units, link and complete editor import
passed. The application was frozen at `0be0eaf1` / public `431c0d0e`; its only
delta from that native build was the verified sixteen-class portable registry.
Every final case recorded the actual source and module identity.

| Final common-module case | Executed result | Physical or ownership evidence |
| --- | --- | --- |
| Same ordinary graphical application | 83 checks, zero failures | Actual tank D drive, F2 retirement, boat flotation and W drive, live voyage Save/Open, and confirmed launcher return. The tank moved 13.75 cells over 92 native turns. Boat throttle moved 9.49 cells over 72 native / 73 physical turns. |
| Water controls and Restore | 58 + 23 checks, zero failures | Accepted Fast Lip rounds 3, coast 256, throw 512, launch budget 1024, capacity 32768 and workers 2 survive Reset/Restore. Staged rounds 4/workers 1 stay unapplied; cumulative B2 pour/inertia/gas settings remain truthful. |
| Native custody admission | 60 checks, zero failures | Unpaired nonzero compartment restore refuses; paired wet continuation succeeds; real bilge returns Water before retained Apply. |
| Shared boat boundaries | 174 checks and 26 independent adverse controls pass | Both empty-mask PF/B2 schema mutations refuse without altering native hash, mask reservation, generation or quantity. Four acknowledged retirements/reopens and four exact paired wet continuation ticks pass. |
| Original amphibian | 33 checks, zero failures | Dry travel, Water entry, supported floating and dry return; Water inventory exactly 9,720,600. |
| Original loaded-equipment reopen | 537 checks, zero failures | Actual file reconstruction, moving articulated equipment, subsequent process/physics frames and retirement. |
| Tank Water profiles and wet comparison | 428 + 21 checks, zero failures | All twelve profiles/readbacks and invalid-admission/lifecycle controls; three original solver references each execute 1,500 force-driven wet turns with conserved Water. |
| Original engineering work cycles | 195 checks, zero failures | 7,487 actual coupled turns; dozer relocates Sand, loader transfers 30 cells, excavator transfers 27, and recovery crawler pulls a physical peer across wet terrain. Carried mass changes and finite winch assistance are recorded. |
| Graphical tank Workshop and Water panel | 25 + 116 checks, zero failures | Ordinary controls, original environments, actual Apply/Step and all twelve profiles; native readback and separate clocks/costs stay visible. |
| Original boat Workbench | 276 checks, zero failures | Twenty-two real phases including propulsion, loaded flotation, assistance, focus, ballast, target fences, waves, terrain edits, reset and authoring. |
| Original native flooding | 12,653 checks, zero failures | 1,801 real native ticks, finite ingress/discharge and compartment loading. |
| Flooding through ordinary Workbench | 71 checks, zero failures | Wet Apply refusal preserves exact paused state; actual bilge discharge permits dry retained Apply and clears the owned Water. |
| Cumulative pressure checkpoint | 663 checks, zero failures | PF and B2 use actual CYPS4/hash4; original donor bulk-format-8 predicate is explicitly recorded false rather than changing native identity. |
| Tow and winch | 44 checks, zero failures | Real bodies, finite line/winch work and cargo custody. |

The isolated original Long Coast graphical case passes 447 physical/publication
checks but remains slow on this hosted software renderer: 4.54 render FPS and
5.17 native/physical steps per second over 180 actual turns. Its sampled median native
step is 92.75 ms and median frame wall time is 185.95 ms. The original graphical
fixture has external forcing off; it retains real native Wave and hull coupling.
Its saved world-view crop is 1409 × 793. This functional pass
is not performance acceptance.

A bounded comparison with separately built exact CP13 uses the unchanged native-only
Long Coast fixture and common tools. Both pass 1,135 checks, but the cumulative
128-tick steady interval advances at 28.51 native ticks/s versus CP13's 51.25:
44.38% lower throughput. Initialization/checkpoint phases make the cumulative whole
fixture faster overall, so the regression is explicitly scoped to steady native
work. Its cause is not isolated to 010C. The two original graphical cases use
different camera scales and saved world-view crops; their roughly five native
ticks/s observations are retained without a matched-resolution FPS claim.

Final advanced maritime and isolated ocean observations are recorded in the
[source-bound 010C handover](../audits/cumulative-development-baseline-010c/handover.md).
That record separates earlier tank-core evidence from the final common-module
campaign, and preserves the initial failed runs and all original retained failures.
No assertion total substitutes for the recorded physical phases.

The original tank-only terrain fixture remains 122 passing assertions and one
failed denial of explicit ordinary-Workbench hydro admission. That old denial
conflicts with the intentionally recovered CP13 opt-in boat contract; the original
fixture is retained unchanged. The original boat hydro population verifies the
supported explicit profile and unchanged ordinary-body defaults. This result is
not reported as an untouched 123/123 pass.

## Limits and delivery

The original strict held-load Bearing V4 failure was reproduced on the earlier
focused tank diagnostic build (`6628f688` application, native SHA-256
`6ecb6b84a036c3217cfad8f08694a6d4261f6fbae5421f2b9890f57271730905`);
it was not rerun on the final common module. V4 remains optional and visible
in the Workshop. Loaded loader/excavator grade work uses
the existing finite winch; unaided completion is not claimed. Wet-sand bearing
passes record no soil relocations and do not establish a saturated-soil model.
Original Reef refloat and long-route Reef/Cargo deadlines remain visible.

The recovered tank continuation format still refuses Wave saves while retaining
the previous file. Native CYPS6 and supported boat Wave voyages are separate
contracts. Boat pressure voyages are admitted only for the historical maritime C1024
domain: zero pour, B2 inertia off and exact gas cadence/recheck/atmosphere
settings. Later cumulative settings remain available for physical comparison
and Restore, but their live voyage save is disabled. Historical donor CYPS8 is
not reinterpreted as cumulative CYPS4.

The CP13 render-journal compactor was off by default and remains omitted. Its
opt-in shared ACK/recovery/publication path has not been qualified on this
cumulative foundation. The original finite ocean tile-grid budget and cumulative
payload/ACK fences remain; omission alone does not establish a regression from
the donor default. The redundant CP12 column cache is also omitted because the
cumulative World already implements stronger bounds and inert-column handling.

Diagnostic tooling is Godot 4.7.2, GCC 14.2, GNU ld 2.44 and pinned godot-cpp
`101ae38034304346a46ea9ea84ae156d3e860496`, with authenticated cumulative Linux
Rapier `e2be5d38669582939730dc03492c5df9ca200ce93d5d3c489d55d6aa5954fc6e`.
Toolchain drift and llvmpipe software rendering are explicit. These runs do not
establish TITAN RTX performance, repair the owner's original 5–12 FPS ocean
finding, or promote a runtime. The one source-matched Windows evaluator and
resulting cumulative acceptance belong to 010A.
