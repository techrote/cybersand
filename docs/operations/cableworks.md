---
title: Cableworks · rope, physical salvage and district starts
document-kind: guide
status: Current
scope: Desktop Workbench candidate for issue 1086, Windows Vulkan play and authoring, 29 December 2026
canonical-for: [cableworks-salvage, cableworks-districts, cableworks-controls]
last-reviewed: 2026-12-29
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
The white ring marks a possible catch. Hold **Space** to cast and let go
to release. **Latch** makes Space a tap and **Shift** or **C** lets go.
Hold **X** to reel in or **Z** to pay out. Aim near the end of a rail to
turn a corner. A blue line is slack, an amber line is loaded, a second
ring marks a live hook and a red cross marks a failed action. The pilot
strip distinguishes a miss, break, empty reserve, limit and release.
Short synthesized clicks accompany these events.

| Pick | Control and tradeoff |
| --- | --- |
| 1 · Pure Rope | A/D walk, then pump tangentially under load. Fast releases carry velocity. |
| 2 · Sidejet | Tap Q/E for a left/right burst while tethered or airborne. Both draw from one tank. Default air pump is zero. |
| 3 · Hotkey Hauler | X takes up line faster. S brakes on a deck. The light pilot can still get pulled off it. |
| Winchbug · salvage | Choose on entry. Wider shoes, a ballasted chassis and stronger braking help drag heavy loads. |
| Trihex | W coils on two planted feet, kicks, bursts, tucks and reaches. S seeks one short foot grip alongside the rope. Tap W with A/D for a twist during a snag or in air. |

Click the profile to give 1/2/3 back to fleet selection. **Tune** changes
individual profiles and key bindings for this Workbench session. Occupied
pilot keys swap. Movement and editor shortcuts remain reserved. Pause first
to inspect an attempt. Opening Tune cancels input. **Impacts** snapshots
up to twelve recent tool edits from the pilot, including the turn, cell,
radius or stamp width, cell count and acceptance. **Copy table** exports TSV.

## What can I change with the tools?

Keep the **Seed Pod** loadout on a Cableworks pilot in Breakable.
**T** or the tool button cycles. **M** operates independently of the line.
The strip shows charge, cooldown and limited stock. Standard N/U equipment
release and reattachment apply where the mount is detachable.

| Tool | Stock per start | Decision |
| --- | ---: | --- |
| Seed Pod | Charge only | Drop with the pilot's velocity. The wet seed bed sits in the lower catch deck. |
| Bounce Canister | 8 | Bank once before a radius 9 impact. A direct hit will ricochet. |
| Split Charge | 6 | Fan three radius 5 cuts across narrow collars. Aim for the neck of a casting. |
| Tunnel Drone | 3 | WASD steers for up to four seconds. Push into a fixed face to spend up to three radius 4 cuts. M or expiry finishes with radius 10 and returns control. |
| Brace Beam | 10 | Aim at a fixed flat face within 96 cells. A clear 24 by 3 strip grows perpendicular to it. Obstruction, poor aim or an occupied footprint refuses the request without charge or stock loss. |
| Sunfall | 1 | Radius 22 local cut. Try it from the signal box. Individual hangers are vulnerable to smaller tools too. |

The Breakable click brush stays independent. **Again** rebuilds the authored
start with fresh bodies, inventory and attachments. **Save start** retains
the editable Play bytes, finishes, lighting, layers and cast. Loose wreckage,
spent stock, live lines and changed Water belong to the run. Use **Test copy**
to experiment. Desk provides Paint, Scene and Layers. Free camera allows pan and zoom.

## Which district should I open?

| Map ID | Extent in cells | Material opportunities |
| --- | --- | --- |
| `cableworks` | 1024 × 640 | A fixed catch, service lip, breakaway billet, low maintenance throat, catch decks, balance press, drawbench and wet winding pit. |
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
and a single local foot hold. There is no forced escape.

