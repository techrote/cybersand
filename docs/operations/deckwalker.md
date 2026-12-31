---
title: Deckwalker in Shared Workbench
status: Current
document-kind: guide
scope: Windows evaluation of authored traversal and equipment in the shared pixel World
canonical-for: [deckwalker]
last-reviewed: 2026-12-30
related-documents: [breakable-worlds.md, cableworks.md, ../systems/actor-usables.md, ../architecture/workbench-interoperability.md]
---

# Deckwalker

For the separate continuation see [Industry and Improvisation](industry.md) and [Pressure District](pressure.md). The following controls and evaluation record describe the original Annex.

## Starting point and implementation plan

The independent draft starts at `e976957db08a2406361effc1b52fdfd7e3496caf`.
The original Greenglass Annex has four layers, two independently supported galleries and lamps, an empty cast and no Course. It remains a separate map.

| Owner at kickoff | What already works | Integration target |
| --- | --- | --- |
| Player catalogue and Acrobat | Impulse motor, articulated legs, jump buffer, roll and glide | Named tunings on that rig, rebound input and camera lead |
| Structures and Cableworks | Breakaway foreground, shared contact space, rope and salvage | Choose climb or one-way contact separately and hand off nearby pilots |
| Physical usables | 32 definitions, one physical mount, worker effects and installed recipes | A bounded belt and local interaction. Structures rejected equipment requests at kickoff. |
| Playbook, Scene and Course | Saved starts, actor spawns, work receipts and disposable tests | Optional injury and recovery, device evidence and authored retry |

The sampled usable session is a compatibility route. All new play uses physical actor commands. No NPC training or work from #1092 is included.

## Playing the Annex

Extract the whole evaluation folder to a writable location. Open **01 Deckwalker.cmd** on Windows x64 with Vulkan. **02 Workbench.cmd** opens ordinary Workbench. Both use the local Profile directory for saves and logs. Keep that directory if replacing the evaluator.

Wait for **Breakable · live**, then press **P**. The camera follows Afterimage. The upper galleries, lower bypass, shutter, feed stock and wet service corridor are editable. The example Course is optional. Open Course and remove its rows for free play.

| Control | What to expect |
| --- | --- |
| A/D or arrows | Run. Hold toward a low lip and press Up to mantle. |
| Space | Jump. Let go early for a short hop. A second jump is available on this rig. |
| Shift / C | Tap Shift to roll or hold for a slide. C brakes or glides. |
| W/S | Climb a marked ladder. Steer away or jump to release. Down + jump drops through a deck that permits it. |
| Backslash or A/B | Compare Arcade and Physical on the same body. Select Original in Handling to compare the retained motor. |
| Backtick, pad Y or Transfer | Within 31 cells, change pilots without repositioning either. On Pure Rope aim at solid scenery, hold Space to cast, X to reel and release Space to let go. Come back alongside the runner to transfer back. |
| Mouse aim and M | Aim the actual wrist and use the selected head. A blocked muzzle can refuse a shot. Editor clicks still follow the selected paint, blast or cut tool. |
| Comma / Slash | Cycle attached heads / pulse a tool or fire a supported armed payload. Tap Alt alone as another alternate binding. |
| N / U | Drop or recover the original chassis. To install a processor, use M and step clear. The cyan side accepts feed and amber shows output. Recover within eight cells. |
| I | Operate an unobstructed nearby control or aim at Metal to pulse it. Look for a target within 14 cells. Hover over the equipment readout for keys and current limits. |
| P / Again | Pause to edit. Again restores the whole authored start, including structures, device configuration and stock. |

The runner begins with a borer, Water Lance, a delayed payload and Stone Grinder. The same catalogue offers all 32 choices. A grinder needs Stone against its intake and room to emit Sand. Try a deposit with PAINT while paused. Changing heads keeps the physical mount, charge, cooldown and processor history. Equipment stays with its actor across a handoff.

## Authoring a Deckwalker start

