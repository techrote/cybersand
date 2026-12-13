---
title: M5 owner playthrough refinements
status: Experimental
document-kind: guide
scope: Issue983 practical ObjectShard correction; owner physical evaluation remains outstanding
canonical-for: [owner-playthrough-m5]
last-reviewed: 2026-12-13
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
painting retains its existing physical-custody fence. Removal with active compact
fragments remains explicitly refused pending qualification of that contact cohort.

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
physics step331, against a compact body at native cell183,166. **Tower gameplay
remains unresolved.** Energy and ownership safeguards still refuse the interval.
Both first failing receipts are retained; Export diagnostics now reports actual
partial mechanical/native consumed time instead of defaulting absent top-level
fields to zero.

**Recut Workshop.** Choose Cut selected, then Release compact. Resume and pause
while the released beam is falling, contacting the floor, or fully resting.
Inspect its middle one-cell neck and choose Cut compact cell. Resume, pause,
and cut a remaining neck again. The material populations are39→19+19→19+9+9,
plus the retained39-cell full body. The scene deliberately uses gravity24 for
precise manual cutting; no source is frozen. The third attempted split needs two
free slots and is still refused when three of the existing four slots are active.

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
recut; Tower with that flag still fails honestly. Recut accepts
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
