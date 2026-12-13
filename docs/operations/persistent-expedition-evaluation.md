---
title: Persistent expedition navigation and evaluation
status: Current
document-kind: runbook
scope: Optional GEN006 seven-area expedition controls, connected routes, repeatable material interventions, profile separation and restart
canonical-for: [persistent-expedition-owner-evaluation]
last-reviewed: 2026-12-13
related-documents: [persistent-area-ramcache-evaluation.md, persistent-areas-evaluation.md, ../systems/persistent-area-residency.md, ../systems/persistent-authored-areas.md]
---

# Persistent expedition navigation and evaluation

The optional seven-area expedition recovers the authored environments and
predictive residency increment from [#942](https://github.com/techrote/cybersand/pull/942)
onto the admitted #976 foundation. This is an **Experimental / Draft / HOLD**
feature increment. Current-source qualification and owner admission are recorded
in the [portfolio register](https://github.com/techrote/cybersand/issues/997);
historical donor passes do not qualify this recovered application.

The [existing three-area RAMCACHE route](persistent-area-ramcache-evaluation.md)
remains the legacy default. The expedition keeps the same 512 × 512 area extent,
native material simulation and completed-game-time rules. The traveller is the
editor/camera: travel selects another retained area, with an explicit transition.
This is not continuous actor movement between a single stitched canvas.

## Enter, travel and find the field notes

Open the normal CyberSand launcher and choose **Persistent expedition**. A
new expedition starts in A · Industrial fire. Returning to an existing profile
restores its saved active area. The separate **Persistent areas** entry opens
the accepted three-area experience. No script or developer command is needed.

Use the named area buttons above the canvas to travel. **Route / field notes**
shows the connected route, all destinations, practical interventions and the
supported domain. Each destination tooltip also names its neighbours. Hovering
or moving the camera can hint where to prepare; neither changes the active area.
Only an explicit travel selection activates a destination.

For the first tour, follow **A → B → C → D → E → F → G → A**. Travel back along
the reverse circuit to inspect changes. **A ↔ C** and **B ↔ F** are shortcuts.
The authored links guide prediction; all named destination buttons remain
available for explicit editor travel.

| Area | Connected neighbours | Landmark and repeatable intervention |
| --- | --- | --- |
| **A · Industrial fire** | B Waterworks, C Foundry gallery, G Chemical laboratory | Metal process bays and chimneys surround burning timber and Oil. Pause, cut a recognisable section of timber near **(120, 384)**, then revisit its retained state. |
| **B · Waterworks** | A Industrial fire, C Foundry gallery, F Coastal settlement | Terraces feed a lower reservoir. Erase the wooden gate near **(270, 432)** between its metal trims; let native Water redistribute and revisit the opening. |
| **C · Foundry gallery** | A Industrial fire, B Waterworks, D Mountain quarry | Twin stepped arches flank a glass tower and Sand chute. Cut or repair the left wooden upright near **(58, 390)**, and compare its state on return. |
| **D · Mountain quarry** | C Foundry gallery, E Forest valley | Layered Stone benches and a suspended Sand hopper. Cut the hopper's wooden floor near **(260, 212)** to release Sand, or excavate a distinctive notch in a bench. |
| **E · Forest valley** | D Mountain quarry, F Coastal settlement | Terraced seed beds, native Plant material, a creek and a timber bridge. Cut or repair the bridge near **(240, 340)**; optionally add a little Water to a seed bed and compare the actual native outcome later. |
| **F · Coastal settlement** | B Waterworks, E Forest valley, G Chemical laboratory | A dock, houses and a lighthouse face the sea basin. Open the wooden flood barrier near **(248, 388)** and return to inspect the water distribution. |
| **G · Chemical laboratory** | A Industrial fire, F Coastal settlement | Glass-lined bays contain Acid, Salt/Water and Ice/Lava. Erase the wooden Salt shelf near **(248, 350)** or the glass Ice shelf near **(400, 364)** to bring existing native materials into contact. |

Coordinates are canvas cells in the authored starts, not screen pixels. Pause
before a precise edit. To open a gate, drag the eraser through its full wooden
thickness; a small mark in its centre can leave a blocking strip on either side.
The notes describe available materials and geometry;
they do not promise a particular ecological, chemical or structural outcome.
For example, removing a timber support does not imply a separately implemented
rigid-body collapse. Observe the actual native simulation.

## A short persistence walkthrough

1. Pause A with the ordinary **Play / Pause [P]** control. Erase the timber
   section in the table, then paint a small Hard wall marker somewhere clear.
   Resume briefly to observe the running fire. Pause again before measuring.
2. Travel to B and open its lower gate. Resume to observe Water, pause, then
   continue through C, D, E, F and G. Make one recognisable edit in each area.
3. Return G → A, then A → C → B → F → E → D → C → B → A. Compare the edited
   locations. Edits and native continuation should remain; an area must not
   reset to its original recipe when revisited.
4. Press **Save all areas** and wait for the successful durable status. Use
   **Save & Menu**, then close the application normally.
5. Start a new application process, enter **Persistent expedition** again and
   revisit all seven areas. Check the openings, markers and resumed material
   state. Shutdown time itself adds no simulated time.
6. Return to the launcher and enter **Persistent areas**. Its A/B/C profile has
   separate saved state: expedition edits must not appear there. Exit safely,
   return to the expedition and verify its own changes are still present.

**Save start** retains its ordinary authored-start meaning. Use **Save all
areas** for the persistent native profile. Undo history is visit-scoped; the
retained native edits, including explicit Empty cells, are separate from Undo.
Use the material palette to repair an erased beam or close an opening if needed.

## Preparation, responsiveness and memory

The initial session settings remain **512 MiB cache admission budget, strict
durability, background saving enabled and automatic preparation disabled**.
Open **RAM cache…**, enable **Prepare likely destinations before travel**, then
press **Apply cache settings** to exercise prediction. This does not enlarge
the cache. To make a strong deliberate preparation request, choose a neighbouring
destination in that dialog and press **Prepare destination**. The current area
and non-neighbours are disabled in the preparation list; the main travel buttons
still allow all seven destinations. Explicit travel has precedence
over speculative preparation.

For a useful comparison, keep the same cache budget and durability settings:
save, evict inactive areas safely, travel once without preparation, then repeat
after preparing the same destination. Account for its time debt and record
whether the result was HOT, WARM or COLD. A HOT area can still owe native ticks;
HOT alone does not mean ready or durably saved. A controlled comparison needs
the same saved frontier and workload, not just two different first visits.

Try brief reversals such as **A → B → A → G → A**, and change the hovered
destination before travelling. Obsolete private preparation should cancel or
yield safely; it must not replace the active World. **RAM cache…** exposes the
prediction reason, skipped destinations, reservations and durability status.
Use **Export diagnostics** to retain the copied observations. Cache accounting
and reservations are distinct from measured process RSS/working set.

If the budget cannot admit a speculative destination, leave the current area
running and read the refusal. Increasing cache size is an optional trade-off,
not evidence that the prediction policy itself is faster. The system never
needs an unbounded cache to visit the circuit.

## Completed time, safe exit and recovery

**Game**, **Area** and **Debt** show completed native game time, the selected
area's accounted time and the difference. Inactive preparation pays legitimate
debt; it cannot invent elapsed time. **Simulate Ahead** first pays existing debt
and then requests future native work. **Cancel safely** retains the completed
prefix and reports what remains. These are bounded requests and may finish
partially; a single native tick can still take time.

Strict durability is the default. The optional **Allow travel before disk
saving finishes** setting permits newer state to remain authoritative only in
RAM until publication succeeds. A forced process termination can lose that
unacknowledged work. Save all and wait for acknowledgement before intentionally
closing or moving the evaluator.

If preparation or storage refuses, retain the profile and read the visible
message. **Retry safely** reconciles the retained operation or saved profile.
**Recover previous save**, when offered, is an explicit rollback to a validated
older durable generation. An edited area must not silently regenerate from its
seed. A quarantined failed native World uses the existing **Save recoverable
areas** and disclosed recovery-close route; that operation does not claim to
save the failed World's newer state.

Keep failed profiles, screenshots, the exact action sequence and exported
diagnostics for investigation. Do not overwrite a refused profile with a fresh
start to conceal the failure. Close the application before making a filesystem
backup.

## Profile locations and supported scope

The ordinary source application uses separate directories:

| Route | Profile directory under Godot `user://` |
| --- | --- |
| Legacy three areas | `persistent-areas/three-areas-v1` |
| Seven-area expedition | `persistent-areas/seven-area-expedition-v1` |

**Route / field notes** shows the actual absolute profile path and session ID.
A portable evaluator can select an isolated package-local directory; its
launcher/manifest defines that location. Keep a profile with its matching
native runtime. Runtime-incompatible state refuses instead of being migrated
silently. An explicit `--persistent-profile` override is for controlled tests;
do not point both routes at the same directory.

For repeatable source-checkout evaluation, the equivalent optional command is:

```text
godot --path godot -- --persistent-expedition --persistent-start-paused
```

Use the repository-pinned engine and matched native libraries. The ordinary
launcher remains the owner route.

The admitted continuation domain is actor-free **512 × 512 Current/FreeMass**.
WaveFlow, PressureFlow, inertial/ballistic domains, actor transfer, cross-area
cell flux, live host equipment and arbitrary profile migration remain outside
this feature. Their existing controls and behaviour remain available in the
ordinary Workbench. The seven environments use existing CyberSand materials;
they add no separate expedition simulator, native solver or STRATA dependency.

The source contracts live in
[`persistent_area_fixtures.gd`](../../godot/scripts/persistent_area_fixtures.gd),
[`persistent_area_connectivity.gd`](../../godot/scripts/persistent_area_connectivity.gd),
[`persistent_areas_panel.gd`](../../godot/scripts/persistent_areas_panel.gd) and
the [residency subsystem](../systems/persistent-area-residency.md). Current-source
screenshots, repeated-travel timings, storage/reopen checks and remaining
endurance obligations belong to the scoped qualification evidence, separately
from the historical #942 records.