1. From **Maps**, use the Annex copy or open an existing start. Pause. Choose **Deckwalker** from Find or press **Ctrl+Shift+D**. If needed use Cast to place an Afterimage first. Turn Breakable off before changing the roster. This restores the authored terrain.
2. Choose the runner and spawn. **Here** uses the PAINT selection centre. Add up to six distinct heads in Loadout, change their order with **First**, or remove all of them. Set health to zero to disable damage. Heal and Limit are optional seconds. **Apply + restart** rebuilds from the start. **Done** discards staged settings. Current-runner Handling changes apply live. **Stock** restores one bank. **Keys** swaps conflicting bindings within the available key set.
3. From the same panel open **Deck**, **Ladder** or **Join**. Draw over empty Play. In Structures → Author choose Contact independently of material and Physical fallout. A plain foreground column passes through. A Join can tie it to a hardpoint. Losing the last bond immediately removes the traversal surface. Physical fallout enters Play as a solid ObjectShard when it fits. A decorative release only falls out of view. A painted solid behind the foreground still blocks movement.
4. **Devices** opens the Water controls for valves, drains and nozzles. In **Course**, draw a region and select an action. **Operate device** checks the addressed cell of a fresh accepted interaction. A valve can accept a change in its commanded state while a blocked closing gate waits. **Process material** requires a new cycle by the same deployed processor in the region. **Checkpoint** needs an outside-to-inside crossing and records a split. The Annex uses a shutter operation and a catch-basin checkpoint. Neither a paint edit nor a retained receipt advances the operation.
5. Use **Save start** with a new name. **Test copy** opens an isolated play session. **Return** discards it. A checkpoint refills health and records progress within that attempt. It cannot reconstruct earlier liquids, debris or payloads. Zero health or an expired limit holds the attempt until a restart. A time limit stops counting against a completed Course.

### Boundaries

The optional version 1 `deckwalker` dictionary in Setup v2 holds one runner ID, handling, rack, health (0–12), impact threshold (40–240 cells/s), recovery (0–60 s), deadline (0–3600 s), HUD and foreground fade. Missing fields on old starts add no rules. Invalid versions, duplicate heads, bad actor references and conflicting bindings fail validation. The optional foreground traversal role defaults to pass-through. Only the authored start persists. Disabled Deckwalker rules leave the cast, initial equipment and Course in the document.

The first controller uses left stick movement, right stick aim, A/B/X for jump, slide and brake, triggers for primary and alternate, and D-pad left/right/down/up for cycle, interact, drop and recover. Keyboard actions can be rebound. Gamepad assignments and the editor shortcuts are fixed. Release held controls after focus, pause or handoff. Cableworks keeps its own bindings and distinct rig handling.

The shared session publishes support normal, motion, relative speed, drop, climb and ledge state, equipment availability, nearby control, last refusal and objective progress. An issued action still needs a valid actor, epoch, generation and lease. A producer cannot author a split. Impact scoring inspects the last four accepted descent samples and bearing relative to the support, with a 42-step hit cooldown. The timer uses accepted 60 Hz play steps. Free play can omit both rules and Course.

Read [actor composition](../systems/workbench-actor-composition.md), [all 32 usable identities](../systems/actor-usables.md), [breakable worlds](breakable-worlds.md) and [Cableworks](cableworks.md) for ownership, comparisons and retained controls.

## Windows evidence · 30 December 2026

The integration is recoverable on `codex/deckwalker` at `dfc2f5069b16501d4f44f824d4f9cf5f47d75efd`. The Windows x64 World binary has SHA-256 `4986bf6b1e39ce3829abd5a332409b93e9ead01b908b827555cda9bce8dc6496`. Its recorded build source is `a488657f7234158f9eedd772cf46161a5ffb75ed`. Native production inputs are unchanged. Qualification used Rapier 0.35.2, Godot 4.7 stable `5b4e0cb0f` and Windows Vulkan 1.4.312 Forward+ on a TITAN RTX. The private evaluation folder's binding.json records the exact commit and SHA-256 of each staged file, including the three materialized LFS objects. A private ZIP and its digest can be regenerated with `python tools/deckwalker/package.py <new-folder> <pinned-engine-directory>`.

