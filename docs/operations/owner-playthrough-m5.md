---
title: M5 owner playthrough refinements
status: Experimental
document-kind: guide
scope: Issue983 practical ObjectShard correction; owner physical evaluation remains outstanding
canonical-for: [owner-playthrough-m5]
last-reviewed: 2026-12-17
related-documents: [cumulative-mechanical-owner-evaluation.md]
---

# M5 owner playthrough refinements

**Experimental / Draft / HOLD.** These changes retain the existing full-body,
compact and native representations and their capacity limits. Qualification is
case-specific; the complete mixed-destruction domain is not accepted by a
successful individual route.

## Owner routes

**Loaded Masonry Cascade.** Open Destruction Workshop and select Masonry Cascade.
Remove Pier1 footings immediately as a control. Resume until the other three
piers have settled, then pause and remove Pier2 footings. Resume. The three
storeys should fall about ten cells onto the floor while Pier3 stays steady.
The removed footing marker clears after actual native and terrain acknowledgement.
The witnessed support operation removes only unchanged ambient World-owned Wall,
rebuilds the actual terrain and wakes the bounded full-body cohort. Ordinary
painting retains its existing physical-custody fence. The experimental loaded-support branch also admits
up to 64 marked cells in one transaction with active compact fragments. Larger
groups refuse as a unit. After terrain installation the main thread wakes the
verified cohort of up to 16 full bodies and the configured compact roster without changing pose
or velocity. The native owner mirrors the observed wake. Other owners, motion
claims and occupied cell centres stay protected. Sleeping bodies can report no
contacts, so this path does not rely on a nonempty contact list.

**Fragmentation Tower.** Set two mechanical segments and Bounce, then reset.
Cut module 14 and release compact. After settling, remove the second landing
shelf. Compare with removing the first shelf in a fresh run. Module 2 provides
an indirect load through the intervening bodies. Remaining posts can still
carry part of a load. The marker confirms removal, not guaranteed collapse.
The regression is `godot/tests/test_object_shard_m5_loaded_support.gd`.

**Acid Undercut.** Resume briefly so the three counterweighted structures rest on
their left foundations. Pause, choose Add marked reagent, then resume. Native
Acid cuts the three-cell-wide necks. The unsupported arms fall to the floor;
the supported counterweights remain on their foundations. All bodies use ordinary
scene gravity156. The previous recipe held original sources at gravity_scale0;
its suspended remnants were a physical fixture error. The correction does not
change damping, native Acid rules, solver speed or presentation speed.
Actual selected-server readback reports gravity156, linear damping0.1000000015
and angular damping1.0; the node's additive damping properties remain zero.
The new arm falls to the ground within the first60 native intervals. The original
zero-gravity hold, rather than a damping adjustment, explains its suspended
remnants. Per-interval timing separates physical progress from screenshot waits.

**Fragmentation Tower.** Cut source2 and release compact, then cut source6 and
release native at the initial paused frontier. The baseline reproduces a terminal
mixed-continuation refusal at native tick83, after physics step328→329. Its first
native predicate is `protected_motion_claim / claim_already_penetrated` at native
cell183,172 against full body2. Exact contact occurred at swept fraction0.43004556,
before the raster's proposed last-clear cell. The corrected native contact path
retains cell183,171 after checking its complete path against every actual owner
shape and native storage. Receipts retain both proposed and accepted destinations.
This removes that penetration, but the same actual mixed route subsequently
reaches a distinct `contact_quantization_adds_energy` refusal at tick83,
physics step331, against a compact body at native cell183,166. Its analytic
contact response dissipates energy, but independent nearest rounding adds about
0.578 energy units. The corrected quantization first retains an admissible nearest
result, otherwise checks the four adjacent floor/ceil velocity choices with the
same energy, speed, compressive-impulse and reciprocal-momentum guards. The exact
recorded interval passes without relaxing those guards.

