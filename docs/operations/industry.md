---
title: Deckwalker II Equipment Lab and Industry district
status: Current
document-kind: guide
scope: Windows evaluation of physical equipment, resources and installation contracts
canonical-for: [industry-equipment-lab]
last-reviewed: 2026-12-31
related-documents: [deckwalker.md, industry-journal.md, ../systems/actor-usables.md, ../systems/workbench-liquid-equipment.md, ../systems/workbench-actor-composition.md]
---

# Industry and Improvisation

For the infiltration mission and its own private launchers, see [Pressure District](pressure.md).

## Launch

Unzip the entire private evaluator to a writable directory. On Windows x64 with Vulkan, open **01 Industry.cmd**. Wait for **Breakable · live** and press **P**. **02 Equipment Lab.cmd** starts on the maintenance deck with a salvage kit. **03 Workbench.cmd** opens the ordinary editor. **04 Original Annex.cmd** preserves the earlier [Deckwalker](deckwalker.md) playground. Keep the new folder's **Profile** directory for local saves, presets and logs.

From source use Godot 4.7 with the pinned Windows libraries. Pass `--path godot --rendering-method forward_plus --rendering-driver vulkan --windowed --resolution 1440x900 -- --map=industry --desk --pilot-by-instance --lighting`. Substitute `--map=equipment-lab` to start in the west. Both starts are also under **Maps**. They are independent, editable derivatives of Greenglass. The previous evaluator and its user directory are separate.

## Playing

Start in Creative, with no required route. A switch within reach of the central spawn chooses which of two receivers gets the next Sand from the Stone Grinder. Watch the gauges or pause and open **Equipment → Machines**. West of the belt a suspended pallet and the salvage deck share a shaft with a dormant glass line. East of the mill a lower loop passes the wet pit and nursery. The well and lift join the older galleries. The glass shutter to the right of the mill holds loose Rust. Fire a Snap charge at the casing, bore through, reclaim the contents or climb over it. A hanger above supports a separate walkway.

| Default controls | Action |
|---|---|
| A/D, Space, Shift, C | Run, jump, slide or roll, brake or glide. Release Space early for a lower jump. |
| W/S, Down + Space | Climb, drop through marked decks. Hold toward a lip and Up to mantle. |
| Aim + G, Shift while gripping | Catch a reachable dropped tool or loose ObjectShard. Walk to push or pull. Up and Down move light loads. Brace for leverage. Release G to let go. |
| Backslash or A/B | Switch Arcade and Physical. **Deckwalker** also offers Original. |
| Backtick, pad Y or Transfer | Change pilots within 31 cells. On Pure Rope, aim at solid scenery, hold Space to cast and X to reel. Release Space to let go. Return alongside the runner to transfer back. |
| Mouse, M, Comma, Slash | Aim the wrist, use, cycle, alternate. Tap Alt alone for alternate. A mouse click still follows the editor tool. |
| N, U | Drop and recover the original mount. For a rack processor, press M and step clear. Return within eight cells to recover. |
| I | Toggle the local machine. Otherwise operate the targeted valve, nozzle, drain or pulse Metal. Aim and check the HUD before using. |
| Build menu, J, K, H | The menu on the right of the strip shows the selected machine kind. Place on clear support, pack the targeted machine, repair missing frame cells. A packed unit of the chosen kind is reused first. |
| 7 / 8 | Load or unload one matching cell at a hopper or persistent Water sentry. Check storage by ID in Machines. |
| R / 0 | Draw or return up to 16 cells of Water at an accessible nozzle. Away from it, R spends a Coal cell for up to 25 charge. |
| P, Again | Pause or resume. Again discards transient changes and rebuilds the saved or applied start. |

**Ctrl+Shift+D** opens runner settings and key bindings. **Ctrl+Shift+E** opens Equipment while paused or piloting the runner. Other live pilots keep their key combinations. With a pad, use the right stick for aim, its click for grip and left-stick click for refill. Use the machine menu or keyboard for individual service commands. Grip can use L instead of G. During Industry play its commands take precedence over overlapping editor shortcuts. Release held controls after changing focus, pausing or handing off. No function keys are needed.

At the Lab start, wait for the salt collar to dissolve, then grip and brace to move the timber spool. Try the Coal sifter at the west trough. To test the eastern nursery without a long walk, pause and set the Deckwalker spawn to **1459,737**. The lower switch is in reach from **964,733**. These are ordinary editable starts. Applying either rebuilds the World.

## Equipment Lab

Use **Deckwalker** to select the Afterimage runner on an older map. If needed, place one in Cast and apply the runner first. In Equipment, enable **Industry** and choose settings. **Apply + restart** discards transient play and builds from the edited start. **Done** closes without applying staged changes. **Save start** writes the editable map. **Test copy** runs a disposable copy of applied settings.