`Main._publish_workbench_keyboard` takes mouse aim from the submitted
frame and delegates to [Cableworks controls](../../godot/scripts/cableworks_controls.gd).
[PhysicalActorSession](../../godot/scripts/physical_actor_session.gd)
uses the ordinary producer, epoch, sequence, lease, equipment identity and
button queue. Only these models admit `cw_slot` (0 or a one-turn 1–3 pulse
on the light models), `cw_jet` (−1/0/1 pulse), `cw_latch` (bool),
`cw_tool` (0–5) and `cw_tuning` (finite bounded overrides). Trigger edges
retain their own aim and payload. A pending slot carries its tuning to the
next action. At the physical tick the same rig keeps pilot, joints, pose,
velocity, line, pivots, hook, tool, cooldown and reserve. A swap clears
buffered cast intent and suppresses jets. Held release still works. Pause,
modal focus, expiry and takeover use normal cancellation. A recalled drone
does not refund or explode. Spent ballistic payloads continue on live turns.

[Profile defaults and bounds](../../godot/scripts/cableworks_settings.gd)
also drive the tuning UI. Reel ranges from 8 to 110 cells/s, pump from 0 to
480 cells/s². Miss lock and rehook are 0–0.5 s each, initially 0.05 and
0.033 s. The fresh cast buffer lasts 85 ms. Jet and boost are 5–95 cells/s.
Compare **Punch 32** and **Overdrive 75**. Reserve is 1–8 shots and recharge
0–4 shots/s. The tank starts at three. Sidejet recharges only while active
after its 120 ms lock. Trihex recharges on purchase. Gyro scales from 0 to
3 and grip from 0.1 to 3.

## How do force, appearance and ownership agree?

[The motor](../../godot/scripts/cableworks_rope.gd) runs inside
[the articulated rig](../../godot/scripts/physical_actor_rig.gd). The
standalone live-anchor flag defaults off. Mainline's Breakable handover
already enabled it on capable rigs. These five definitions also enable it
explicitly. Payout is 6–96 cells. Up to three supported static rectangle
corners share the rig's 24-ray budget. The solver validates every leg and
checks the hook along the final segment. Bad support, unsupported geometry,
excess detour or missing body breaks the line. A static-to-shard conversion
has no guaranteed identity mapping. Release visibly and catch again.

Only extension produces pull. The first tangent drives the rig. The final
tangent applies the opposite scalar impulse at the moving body's local point,
with angular velocity and effective mass at the hook. Static corners take
the change in direction. The solver samples `force_length` before integration.
Readback refreshes the hook pose after the step. `length` sums the same
vertices as the [overlay](../../godot/scripts/cableworks_art.gd). No
release impulse or persistent debris ownership is introduced.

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
Launchers keep saves and logs under Profile.

```powershell
python tools/cableworks/package.py C:\Cableworks-1086 C:\
```

Run **01 Cableworks.cmd**, **02 Flooded Foundry.cmd**, **03 The Hanging
City.cmd** or **04 Expedition.cmd**. Direct alternatives include Stock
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
| test_cableworks_starts.gd | None, headless save, reopen and Again |
| test_cableworks_input.gd | `--map=cableworks --lighting` in Vulkan. Uses scripted key events, mouse warp and a controlled focus predicate. |
| test_cableworks_play.gd | `--map=cableworks`, optionally `--ride=swinger` for stock |
| test_cableworks_haul.gd | `--map=cableworks --ride=cw_winchbug` or `--ride=cw_hauler` |
| test_cableworks_tripod_play.gd | `--map=cableworks --ride=cw_trihex`, optionally `--throat` |
| test_cableworks_impacts.gd | `--map=cableworks --lighting --six` for tools, add `--swing` for the lip, or `--map=hanging-city --signal-box --lighting --six` |
| test_cableworks_foundry.gd | `--map=flooded-foundry --lighting` |
| test_cableworks_save.gd | `--map=cableworks --lighting`, add `--film` for consecutive frames |

Set CYBERSAND_CUMULATIVE_CAPTURE to an existing empty folder for pictures.
Leave it unset for timing. The play driver submits actions via the physical
session, bypassing the human keyboard sampler. Its rearm label may still
say **Release keys**. Only the input test exercises the keyboard path.
These are scripted checks in real engine builds. Human feel, manual route
coverage, replay equivalence, Web and other GPUs remain unqualified.

## What happened on 29 December 2026?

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