The next refusal at tick84 / physics step335 was a contact-order defect. Two
native carriers touch the same compact body at fractions0.169537 and0.934148 of
the actual completed physical segment. Row order planned the later carrier
first, blocking the earlier carrier's otherwise clear leftward chain. The
coordinator now inspects the exact immutable pose cohort once and plans contacts
in ascending measured contact fraction, retaining row order for exact ties.
Its derived cache is bounded by the existing4096-claim limit and is included in
the storage accounting. The existing chain, probe, custody and energy limits
remain unchanged. A reduced value-world regression distinguishes the clear
chain from a genuinely blocked control; actual Godot crosses that interval.

The same actual mixed route then stops at tick85 / physics step339 with
`contact_chain_destination_unavailable` at native cell182,170 after two planned
relocations. **Tower gameplay remains unresolved.** Every earlier failing receipt
and this next interval are retained. Export diagnostics reports actual partial
mechanical/native consumed time and the separately published view frontier.
Local exact-contact, full coordinator and independent active-set regressions
pass; they do not turn this continuing gameplay refusal into a successful route.

A separate bounded alternative-placement prototype was evaluated and rejected.
It crossed that339 interval but stopped at85/340: carrier183,171 had both
outward cardinal paths obstructed by full body2. The full actual Tower route
therefore remained incomplete. Its exact patch, first interval and geometry
calculation are retained in `m5-tower-placement-rejected-local` evidence; none
of that prototype is in the product. A coupled coherent/native/coherent response
would need its own physical qualification.

### Inspecting a held frame

When a mechanical interval fails, the Workshop disables playback and
single stepping. **Held** identifies the last published tick. Export
diagnostics before resetting. Zoom, focus and the export path can resize
the view. Terrain, material overlays and body sprites use the same layout
and retain the last published snapshot. Reset selected scenario starts
a fresh session. A current native contact refusal can explain a generic
completion failure, including an impulse that would add energy after
rounding. This display change cannot resume a failed interval.

Windows 11, 17 December 2026. Evaluator 17152663401 from 50128318130,
application 535530b529e6b2c82154cf80df6bb834d7f84c84 plus the local
Workshop script delta. Godot 4.7 stable, Rapier2D 0.35.2, TITAN RTX,
ANGLE D3D11, 1440 × 900 window. The original view separated terrain
from body sprites after exporting a held interval. With the fix, the
short Tower route held at tick 85 and remained aligned through export
and 2× focus. The headless regression also checks 4×, whole World,
failure retention and reset. Run
`godot --headless --path godot --script res://tests/test_object_shard_held_frame.gd`
in an isolated profile because the test writes diagnostics. Add
`-- --pulse` to replay the longer failure with one worker, four segments,
Jam and sleep off. Remove shelves at ticks 319 and 713, recut body 6 at
713 and push it right at speed 60 at tick 2144. The original interactive
run and local replay both held at 2148 with `native_contact_quantized_energy`.
The replay now reports the reason and also accepts 2,200 as the final
tick if the route completes. No runtime publication claim.

**Opt-in Jam response (M5-TOWER-CONTINUATION-006, Draft/HOLD).** The tick83–85 holds
at every segment count (1/2/4/8/16) are traced in
[M5-TOWER-CONTINUATION-006](m5-tower-continuation-006.md):
- **4/8/16 segments:** a packed dead end. A falling compact body wedges RedBrick debris
  against full body2, so no admissible chain direction exists.
- **2 segments:** a grazing sweep that exhausts conservative advancement.
- **1 segment:** a grain embedded 0.19 px in body2's starting pose.

The workshop's **Jam response** setting offers three modes:
- **Off** (default) is this reference and keeps every refusal above, bit-identically.
- **Arrest** stops a jammed body at its exact previous accepted pose, with a finite inelastic,
  frictional impulse, then replans under unchanged rules.
- **Bounce** adds restitution 0.35.

After admission review, arrest requires proven support and never leaves an induced rigid
overlap. For this route try **Mechanical segments** 2 and **Bounce** before starting,
or 8 for either mode. Both modes complete 360 intervals at 8 and 16 segments. At 2 segments
Arrest completes on Linux but holds at tick 108 on Windows. At 4 segments the opt-in modes now continue past the historical tick 89
energy refusal in the Linux 150-interval comparison. At 1 segment the
reservation refusal at tick 83 remains.

