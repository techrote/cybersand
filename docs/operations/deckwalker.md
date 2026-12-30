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