Run `./tools/deckwalker/test.ps1 -Engine <console-executable>` for the focused headless suite. The Windows workflow uses a 25-minute job limit. For normal-scale graphical checks, use the following with the pinned console binary in the source root. The play and equipment checks request one native worker. They allow 120 seconds for the district, with separate 8-second movement waits and 60/30-second equipment and processor waits.

```powershell
$engine = 'C:/Godot_v4.7-stable_win64_console.exe'
$video = @('--path','godot','--rendering-method','forward_plus','--rendering-driver','vulkan','--windowed','--resolution','1440x900','--max-fps','60')
$map = @('--map=deckwalker','--pilot-by-instance','--desk','--lighting')
& $engine @video --script res://tests/test_deckwalker_play.gd -- @map --guest
& $engine @video --script res://tests/test_deckwalker_equipment_play.gd -- @map
& $engine @video --script res://tests/test_deckwalker_rope.gd -- @map
```

* Windows tests exercised relative contact, destroyed hangers and physical fallout, jumping, drop-through, lower support, ladders, focus, lease handoff and an editable start. A sustained hook-arm hold exposed radial drift. [Breakable worlds](breakable-worlds.md) records the reproduced failure and the bounded pre-step correction. The publication guard is unchanged.
* An early one-step impact check missed a landing on articulated legs. The revised test requires one lost point, a real checkpoint crossing and a refill. The Course tests also reject old requests, skipped steps, wrong regions, changed epochs and blocked cycles.
* The controlled Vulkan equipment run opened a shutter on turn 69, bored and deposited Water, placed the grinder on turn 158 and processed real Stone on turn 161. The player recovered the same body with 15 batches left on turn 179. Two editor PAINT clicks supplied feed. The 18 checks include a full command queue. Native material changes and worker receipts decide credit.
* The original paired author and playtest readers expected the disk-only paint version in memory. Both failed on the kickoff revision too. The corrected readers verify exact versioned JSON on disk and exact decoded Setup in memory. The four writer/reader stages passed 86 checks and both file hashes matched kickoff.
* The rope test originally depended on a synthetic mouse event. A live window could replace its aim with the desktop pointer. The revised test supplies the pointer to Main during sampling and retains ordinary projection, the cast, anchor, physical tension, release, pilot leases and camera. Headless and Vulkan passed 20 checks. The play test passed 38 checks including its separate guest.
* A 3072 × 512 native canvas now exercises a tool, gate, drain and nozzle beyond column 2048. A separate older 2048 × 1024 extent test intermittently exited with Windows `0xc0000005` after reporting 29 passes. Four isolated reruns completed cleanly before a recurrence under shared application data. Scripted input and direct visual inspection do not establish physical gamepad ergonomics or owner preference.

### Active turns

The [turn probe](../../godot/tests/probe_deckwalker_turns.gd) ran on the integration worktree over `d96e1dcf9b` with pending equipment and traversal fixes, at the same 1440 × 900 resolution and 60 fps cap. Use the video arguments above and pass `-- --desk --pilot-by-instance --lighting`, then repeat with `--retained`. It samples 240 turns after 40 warm-up turns with automatic workers. Both cases use the same layered map, moving cast, camera and structural supports. The retained control omits the new handling, rack, Course and traversal roles. Both omit Water panel equipment because the retained ownership handoff rejected it.

| Case | Median / p95 turn (ms) | Median / p95 interval between turns (ms) |
| --- | --- | --- |
| Retained | 10.13 / 13.65 | 16.65 / 19.82 |
| Deckwalker | 10.94 / 13.35 | 16.68 / 19.92 |

The observed median increase was about 0.81 ms. The turn measurement includes time waiting for asynchronous work. The paired samples contain different motion and cannot attribute the difference to an individual system. No WaveFlow or renderer changes were made.