**Recut Workshop.** Choose Cut selected, then Release compact. Resume and pause
while the released beam is falling, contacting the floor, or fully resting.
Inspect its middle one-cell neck and choose Cut compact cell. Resume, pause,
and cut a remaining neck again. The material populations are39→19+19→19+9+9,
plus the retained39-cell full body. The scene deliberately uses gravity24 for
precise manual cutting; no source is frozen. The third attempted split needs two
free slots and is still refused when three of the default four slots are active.

Children now keep their source's exact transform and local occupied coordinates.
Native custody verifies that each new mask is a subset of the old one before the
source disappears. The blanket no-contact/two-cell-halo refusal is replaced by
fresh verification of every full/compact resource and actual World terrain.
Reported foreign contact partners and saturated contact reports remain refused.
Rapier can clear sleeping contact lists, so an empty report is not treated as
proof of separation: the bounded surviving full/compact cohort is explicitly
woken at completion, with an exact zero-time native acknowledgement. No pose,
velocity, material or physical timestep is added by that wake.

The authored route is qualified from three actual frontiers: moving at tick31,
terrain contact at tick301, and sleeping at tick901. Each completes two cuts and
240 further intervals. A separate actual compact-on-full-support route records
contact, waits until both bodies sleep, executes two recuts, checks unchanged
support poses/velocities and real wake, then continues480 intervals. This remains
a bounded experimental domain, not an unrestricted representation-equivalence
claim.

## Repeatable execution and evidence

`godot/tests/test_owner_playthrough_m5.gd` drives the actual authored workshop
controls and selected Rapier backend. Select `--case=footing`, `acid`, `tower` or
`recut`. Without `--require-corrected` it is an observation replay, not a passing
qualification assertion. The explicit corrected gate covers footing, acid and
recut; Tower with that flag still fails honestly with Jam response Off (default). Recut accepts
`--recut-delay=30`, `300` or `900` to select those moving/contacting/sleeping
frontiers. Its visible cut handler advances at most one custody stage per
process frame, while native and mechanical clocks stay unchanged.

Set `CYBERSAND_M5_OWNER_EVIDENCE` to an output directory and `CYBERSAND_M5_SOURCE`
to the evaluated source identity. The JSON includes runtime and replay hashes,
recorded inputs, complete case observations, actual ticks and physics steps,
material census, native Acid charge, elapsed progression time, and terminal
failure evidence. Graphical execution additionally saves actual viewport PNGs;
Acid captures the first second at several closely spaced physical frontiers.
The progression timer excludes screenshot/presentation waits.

The footing gate requires actual sleeping loads before withdrawal, immediate
actual wake, exact60-cell Wall removal, unchanged1272-cell masonry inventory,
all three loaded storeys descending more than eight cells, and less than0.1-cell
vertical drift in the comparison pier. The Acid gate requires real gravity,
settled supported sources, three continuing fallen arms, native structural loss
in all three materials, and the exact24-strength-per-dissolution Acid debit.
The recut gate requires two completed actual source retirements, exact child
coordinate frames, acknowledged survivor wakes, the76-cell final census and the
complete continuing trajectory. `test_owner_playthrough_m5_recut_support.gd`
additionally exercises actual contact with a sleeping coherent support using the
ordinary sixteen-body roster.

The independent native coordinator regression preserves ordinary projected edit
protection and checks witnessed support withdrawal, complete preflight refusal,
replay identity, stale witnesses, material accounting and no manufactured tick.
The existing complete authored-gallery regression continues to exercise all
representative scene recipes and native reaction accounting.
The original17-case compact-recut witness and independent reducer retain
identity, capacity, cancellation, interrupted ownership, explicit disposal and
generation-reuse checks. The terrain negative control now omits actual terrain
proof; a nearby verified World cell is no longer a reason to prohibit monotone
geometry removal.

