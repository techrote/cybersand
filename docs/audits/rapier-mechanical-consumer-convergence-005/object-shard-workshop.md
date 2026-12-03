# Destructible Matter Workshop

Open `res://object_shard_workshop.tscn`, or use the Destructible Matter entry in
the cumulative Physics Workshop. This is the explicit production-owner consumer;
ordinary Workbench Structures remains disabled by default.

## Controls

| Control | Behaviour |
| --- | --- |
| Falling timber | Native Wood bodies fall onto native terrain and contact each other. |
| Spawn population | Select 0, 1, 2, 4, 6, 8 or 12 initial bodies, then choose **New world**. Later fragments change the live count. Chemistry presets have fixed specimens. |
| Native workers | Select 1, 2, 4 or 6 native workers, then choose **New world**. This does not change the mechanical worker pool. |
| Segments | Select 1, 2, 4, 8 or 16 solver segments per native interval. A complete interval remains 1/60 second. |
| Pause / Space | Pause or resume completed native intervals. |
| Single interval / period | Advance exactly one native interval through the authoritative mechanical owner. |
| Click a body | Select a live body. Its material image, mass, centre of mass, inertia, velocity and geometry revisions appear beside the world. |
| Split selected | Remove a witnessed vertical column, install the resulting geometry, and admit supported separated fragments. |
| Upward pulse | Deliver an upward impulse through the owner; sleeping material wakes. |
| Return material to terrain | Request supported native reabsorption. The body must be slow and grid-aligned, with empty resident destinations. Refusal leaves its material intact. |
| Acid / fragmentation | A zero-gravity contact chamber isolates actual native Acid reactions. Repeated doses can consume separated Wood fragments. |
| Lava / ignition | A zero-gravity contact chamber demonstrates supported external native Lava ignition of detached Wood. |
| New world | Retire the old mechanical/native generation and construct a fresh one using the selected preset, population and native workers. |
| Timing diagnostics | Optional interval, inclusive native occupancy, and last solver-segment timings. These costs are not graphical FPS. |
| F2 / Launcher | Return through ordinary application navigation and retire the old generation. |

The chemistry chambers use existing material laws. Their boundary-rooted native
walls contain reagents without becoming a competing free material body. No
synthetic corrosion or ignition acknowledgements are used. The material ledger
can briefly retain a draining record after its last collider retires; selection
and controls follow actual active body membership, while material accounting
continues to include every owner.

## Executable application qualification

Run `godot --headless --path godot --script res://tests/test_object_shard_workshop.gd`.
The script loads the ordinary scene and uses its normal controls. It constructs
12 bodies, advances gravity and contact for 180 native intervals, splits a body
into a thirteenth continuing fragment, wakes material with an impulse, replaces
the World, performs five actual Acid reactions through complete fragment
retirement, replaces the World again, observes external Lava ignition, then
runs an empty population with six native workers and sixteen segments. It
returns through the ordinary launcher and independently checks that the old
scene, native World and all mechanical leases have gone before naturally
quitting. The terminal record is `OBJECT_SHARD_WORKSHOP_SMOKE`.

The local selected-engine run completed 278 scripted intervals, five World
constructions and every smoke assertion without a failure. It used the
source-matched diagnostic GCC 14 native library described in `native-adoption.md`;
the new pinned hosted runtime and graphical Windows replay remain independent
delivery gates. Headless execution does not establish visual layout acceptance
or physical owner-machine acceptance.

An intermediate application smoke retained an empty, draining material record
as the selected mechanical body. A subsequent reagent action then targeted a
nonstructural location. The corrected UI requires an actual native `has_body`
record and a structural cell before placing a reagent, and follows the
continuing fragment when the selected body retires. The complete five-reaction
smoke preserves this regression; no reaction threshold was relaxed.

The separate `test_object_shard_owned_chemistry.gd` also retains its three original
controls and adds one continuous gravity-and-chemistry sequence in the same native
World and mechanical generation. Five Wood cells fall onto native terrain and
sleep. Actual Acid severs the middle cell into two continuing two-cell fragments;
the temporary reagent-holder Walls are removed while the original floor remains.
Both fragments settle, wake under finite owner-delivered impulses, move, refuse
moving reabsorption, and settle again. Another actual Acid dose uses the fresh
fragment pose, updates geometry and mass properties, and leaves one-cell and
two-cell bodies. Both settle and return all three surviving cells to native
terrain. Exact accounting retains two chemically destroyed Wood cells and zero
author-erased Wood cells. Native ticks and the four solver segments per interval
are checked separately at every checkpoint, alongside cell-derived COM/inertia.

The development replay with the final pinned native library passed all four
cases and 2,072 checks, ending naturally with no engine errors. Its full sequence
consumed 731 native intervals and 2,924 solver segments after the initial native
terrain tick, finishing at native tick 732. These local results require the cumulative Windows replay; the
interactive chemistry chambers remain clearly labelled zero-gravity specimens.
