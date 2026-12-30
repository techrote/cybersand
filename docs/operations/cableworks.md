---
title: Cableworks · rope, physical salvage and district starts
document-kind: guide
status: Current
scope: Desktop Workbench candidate for issue 1086, Windows Vulkan play and authoring, 30 December 2026
canonical-for: [cableworks-salvage, cableworks-districts, cableworks-controls]
last-reviewed: 2026-12-30
related-documents: [breakable-worlds.md, ../systems/physical-actor-rigs.md, ../architecture/objectshard-under-collapse.md, ../reference/interfaces-and-message-contracts.md, ../reference/configuration-reference.md]
---

# Cableworks

**Current on the [draft branch](https://github.com/techrote/cybersand/pull/1089).**
Open **Maps** and pick a district and starting ride, or use the Windows
launchers below. These are editable Workbench starts. The player decides
where to go, which supports to risk and how to get back. The owner retains
final route design.

## How do I swing and recover?

Wait for **Breakable · live** and press **P** to play. Aim with the mouse.
Look for a white ring and a **Catch** reading. **Catch 60/112** means
the sampled point is 60 cells from the pilot and reach is 112. With a
clear miss, three short dashes lead toward a coral end bar and the strip
says **No hit**. A blocked shot stops at the obstacle. A chevron puts an offscreen
candidate on the edge of the view. With **Catch assist**, a segmented
violet ring marks a nearby alternative when the direct shot is clear
but misses. Hold **Space** to cast and let go
to release. Click **Latch off** to switch to **Latch on**, then tap Space.
**Latched** confirms that the rope stayed attached after key-up.
**C** or **Shift** lets go. The pilot strip follows your current bindings.
Hold **X** to reel in or **Z** to pay out. Aim near the end of a rail to
turn a corner. A blue line is slack, an amber line is loaded, a second
ring marks a live hook and a red cross marks a failed action. The pilot
strip distinguishes a miss, break, empty reserve, limit and release.
Short synthesized clicks accompany these events. A dashed blue line
has spare payout. Diamonds mark corners. **Follow** looks ahead on a
fall, toward a load or partway to a drone. At speed it settles sooner
and gives the next catch room against the direction of travel.
District zoom keeps the pilot shell larger than the hook marker. The
physical mount, feet and contacts retain their actual positions.
Set **Camera lead** to zero
to centre the pilot. **Free** leaves framing to the player.

| Pick | Control and tradeoff |
| --- | --- |
| 1 · Pure Rope | A/D walk, then pump tangentially under load. Fast releases carry velocity. |
| 2 · Sidejet | Tap Q/E for a left/right burst while tethered or airborne. Both draw from one tank. Default air pump is zero. |
| 3 · Hotkey Hauler | X takes up line faster. Hold S to brake on a deck. High line pulls can still take this light pilot off its feet. |
| Winchbug · salvage | Choose on entry. On a deck, hold S under a downward load and reel with X. Low gear trades speed for pull. Watch slip and pay out before release. |
| Trihex | W coils on two planted feet, kicks, bursts, tucks and reaches. S seeks one short foot grip alongside the rope. Release S to let go. Q/E rotate the hull. Tap W with A/D for a twist during a snag or in air. |

## How do I compare Free and Physical or save a handling preset?

* **Y** switches the whole bank, including all five rides, without losing a
  hook. A starts **Free**. B starts **Physical** with the earlier motor values
  and today's geometry. Use **Stock Swinger** for the original rig.
* **±** opens [live adjustments](../../godot/scripts/cableworks_live.gd).
  Nudge reach, reel, pump, aim assist and the ride's own motors while
  swinging. **Undo** restores this ride to the values at opening.
  **Done** keeps them. A ride or bank change closes the panel.
* **Tune** opens the full [locomotion lab](../../godot/scripts/cableworks_tuning.gd).
  Full dialogs, focus loss and pause release held controls, rope and grip.
  Pause before inspecting an attempt to freeze the world. Select a ride to
  edit its values without assigning a new pilot. Choosing a preset
  previews its purpose. **Load → A** or **Load → B** applies it to the
  indicated bank. Teal field labels mark differences between the banks.
  **Copy** sends this ride to the other bank. **Revert** restores its values
  at opening, last load or last save. Hover a value for limits and units.
* Name the setup and **Save**. Rename or delete from the same list.
  Repeat Save to replace an existing name and Delete to confirm removal.
  The [preset library](../../godot/scripts/cableworks_presets.gd) keeps up
  to 12 names of 1–36 characters per ride in `user://cableworks_lab_v1.json`
  (128 KiB total). A malformed or externally changed file blocks writing.
  Both live banks survive **Again**. A new process starts on stock banks.
  Load saved names to bring them back.
* **Pilot keys** edits the shared keyboard layout. Occupied keys swap.
  Click the profile to return 1/2/3 to fleet selection. The three quick
  keys can trade places. Other pilot keys can use one another, I, L,
  comma, slash or keypad digits. Movement, mount and editor keys retain
  their roles. **Load keys** opts into the saved shared mapping, quick
  slots and latch when loading a named preset. **Revert keys** is separate.
* **Impacts** snapshots up to twelve recent tool edits from the pilot,
  including the turn, cell, radius or stamp width, cell count and acceptance.
  **Copy table** exports TSV.

Three additional choices leave the default handling unchanged. A bullet
distinguishes a built-in when a saved preset already uses that name.

| Preset | Handling tradeoff |
| --- | --- |
| Tight turns · Pure Rope | 76-cell reach, 87 cells/s take-up, moderate pump, no rehook delay and immediate unwind. Short transfers suit low ceilings. |
| Steady lift · both haulers | 32 cells/s on Hotkey Hauler or 26 on Winchbug before gearing. More damping and braking help when positioning a load. |
| Roll · Trihex | Lower 64 cells/s kick, shorter 75 ms burn, 0.35× gyro, stronger twists and a 320 ms claw search. Rotation carries farther. |

For the same Sidejet release, try **Jet only** at 32 cells/s and **Overdrive**
at 75. **Blended** combines 165 cells/s² of A/D pump with 41 cells/s bursts.
Free Sidejet uses the same 41 with zero pump. The strength shortcuts change
only the jet. Loading Overdrive also increases recharge. **Catch assist**
offers a 6° search on a miss and a 130 ms buffer. Set Assist to zero to
require direct aim. It never fires by itself.

## What can I change with the tools?

Keep the **Seed Pod** loadout on a Cableworks pilot in Breakable.
**T** or the tool button cycles. **▾** or right-click opens the
focusless picker. It highlights the selection and shows remaining stock
for limited tools. Hover for a tip or switch off **Aim guide**. **M** operates independently of the line.
Arc estimates include pilot velocity, discrete gravity, the fan and the
first bounce. Each path uses up to eleven six-turn chords. Moving bodies
and the exact bank can change an outcome. The actual payload sweeps
each turn.
The strip shows charge, cooldown and limited stock. Standard N/U equipment
release and reattachment apply where the mount is detachable.

| Tool | Stock per start | Decision |
| --- | ---: | --- |
| Seed Pod | Charge only | Drop with the pilot's velocity. The wet seed bed sits in the lower catch deck. |
| Bounce Canister | 8 | Bank once before a radius 9 impact. A direct hit will ricochet. |
| Split Charge | 6 | Fan three radius 5 cuts across narrow collars. Aim for the neck of a casting. |
| Tunnel Drone | 3 | WASD steers for up to four seconds. Push into a fixed face to spend up to three radius 4 cuts. M or expiry finishes with radius 10 and returns control. |
| Brace Beam | 10 | Aim at a fixed flat face within 96 cells. **O** cycles a 24 × 3 post, 12 × 3 stub, 36 × 2 span and two mirrored 72-cell shelves. Preview the footprint and press M to recheck and place. Obstruction, poor aim or an occupied footprint refuses the request without charge or stock loss. |
| Sunfall | 1 | Radius 22 local cut. Try it from the signal box. Individual hangers are vulnerable to smaller tools too. |

The Breakable click brush stays independent. **Again** rebuilds the authored
start with fresh bodies, inventory and attachments. **Save start** retains
the editable Play bytes, finishes, lighting, layers and cast. Loose wreckage,
spent stock, live lines and changed Water belong to the run. Use **Test copy**
to experiment. Desk provides Paint, Scene and Layers. Free camera allows pan and zoom.

## Which district should I open?

| Map ID | Extent in cells | Material opportunities |
| --- | --- | --- |
| `cableworks` | 1024 × 640 | A fixed catch, service lip, breakaway billet, low maintenance throat, catch decks, balance press, drawbench with a shunt casting and two seats, and wet winding pit. |
| `flooded-foundry` | 1024 × 704 | Suspended bridge casting above two seats, independent quays, sluice header, displacement ram and receiving basin. The ram is a physical one-stroke pump. |
| `hanging-city` | 960 × 1216 | Stacked ateliers, viaduct, tram loads, signal box and a suspended room on two straps. |
| `expedition` | 3008 × 1216 | All three in one World with a west hoist and a falling east tram crossing. Four selected fixtures per district fit the existing twelve-light budget. |

Cyan steel marks fixed work, amber eyes carry rust-red loads. Scenery on
the rear planes is distinct from the bearing members painted into Play.
[Map registration](../../godot/scripts/workbench_exemplar_maps.gd) calls
[the common builder](../../godot/scripts/cableworks_map.gd) at open time.
The [yard](../../godot/scripts/cableworks_yard.gd),
[foundry](../../godot/scripts/cableworks_foundry.gd),
[city](../../godot/scripts/cableworks_city.gd) and
[expedition](../../godot/scripts/cableworks_expedition.gd) emit ordinary
version 2 material/finish bytes and STRATA rectangles. There are no
per-room triggers. The expedition places the yard at (0,576), foundry at
(1024,512) and city at (2048,0). Moving between them keeps the World alive.

## What changes at a profile switch?

The [Workbench catalogue](../../godot/scripts/workbench_actor_catalog.gd)
opts into five extra definitions through `ids(true)`. The stock catalogue
and Lineshank motor are unchanged. The [definitions](../../godot/scripts/cableworks_catalog.gd)
copy Swinger for the first three profiles. Stock Winchbug shares the light
geometry, so the salvage variant copies its linkage, increases part masses
fourfold and changes the body, feet, traction and gearing. Trihex has a
10 × 8 rectangular collider under the hex shell and three two-link legs.
Its middle shin carries the integral equipment socket. No eighth body or
looser validator is needed. [Contact and gyro control](../../godot/scripts/cableworks_trihex.gd)
uses Rapier contact impulses, a short purchase window, bounded assistance
and a single local foot hold. Two weighted contacts prime a leap.
One remaining loaded leg can carry the coil through the 150 ms wind-up.
The initial kick and the following burn are separate commitments. A
mid-burn edit applies to the next burst. Under a low ceiling a fresh
impact can fold a snagged leg and scissor the others. The 340 ms delay
limits repetition. Q/E, a held claw, contact twists and loaded rope each
reduce gyro authority. There is no forced escape.

`Main._publish_workbench_keyboard` takes mouse aim from the submitted
frame and delegates to [Cableworks controls](../../godot/scripts/cableworks_controls.gd).
[PhysicalActorSession](../../godot/scripts/physical_actor_session.gd)
uses the ordinary producer, epoch, sequence, lease, equipment identity and
button queue. Only these models admit `cw_slot` (0 or a one-turn 1–3 pulse
on the light models), `cw_jet` (−1/0/1 pulse), `cw_latch` (bool),
`cw_tool` (0–5), `cw_brace` (0–4), `cw_guide` (bool) and
`cw_tuning` (finite bounded overrides). Trigger edges
retain their own aim and payload. A pending slot carries its tuning to the
next action. At the physical tick the same rig keeps pilot, joints, pose,
velocity, line, pivots, hook, tool, cooldown and reserve. A swap clears
old buffered cast intent and suppresses carried jets. A fresh Space or
jet tap after a slot key can still land within the same sample. Held
release still works. Pause,
modal focus, expiry and takeover use normal cancellation. A recalled drone
does not refund or explode. Spent ballistic payloads continue on live turns.

[Profile defaults and bounds](../../godot/scripts/cableworks_settings.gd)
also drive the tuning UI. Speeds are in cells/s and accelerations in cells/s².

| Handling | Free (A) | Physical (B) | Allowed |
| --- | ---: | ---: | ---: |
| Cast reach, cells | 112 | 96 | 48–160 |
| Stiffness and response, per second | 21 and 40 | 13 and 28 | 5–32 and 8–60 |
| Damping multiplier | 0.91 | 1 | 0.2–1.8 |
| Miss lock and rehook, ms | 33 and 16 | 50 and 33 | 0–500 each |
| Buffer and corner delay, ms | 100 and 18 | 85 and 0 | 0–180 and 0–100 |
| Pure reel and pump | 69 and 315 | 48 and 225 | 8–110 and 0–480 |
| Hauler reel and braking | 91 and 620 | 65 and 420 | 8–110 and 100–1800 |
| Winchbug traction and pull cap before gearing | 0.94 and 1920 | 0 and 1120 | 0–1 and 300–2200 |
| Sidejet burst and recharge, shots/s for recharge | 41 and 1.10 | 32 and 0.85 | 5–95 and 0–4 |
| Trihex launch and boost | 90 and 40 | 86 and 36 | 45–100 and 5–95 |
| Trihex burn and seek, ms | 105 and 240 | 95 and 180 | 50–200 and 50–500 |

The three-shot Sidejet tank can hold 1–8. It recharges only while active
after a 120 ms lock. Raising capacity never fills a spent tank. Trihex
recharges on purchase. Its gyro and grip multipliers range from 0–3 and
0.1–3, scrabble and twist from 0–2.5 each. Physical is a comparison using
earlier values, including zero added traction. Both banks run the current
controller.

## How do force, appearance and ownership agree?

[The motor](../../godot/scripts/cableworks_rope.gd) runs inside
[the articulated rig](../../godot/scripts/physical_actor_rig.gd). The
standalone live-anchor flag defaults off. Mainline's Breakable handover
already enabled it on capable rigs. These five definitions also enable it
explicitly. Payout starts between six cells and cast reach. Lowering reach
does not shorten a held line. A fresh press during lockout can survive
until the buffer expires. Releasing clears the intent. After a clean miss,
optional assist (0–12°) tests paired rays at half and full angle, preferring
a direct hit and reserving line checks. A blocked ray cannot see through
a surface. Up to three supported static rectangle
corners share the rig's 24-ray budget. The solver validates every leg and
checks the hook along the final segment. Bad support, unsupported geometry,
excess detour or missing body breaks the line. A static-to-shard conversion
has no guaranteed identity mapping. Catch again after a break. A grazing
corner gets a short delay within 0.7 cells of its shortcut. A clean reversal
can clear it immediately. A moving load can remove a bend at its own end.

Only extension produces pull. The first tangent drives the rig. The final
tangent applies the opposite scalar impulse at the moving body's local point,
with angular velocity and effective mass at the hook. Static corners take
the change in direction. The solver samples `force_length` before integration.
Readback refreshes the hook pose after the step. `length` sums the same
vertices as the [overlay](../../godot/scripts/cableworks_art.gd). No
release impulse or persistent debris ownership is introduced.

A supported Winchbug pulling downward on a different moving body trades
reel speed for up to 3.7× force (1 + 2.7 × traction). Shoe impulses load
the actual support. An upward pull eases off as the shoes unload. The
S brake responds to relative slip at the point of contact, including
translation and spin of a moving deck. The [camera](../../godot/scripts/cableworks_camera.gd)
uses the published pilot cue, velocity and line. With normal lead,
the desired offset reserves an 11% inset around the next point on
each axis, falling back to the active hook. Smoothing, the quarter-view
offset limit, world bounds and zoom can still put the point offscreen.
The distance and clear endpoint come from the existing sight query,
with no additional raycasts. It does not change zoom or physics.

[Physical usable equipment](../../godot/scripts/physical_usable_equipment.gd)
reserves the usual request. The [kit](../../godot/scripts/cableworks_tools.gd)
runs after an accepted mechanical turn, checks identity and deadline, and
returns a receipt. At most eight active payloads use separate 60 Hz swept
queries, excluding their own rig. Impacts use the existing live blast and
wall owner. Seed and Brace preflight up to 72 native destinations in
[place_salvage](../../godot/scripts/workbench_mechanical_material.gd).
A partially failed write holds the World. Snapshot consumers get copies.
No native ABI, solver, ownership ADR, save format, CI routing or dependency
change is required. This candidate has Windows desktop evidence only.

## How do I reproduce the Windows evaluator?

From a committed checkout with Windows LFS objects and the official 4.7
player and console executables together, run the following with a new output
directory. The [packager](../../tools/cableworks/package.py) stages the
committed Godot tree, notices, checked binaries, binding.json and
[controls](../../tools/cableworks/controls.txt). Use a writable extraction.
Launchers keep saves and logs under Profile. The build runs a headless
[export and readback](../../godot/tests/test_cableworks_documents.gd)
in a temporary profile with a 120 s timeout. It includes **CW-Yard**,
**CW-Foundry**, **CW-City** and **CW-Expedition** in the Workbench library.
These are ordinary layered starts. Choose a different name to preserve a
copy. Built-in starts remain available through Maps.

```powershell
python tools/cableworks/package.py C:\Cableworks-Polish C:\
```

Run **01 Cableworks.cmd**, **02 Flooded Foundry.cmd**, **03 The Hanging
City.cmd** or **04 Expedition.cmd**. **05 Winchbug shunt** and **06 Hauler
shunt** offer the same view of a casting on a breakable foot. Try a small
brush cut at (486,492). Aim for the top of the freed load, hold S on
the deck and feather X. Release timing changes where it lands.
Direct alternatives include Stock
Swinger, Trihex, Trihex throat, Winchbug, Signal box and Open Workbench.
For a focused test use an isolated APPDATA and replace the script and
user arguments as indicated. The play tests allow 120 s for Breakable
startup, 60 s for the impact encounter and 90 s for the brace return.

```powershell
& C:\Godot_v4.7-stable_win64_console.exe --path godot --rendering-driver vulkan --resolution 1440x900 --script res://tests/test_cableworks_save.gd -- --map=cableworks --lighting --pilot-by-instance --desk --cable-desk
```

| Script under godot/tests | Arguments after the separator |
| --- | --- |
| test_cableworks_rope.gd, test_cableworks_trihex.gd | None, headless isolated physics |
| test_cableworks_free_rope.gd | `--map=cableworks` with or without `--physical` |
| test_cableworks_redirect.gd | `--map=cableworks --ride=cw_sidejet`, optionally `--coast` or `--overdrive` |
| test_cableworks_pivot.gd | `--map=cableworks --ride=cw_trihex` |
| test_cableworks_shunt.gd | `--map=cableworks --shunt --ride=cw_winchbug` or use `cw_hauler` |
| test_cableworks_spill.gd | `--map=flooded-foundry --lighting` |
| test_cableworks_lab.gd, test_cableworks_braces.gd | `--map=cableworks --lighting --pilot-by-instance --desk --cable-desk` |
| test_cableworks_chase.gd | `--map=hanging-city --signal-box` |
| test_cableworks_documents.gd | None, headless file round-trip in scratch saves |
| test_cableworks_starts.gd | None, headless save, reopen and Again |
| test_cableworks_input.gd | `--map=cableworks --lighting` in Vulkan. Uses scripted key events, mouse warp and a controlled focus predicate. |
| test_cableworks_play.gd | `--map=cableworks`, optionally `--ride=swinger` for stock |
| test_cableworks_haul.gd | `--map=cableworks --ride=cw_winchbug` or `--ride=cw_hauler` |
| test_cableworks_tripod_play.gd | `--map=cableworks --ride=cw_trihex`, optionally `--throat` |
| test_cableworks_impacts.gd | `--map=cableworks --lighting --six` for tools, add `--swing` for the lip, or `--map=hanging-city --signal-box --lighting --six` |
| test_cableworks_foundry.gd | `--map=flooded-foundry --lighting` |
| test_cableworks_save.gd | `--map=cableworks --lighting`, add `--film` for consecutive frames |

Set CYBERSAND_CUMULATIVE_CAPTURE to an existing empty folder for pictures.
Add `--film-free` to an encounter derived from test_cableworks_play
to save up to 360 consecutive draws. PNG readback is expensive. Leave
the capture folder variable unset for timing. The play driver submits actions via the physical
session, bypassing the human keyboard sampler. Its rearm label may still
say **Release keys**. Only the input test exercises the keyboard path.
These are scripted checks in real engine builds. Human feel, manual route
coverage, replay equivalence, Web and other GPUs remain unqualified.

## First swings and camera polish · 29–30 December 2026

[Freeform at 3c650ba9ea](https://github.com/techrote/cybersand/tree/3c650ba9eafb4b33210aed366d63210c5518dc5b)
remains an ancestor. Changes through `a635bd11aad15efe14da1bf58558320dce38ef2f`
use the Windows checkout, engine and DLL identities below. The default
motors, bindings, district geometry and route choices are unchanged.

* The headless rope fixture passed 53 checks including clear range,
  direct distance and assisted sight. A wide Vulkan view at 860 cells
  across in the artwork helper for 934b5443f6 showed the enlarged
  pilot shell against the wall and the three toe markers on Trihex.
* The 1280 × 800 Vulkan pilot check with the a635bd11aa controls in
  development passed 59 checks. Adding a capture initially caught the
  loaded line in a slack turn. The check now samples peak force during
  those eight turns and also verifies the actual beam. The 1280 × 720
  Tune check passed 57 checks, including a saved preset named Tight turns
  alongside the new built-in. Synthetic input and widget signals used the
  normal Workbench launch above, one worker and 120 s setup deadline.
* The existing 1440 × 900 Free fall recording at a635bd11aa passed 12
  checks. The first catch and the new point both fit above the pilot on
  screen, together with the landing. The earlier Freeform recording had
  shown an edge arrow on the first catch. The revised run released on
  turn 133 and held the new point on 135. These captures describe the
  camera at the tested zoom, without a guarantee at other window sizes.
* The earlier tool trace shows a drone launch and no recorded closing
  impact. An empty-mount refusal on the subsequent command is consistent
  with a fresh launch attempt. The failed trace did not log the preceding
  lease transition, so the loss remains unexplained. Drone behavior is
  unchanged.

## What changed in the Free handling pass on 29 December 2026?

The recoverable [original](https://github.com/techrote/cybersand/tree/9d5e43b1ab989ca0da414820547d4f2c32c73a97)
is an ancestor on the same draft branch. The following pass ends at
`6b2ae20362c0586b3f964885089f44753d6abfa2` before this guide update.
Same Windows checkout, native DLL, Rapier, Godot and Vulkan device as
the original record below. Tests use the commands above, one requested
worker unless specified. Lit captures were 1440 × 900 unless noted.
Encounter limits after startup are 45 s for fall and jet, 50 s for
the shunt, 60 s for pivot, room and kit, 70 s for spill and 40 s for
the elbow. No cap or debris lifetime changed.

| Encounter | Observation |
| --- | --- |
| Falling from the apprentice deck | At 86aa9855ff with the one-worker headless pilot, both casts began at (181.71,254.22), descending at 87.02 cells/s. Physical missed beyond 96 and reached y=278.45. Free caught and reached y=257.28. Horizontal speed changed from +14.56 to −28.73 with A and X. Release on 133 and a fresh cast caught (134,158) by 135. The Vulkan run at 9de87df71c cast on 128, released on 136 and rehooked by 138. |
| Sidejet after release | At 59221a920c headless, the same turn-27 decision started at (+30.53,−52.37) cells/s. Coasting reached (193.81,278.23). One Jet only Q tap landed at (158.89,222.75). Overdrive reached (130.08,221.54) after brushing the throat. Both spent one charge. Next-turn vertical speeds matched coasting within 0.001 cells/s. |
| Winchbug and Hauler | Six-worker Vulkan at 9de87df71c. A radius 7 brush cut freed a 205-mass casting. S with a 3.538× reduction and a short X pull lifted its centre 14.52 cells, swung it about 32 sideways and moved the pilot 0.83. Releasing on 102 let the casting turn over and land across both seats. Both rays hit that same body. Holding to 116 in development overshot. Six-worker headless light Hauler at the 2c76ea0d19 integration lifted 0.14 and drifted 1.91. |
| Trihex | The first coil lost purchase too soon. At 9de87df71c Vulkan, the revised tripod rose 56.04 cells and went from −2.74 to +4.53 rad/s through a twist on a diagonal line. A live change from 71 to 140 ms left the original burn at 71 ms. The closed throat still allows a stuck landing. |
| Hanging City | Vulkan at 577880084e. Sunfall removed 455 cells on 53. The fixed line broke with zero tension on 54. A fresh cast held the 3316-mass moving room on 58. The pilot advanced 25.79 cells while the same local hook fell 40.54. Release on 97 ended the pull. |
| Optional brace | At 577880084e in Vulkan, an obstructed stub cost nothing. An elbow under the joist added 72 steel cells. The new catch took load at (160.63,164). The earlier post recovery also passed using Physical. |
| Foundry | Six-worker Vulkan at 295be5f669. The steered drone made three notches then removed 102 cells at (116,249). Header Water occupancy fell by 1942. The previously dry quay reached 1477. All 128 sill cells matched the start. An earlier film reported a completely empty header and a changed sill. Reading after the next worker submission can return the unavailable-World sentinel. The fixed test samples both on completed turn 225. A new interval was already pending when the frame resumed. |

The isolated rope suite at 59221a920c passed 50 checks. Three corners
used 17 of 24 rays in the fixture. A fourth obstruction broke cleanly.
The cap leaves room for hook, support and contact queries. The independent
Rapier deck check originally reversed a 4.8 cells/s slide into a 25.44
cells/s slide. With moving-deck effective mass it fell below 0.001 while
preserving linear momentum. Trihex passed 24 checks. Headless physical
session, actuation, effect cancellation and Workbench catalogue passed
115, 86, 15 and 538 checks. The four-start save, load and reset run
passed 82 checks in the 2c76ea0d19 integration.

A 1280 × 800 Vulkan input run with the 59221a920c live controls passed 47
checks, including a same-sample 2 then Space and E, key remap, Y, latched
live edits and undo. The 1280 × 720 lab run at that revision passed 28
checks using widget signals, including persistence, rejection of invalid
values and Again. The scripted six-worker kit at 59221a920c once lost
the steered drone before the closing bore. Cause unconfirmed. With
generation logging in cd64fe255d the kit passed nine checks, with a
15-cell notch and a 118-cell finish. That 147-turn run without screenshots
measured 17 ms median, 20 ms p95 and 33 ms maximum between turns.
Human preference, sustained performance and route coverage remain open.

## Original playable checkpoint on 29 December 2026

Windows x64, Godot 4.7.stable.official.5b4e0cb0f, Rapier2D 0.35.2,
TITAN RTX Vulkan 1.4.312 Forward+. Source root `C:\cs-cableworks`, branch
`codex/cableworks-1086` from admitted main
`99a6e61cbfdb48e1791b1c85b5880beddc2a4b4b` through candidate
`ee13f364e6c1cb3a5ae8eb71c49ae14a73017a87`. No imported implementation
from the concurrent Structures or Living Machine branches. Versioned LFS
native SHA-256 `2ec0125d1b861655e391c9e75f7edeebac981959dd9e56a5ebb9123f2e6d0447`,
Rapier `8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22`,
player `b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8`.
The package records its own exact source ID and binary hashes.

- **Baseline and transfer.** At e4039ad855 stock Swinger shortened a
  57.99-cell line to 51.02 and released. A cut at (228,186) exposed a
  303-mass CoherentMaterial body in the same query space. By 1a2a21517d
  the one-worker comparison switched 1→2→3→1, planted seven Seed cells,
  released the rail and pulled the detached billet. The straight-line
  impulses were (19.146,2.571) and (−19.146,−2.571). The separate rotating
  0.7-mass load moved toward the pilot. Isolated tests passed 28 checks
  including passive misses, two corners, slack and no kick on release.
- **Controls and contact.** The one-worker Vulkan input test at 1280 × 800
  with the changes in 1a2a21517d passed 37 checks including held Q, fresh E,
  focus, remap, latch and quick tool selection. The initial overlay lacked a
  visible line. The presented frame now draws it. In the two one-worker
  Vulkan tripod tests on the 368c8f9d6c game with the 7244ede6f0 test,
  open ascent was 41.21 cells. Under the lip a foot struck, held alongside
  a long line and twisted at 4.77 rad/s. Two feet regained contact inside
  the throat. Recovery did not guarantee escape.
- **Haul and persistence.** With the input changes in 1a2a21517d the
  one-worker runs both braked for 16 supported turns. The 10.72-mass
  Winchbug moved the billet 0.809 cells sideways and slid 3.61. The
  2.77-mass Hauler moved it 0.229 and slid 11.02. Breaking the hook on
  turn 44 cleared the force by 45. At 5b00fb53af all four named starts
  passed 82 checks including Play bytes, finish, layers, lighting, ride
  and reset. The separate Vulkan expedition check used 1c5bce692e with a
  temporary loader. After cutting (2061,556), viewing the west hoist and
  dropping it at (1019,955), the tram bridge remained down on returning
  the camera. The pilot stayed put.
- **Foundry.** The first sluice cut brought down its quays. After independent
  supports in c1bdd4f2a1, the six-worker 3d0acc9d02 Vulkan test fired one
  Split Charge and seated the casting level at y=251. Two radius 8 brush
  cuts opened the header and released the ram. Header Water occupancy fell
  from 7100 to 1174 cells. The dry tray reached 1476 by turn 240. These
  are occupied cells, not a conservation measurement.
- **Kit.** In a lit 1440 × 900 Vulkan run with the ee13f364e6 gameplay
  changes and six requested workers, an occupied brace cost nothing, the
  next placed 72 cells, a bank removed 162 and the fan cut 32, 41 and 34.
  A first slow drone lost contact between sweeps. Retaining nose contact
  cut 15 cells before a final 118-cell bore with empty launch charge.
  The 147-turn encounter including one released body measured 17 ms median,
  20 ms p95 and 34 ms maximum between completed turns without screenshots.
  This is a short local observation, not a frame-rate guarantee.
- **Captures at ee13f364e6.** Lit Windows Vulkan at 1440 × 900 with six
  requested workers. The line turned around (191.8,176.2) on turn 39,
  cleared on the way back and released at speed. Pumping too soon on the
  brace recovery clipped the lip. Waiting to clear it caught a newly placed
  extension beyond original rail range at 89 cells/s down, arrested the
  fall at y=260.19 and returned the pilot to x=147.73. The first city
  shot struck the signal box. Revised perch and sling spacing let one
  Sunfall cut 450 cells at (394,540) and release a room. The second press
  was refused. Recording PNG frames slows these runs substantially.
- **Regressions.** Headless controls on the integration branch passed the
  physical catalogue, rigs, actuation, session, effect cancellation, Workbench
  catalogue and Playbook checks. A hosted graded Vulkan scene at 368c8f9d6c
  hit the 60 s Workbench open deadline before grading. The unchanged harness
  passed at 7244ede6f0. The cause of the earlier delay remains unknown.