Local development uses pinned Godot4.7 and the foundation's exact Rapier runtime.
A locally rebuilt extension with a differing compiler is development evidence;
it does not substitute for the pinned Linux/Windows build and portable evaluator
qualification recorded by the parent delivery manifest.

## 2026-12-16 loaded support candidate

Local delta over ffb01837 in codex/m5-loaded-support. Linux x86_64 WSL,
Godot 4.7 stable headless, Rapier2D 0.35.2, two mechanical segments, Bounce.
The extension built with g++ 13.3.0 and tools/build_native_extension.sh
had SHA-256 6807978dee73da529cc80c08cb3a552a92c13b632ec594f7de493739f17025f7.
Run Godot with --headless --path godot --script res://tests/test_object_shard_m5_loaded_support.gd
(150 s limit). Loaded support, native authoring and compact recut passed.
An expanded 450 s probe tested each of 16 released modules against four
shelves in separate sessions. After 240 intervals, withdraw one shelf and
advance 120 intervals. All 64 reached the endpoint. Local vertical motion
was about three cells, and all 48 distant controls moved less than 0.01 cell
vertically. These are displacement measurements, not general stability bounds.
Earlier controls refused all four loaded edits under ordinary two-cell
clearance. Testing against the combined compact raster still refused direct
support until external occupancy and compact cell centres were checked separately.
Windows, graphical assessment and hosted qualification remain outstanding.

## M5 Tower impulse continuation

On a held interval, inspect the last valid frame and the named refusal. Zoom and refocus reuse that frame. The stopped controls cannot advance the held World. Restart the scenario for another attempt.

## Compact capacity in the experimental workshop

Open **Representation policies and compact retirement**. Choose **4 slots on reset**, **8 slots on reset** or **16 slots on reset**. Finish or export the current scene before **Reset selected scenario**, which replaces it. The status line and retirement picker show the current capacity. The choice applies to the next workshop World and does not resize a live roster. Four remains the default. More moving bodies can increase contact and presentation time.

A full-body release needs a free slot. A compact recut reserves two free slots before the parent retires, gaining one live body on success. With 16 slots, seven independent released beams can each split once into 14 live children. Starting with eight beams, the eighth split would need two free slots when only one remains. The refusal preserves the parent. Workshop replay checks the final owner receipt after the queue drains.

Native attachment accepts only 4, 8 or 16 compact slots and enforces that limit in both release and split allocation. Each slot still holds at most 64 atoms and 16 rectangles. The full-body limit remains 16. Physical resources remain subordinate to native inventory. Fixed backing storage allows 16 slots even when fewer are exposed. The status reports configured capacity. The four-request batch limit is independent.

### 17 December 2026 experimental validation

Source dba25a7be5d24cfc9303345d269adcf54de0de8c, local Linux Godot 4.7 headless with Rapier2D 0.35.2 and extension SHA-256 ae467e83727b13c4ff006faf1fd4d23bf08f81146a81d931f66e68f3380a0702. Run res://tests/test_object_shard_compact_capacity.gd with --four, --eight or --sixteen, each with and without --saturate. Six runs with four workers, four segments, Jam and sleep off passed within 90 seconds each. At each capacity the test checked moving cuts, unique physical resources, material custody and 360 further intervals. The saturated controls also compared the roster before and after refusal. No large-pile performance or owner acceptance claim.

The first native build exposed unconfigured slots and failed ten coordinator checks. Restricting public readback to configured slots restored the original controls. GCC C++20 -O2 test_object_shard_coordinator.cpp passed 563,803 checks including capacity validation under 300 seconds. The current material boundary probe passed 25,350 checks.

## Selecting a recut child

The green compact selection follows the exposed edges of occupied cells. The white square marks the selected cell. The optional representation overlay can still display the inherited frame. Edge calculation happens on inspection and reuses the local contour under subsequent movement. Reselect the material after motion before requesting another cut.