* **Heads** filters the 32 original identities by name, number or family. Select a rack button to inspect it. **Add** or **Remove** edits the six-place rack. **Equip first** moves a head to the front, replacing the last if full. Choose from 36 additional configurations, then edit the name and relevant fields. Switching the list selection alone does not equip a head. The schematic shows geometry at rack power. Actual wrist angle, contacts and native clearance decide what happens.
* **Original** clears that identity's overrides. **Save copy** duplicates a named configuration into a personal shelf of up to 64 entries. Choose a copy from Presets to edit it or delete the stored copy. **Copy** and **Paste** exchange a single versioned JSON head through the clipboard, limited to 4,096 bytes. Invalid imports leave the draft unchanged. Applied definitions travel in the map even on a computer without the shelf. Only one definition per original identity is active in a given start.
* **Resources** selects Creative, Finite or Legacy. The label at the top describes the live start. In Finite, toggle battery, material and processor limits separately. Set initial charge, capacity, passive recharge, storage per material and starting contents. Hover over supply to inspect live bins. A zero-stock deposition head needs a source. Give the player a collector or a stocked hopper.
* **Handling** changes grip reach, lifting and hauling limits, arm force, wet grip, assistance, shock and tool jamming. Optional payload knockback pushes an articulated rig at the struck part. Direct foreign hits can cost the runner one health point when health is enabled. Brief protection prevents repeated damage. The stock setting leaves this off.
* **Machines** edits independent installations, ports, stock, service life, recipes, links and device controls. The diagram follows the selected machine. Click a nearby frame to select it. Click empty space to set X and Y, then Add or Move. The upper kind chooser is for new machines. The numbered selector inspects a specific existing unit. A live row reflects the last accepted state before pausing. Move and Remove stage changes to a bound Metal frame with its definition. Select **Keep old Metal** to leave the original cells. Custom paint is protected.
* **Contracts** can keep the current Course, clear it for free exploration or replace it with a single regional job. Use **Course** for custom regions and multiple steps. Presets use the chosen frame’s footprint. A custom region accepts any matching machine.

## Building a line

1. Pause on a floor, use **PAINT → Select** to mark the centre two cells above it and open **Equipment → Machines → From Paint**. Add a hopper, a Stone Grinder six cells to its right and another hopper six cells farther along. A frame needs 5 × 3 cells, or 9 × 3 for a conveyor. Bind Existing metal only over solid Metal. Otherwise leave the footprint empty. Keep solid Play under the middle and keep the ports clear.
2. Set the first hopper to Send with a few Stone cells and the last to Fill with Sand. The default ports at −3,+1 and +3,+1 share a real cell on a level floor. Choose Persistent for long service. Finite follows the original 16 batches and 45 seconds, or 12 pulses for Firewarden. Extended multiplies both by four. Stocked installation recipes always need their inputs. Persistent Firewarden uses stored Water.
3. Add a switch and choose its ID as a requirement on the first hopper. Choose All on, Any on or All off for up to two sources. Disconnected controls stop work even for All off. Try the same branch with a sensor on a Signal Lamp. A switch or sensor can also drive a Water panel device. In the district the lower Moist Cell, Synaptech trace and Signal Lamp activate hopper 23. Its input pulse comes from a physical drop at the sensing pad.
4. Apply and play. The small gauge shows hopper fill. Green signals and amber active units show the state of the last accepted turn. A damaged or unsupported unit needs its actual frame and support restored. Empty a blocked outlet or clear debris before repairing. Moving or salvaging an installation can leave the rest of a linked line waiting. A drop caught in the output can obstruct the next one.

The district includes a selector for two Sand receivers, a dormant Glass → Sand → Concrete line using a custom finisher recipe and a wet service area gated by native Water. Try a production contract on the lower finisher, a supply contract on the Metal store or a repair or placement contract by the conveyor. Automatic production counts if a fresh batch completes in the chosen region after the job begins. Loading requires a real accepted transfer. The service job accepts a new placement or a successful repair. No job is mandatory.

### What persists

Setup v2 retains its optional Deckwalker v1 block. Industry v1 is nested under that block. Its absence preserves the old controls and mount behaviour. Creative is the default when first adding Industry. Choose Legacy and clear head overrides for original battery, sink and mounted processor settings. Clearing Industry on Apply removes these additions. Keep a separate copy before changing an older map.

The editable start records the runner, rack, machine plan and starting stock. It excludes live body positions, grip targets, inventory changes, transient machines, charge, cooldowns and Course progress. A checkpoint heals and records a split. **Again** rebuilds from the authored start. Saving never rewinds an arbitrary live simulation. Use **Again** before changing the cast or settings that rebuild the physical owner while keeping cells. This prevents a fresh inventory from appearing in a spent World. Reassign installation steps in Course to Current pilot before changing runners. Clear those steps before removing Industry.

**Collect** retains an eligible removed cell if there is room. **Sink** explicitly discards it. Water bins track integer quantity including overfill. Other bins count cell slots. Emission initializes ordinary material state. Heat, motion, logic and biological history do not travel as stock. Recipes use authored slots. A free tool still needs a clear muzzle and a working machine still needs its inputs. Machines stay anchored until packed. A loose fragment from a broken frame is salvage, without a running processor on the fragment.

## Qualification

The [engineering journal](industry-journal.md) records experiments and corrections. See the [actor controls](../systems/workbench-actor-composition.md), [equipment accounting](../systems/actor-usables.md) and [installation contract](../systems/workbench-liquid-equipment.md) for the owner boundaries. The original [Deckwalker guide](deckwalker.md) retains the first evaluator's results.

Use `./tools/deckwalker/test.ps1 -Engine <pinned-console>` on Windows. The Windows workflow verifies the pins before running the same controls with a 25-minute job limit. Run `res://tests/test_industry_play.gd`, `res://tests/test_industry_service_district.gd` `res://tests/test_industry_breach_district.gd` and `res://tests/test_industry_grip_district.gd` with the launch flags above and `--max-fps 60`. The latter also has a separate Equipment Lab case. Run `res://tests/probe_industry_turns.gd` twice, adding `--retained` after the separator on the second run. This removes the optional Industry block on the same terrain. Input history and the resulting work can diverge.

Build privately with `python tools/deckwalker/package.py --industry <new-folder> <pinned-engine-directory>`. This stages the committed Windows sources, the three checked LFS objects, notices, launchers and a SHA-256 manifest. It leaves the earlier evaluator intact.