Windows 11, Godot 4.7, TITAN RTX ANGLE D3D11, 1440×900, 17 December 2026. On the unmodified 17164214061 evaluator, Recut Workshop at 4× with one worker and four segments accepted the moving cuts at 20 and 42. With three of four slots occupied the next cut refused. The outline enclosed empty frame area and a neighbour. After resuming, the fragments settled and diagnostics exported at 531. A separate copy with only the contour edit from b1320fdbea (script SHA-256 369fb6fa60a024e4ac9cbea8180e2c0a63cc7f6dfed787ed9e1e9482c399a81c) showed the selected child alone at 45 after equivalent cuts at 22 and 45. Both used Jam and sleep off. These were live interventions at different ticks. The local combined Linux replay also checked 24 exposed edges on a 19-cell child at all three capacities.

## Rubble Press and fresh motion

In Destruction Workshop choose **Rubble Press**. The scene starts paused. Select the left feeder, use **Cut selected**, then **Release native**. Repeat on the right before resuming. Each releases 49 RedBrick cells into the shaft. Leave the centre plate intact. Let the load settle, pause, choose **Press catches** and use **Remove marked supports**. Resume and watch the plate land. Pause and repeat with **Discharge floor**.

- The native grains become World masonry once deposited. Opening the floor alone can leave a solid bridge.
- To release that bridge, choose **Arrest** or **Bounce** under **Jam response**. With the floor gone, choose **Wake RedBrick** and drag across the settled bricks. Resume. This grants fresh motion to eligible World RedBrick within a rectangle up to 256 cells in area. It skips other materials and body-owned cells. An already claimed or ineligible selected brick can refuse the batch. A successful wake advances no time and cannot guarantee future collision resolution. Use **Reset selected scenario** if the simulation holds.
- On a fresh reset compare **Release compact** on both feeders. The two blocks remain mobile under the plate. Alternatively remove both supports before the native grains settle. Try releasing just one side to tilt the plate.

The press uses the existing owner, shared gravity 60 and a 512 × 256 World. The tool uses the existing native wake validation and gives no persistent exemption from deposition. It can also mobilise ordinary eligible World bricks in other scenes. The 256-cell bound includes empty space.

### 17 December 2026 local controls

Source 1b672eedfd5ded8153732bd68f05bf1a01798ab4. Linux Godot 4.7 headless, Rapier2D 0.35.2, native extension SHA-256 ae467e83727b13c4ff006faf1fd4d23bf08f81146a81d931f66e68f3380a0702. Four workers, four segments, sleep disabled, 60 seconds per process. Run `--headless --path godot --script res://tests/test_object_shard_m5_rubble_press.gd` with the following arguments after `--`. Y is the plate transform origin in cells.

| Arguments | Jam response | Final tick | Final Y |
| --- | --- | --- | --- |
| none | Off | 601 | 150 |
| --compact | Off | 601 | 208 |
| --early | Off | 243 | 208 |
| --early --compact | Off | 243 | 208 |
| --wake | Arrest | 601 | 208 |
| --wake --bounce | Bounce | 601 | 208 |

All six completed. The wake controls rejected an oversized and an empty selection, admitted 98 cells without changing World hash or time and rejected a duplicate. The 196 deposit events count the same 98 bricks twice. Prior direct owner probes with Jam Off held at tick 446 after the paired wake and 361 on a one-sided load with initial penetration. A scratch experiment retaining every parked claim held at 275 and is excluded. The original Wood plate was incompatible with the dry compact domain. The final plate is RedBrick.

### Extended Tower control

Use `--headless --path godot --script res://tests/probe_object_shard_tower_endurance.gd -- '{"jam":1}'` with integer 0 for Off, 1 for Arrest, 2 for Bounce. The probe uses actual workshop operations with fixed simulation intervals. It releases a compact and native debris, removes two shelves, cuts a further module and applies an impulse every 600 intervals from tick 2144.

Local Linux engine and extension as above at efc0783666960f4564fc5bd4a1c8d15177847da8. Four workers, four segments, sleep off, 2200 seconds per process. Off held at 2341 on incompatible contact after one impulse. Arrest and Bounce reached tick 72001 after 117 impulses each. Physical state hashes at 72000 were `96c13a4d4da12680` and `7120c4f237f22c37` respectively. Headless elapsed times of 735 and 732 seconds include differing host loads. Twenty minutes of simulated activity establishes continuation on this sequence only. Render pacing and owner acceptance remain separate.

### Windows and held-frame checks

Windows 11, TITAN RTX, ANGLE D3D11 Compatibility, Godot 4.7 and Rapier2D 0.35.2, 17 December 2026. A separate copy of evaluator 17166734013 with Workshop and gallery scripts at 1b672eedfd5ded8153732bd68f05bf1a01798ab4 used extension SHA-256 19600366cadee978809a68894b427d40e81a8b30e493c609b8e717b9b965610a. At 1440 × 900, one worker and four segments with Arrest and no sleep, both feeder cuts released 98 grains total. The plate stayed on the deposited bridge after removal of the 28 catch cells and 48 floor cells. One drag at tick 620 admitted all 98 cells. The plate and both loads fell to the base. At export on tick 908 the display showed 196 deposit events and no active native grains. Coherent and native gravity were both reported as 60 in the launch configuration under the diagnostic fixed-60 contract.

Source 244c6627e1f60256c8c67a74dd3403ea4b004b21 labels the counter **Deposit events**. A Jam response change while held is staged for reset. This leaves the failed interval available for export. Refused live changes restore the previous selection. All six press controls and the short held-frame test passed on Linux and Windows headless with the respective extensions above. The latter test also verifies staging at the 85 hold, reset and return to Off. The Windows copy passed moving recuts at eight slots and saturated refusal at sixteen. These focused tests do not establish general freedom from holds or a complete portable delivery of the changes.

## Visible motion in Destruction Workshop

**View Hz** beside **Focus selection** changes the target for scene updates during play. The experimental default is 30. Try 60 for fast cuts and rolling fragments, 20 to reduce presentation work, or 10 for the original timing. Paused automatic updates retain the 10 Hz limit because an edit can change material without advancing time. Explicit inspection, single steps and immediate redraws remain available. The setting survives a scene reset in this workshop session. The export field `presentation_view.motion_target_hz` records the target. The solver still requests fixed 60 Hz intervals. Either rate can fall behind under load.

### 17 December 2026 motion checks

Source a4915537affb9f184fe9fab78e8598ac283bc5e3. Run Godot 4.7 with `--headless --path godot --script res://tests/probe_object_shard_motion_cadence.gd -- 30`, substituting 10, 20, 30 and 60. Use a fresh process per rate. Fragmentation Tower, four workers and four segments, Arrest, sleep off, release modules 1 and 3 compact and 2 and 4 native. Linux Rapier2D 0.35.2 with the extension above, 90-second timeout. At 600 fixed 1/60 s callbacks the workshop published 85, 200, 300 and 600 distinct advancing ticks respectively. All ten sampled World hashes matched across rates. After pause each showed tick 601 with no further simulation. This is a bounded World check and does not compare every Rapier payload.

For graphical observation omit `--headless` and append `--live` after the rate. Local Windows 11 TITAN RTX, 1440 × 900 ANGLE D3D11, extension 19600366cadee978809a68894b427d40e81a8b30e493c609b8e717b9b965610a in a separate copy of 17166734013 with updated scripts. The exploratory probe used the same motion code before packaging the command-line checks. Runs at 10, 30, 60, 20, 60, 30 and 10 observed 86, 277, 532, 190, 530, 278 and 86 distinct published ticks over 600 or 601 intervals in 9.64–9.82 s each. The paired median gaps were 115–116, 33–34 and 16–17 ms at 10, 30 and 60. A concurrent headless sweep was active. The observation counts changed scene states at process callbacks, without measuring display scanout or guaranteeing sustained FPS.

In the graphical Recut Workshop at 4×, one worker, four segments and Jam and sleep off, **16 slots on reset** and **View Hz 60** persisted through reset. An initial column cut and compact release followed by three compact cuts at tick 31 left four active nine-cell children. Export at 355 recorded 75 RedBrick cells including the 39-cell source remainder. The four-slot control previously refused the third compact cut because it requires two free slots before retiring the parent.

## ObjectShard World colour publication

The experimental mechanical workshop takes the fresh material IDs from the same native snapshot as the displayed World. Wood also reads current burn state to select its colour. Shard transparency and burn colours use the same colour function. The output arrays are private until publication and no World pointer survives the call. No previous-frame cache is used. If another material gains state-dependent laboratory colours, update both the state read and the colour test. This change is confined to the ObjectShard adapter.

### 17 December 2026 comparison

Baseline 887209e23763eaebf07825c9fc4a95027246d81e and candidate 2aeec29e6aa0f82bbf49f327ee628320d3ebac84. Linux Godot 4.7 headless with Rapier2D 0.35.2, four workers, 512 × 256, extension SHA-256 ae467e83727b13c4ff006faf1fd4d23bf08f81146a81d931f66e68f3380a0702 and 32d1fc9a7305bbec42a756ab724e6b00ddb1bead45fc58738d373c8d0ca5e392. The material compatibility test passed 148 checks per build including ignition, extinguishing and retained pixel buffers. Use `--headless --path godot --script res://tests/probe_object_shard_world_colour.gd` with the same probe on both builds. The recorded probe preceded the explicit exit on hold. No hold occurred.

Order ABBA BAAB with A as baseline, 90-second timeout per fresh process. Each scene stepped 48 intervals with three explicit presentations per interval, discarding 16 warmup presentations. All runs agreed on the combined material and RGBA digest and final World hash per scene. Values below are medians across four runs per build of the 128-sample per-run statistics, in microseconds.

| Scene | Median before | Median after | p95 before | p95 after |
| --- | ---: | ---: | ---: | ---: |
| Fragmentation Tower | 2758.5 | 1376 | 3875.5 | 1856.5 |
| Flooded Foundations | 2504 | 1107.5 | 3474.5 | 1456.5 |
| Timber Workshop | 3126.5 | 1760 | 4382 | 2307 |
| Acid Undercut | 2325 | 933.5 | 3325.5 | 1456.5 |
| Rubble Press | 2282 | 891.5 | 3414 | 1493 |

The measured operation is the workshop presentation call. It excludes digest work and GPU scanout. A separate Windows Tower sweep ran concurrently. No solver speedup is claimed.

## Dense relocation grid

Experimental native M5. The coordinator tracks planned movement by sorted
claim index in a 4,096-bit local map. The lane validates authenticated source
slots with a reusable bit set and sorts only destination keys, preserving
delivery order. It checks wide coordinates before narrowing. Scratch costs
16,896 bytes for 4,096 slots in the lane. Rejected batches leave ownership
unchanged. No new control, save field or change to contact laws.

On 2026-12-17 the Linux WSL x86-64 comparison of a491a6951 and the native
delta in f67a01b20 used one pinned CPU, 24 alternating pairs, 120 seconds
maximum per process and a dry 128 by 96 region. Build the probe below
against each checkout using the same probe file. Repeat the eight-run sequence ABBA BAAB
six times (48 executions overall).

```sh
g++ -std=c++20 -pthread -DNDEBUG -O3 -Inative/include \
  tools/objectshard_m5/native_debris/contact_grid_bench.cpp \
  native/src/{world,object_shard,material_rules,scheduler_geometry,settled_world_discovery,object_shard_coordinator}.cpp -o grid
timeout 120 taskset -c 5 ./grid > grid.log
grep -Ev '^(CHAIN|LANE)' grid.log | sha256sum
```

Sum CHAIN and LANE microseconds per grid per run before taking medians.
At 64 by 64 grains this fell from 20,520.5 to 4,902 microseconds,
including lane handoff from 12,334 to 307.5. Small cases varied in either
direction. The ordered recorded move and reaction fields matched across
all runs (SHA-256 d721ba7c54b21cca4e629c3cf9dbfd8f68bd5c27f63bfec9f6f475230789bc29).
This isolates planning and handoff. Full frame costs, complete callback
equivalence and general collision-chain scaling remain separate questions.
The coordinator suite also checks failed batches followed by valid retries.
