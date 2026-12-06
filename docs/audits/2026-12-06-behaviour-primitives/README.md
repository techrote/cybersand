# Composable material behaviour primitives: prototype record, 2026-12-06

Status: **experimental and opt-in.** No profiles are installed by default, so every existing rule, fixture and determinism check is unchanged.

The owner asked for this ahead of a material-addition pass that will include many "active" materials, such as nanobots and synth-insects. The goal is engine mechanisms, not finished materials. New materials should compose a small set of reusable primitives instead of each needing a hand-written kernel. Their interactions should be expressed against material **classes**, so adding a material does not need a pairwise rule for every other material.

This PR deliberately contains no new materials, shaders or Godot wiring. Those are integration work, left to the material-addition pass.

## Source
- Header: `native/include/cybersand/behaviours.hpp`. It holds `BehaviourProfile`, `MaterialSet` and `MaterialClass`, the primitive bits, and the per-cell state layout.
- Implementation: `native/src/world_behaviours.inc`, included by `world.cpp`. It holds `World::set_behaviour_profiles` and `World::update_behaviours`.
- Hooks:
  - `World::update_cell` runs a profiled material's primitives **instead of** its rule kernel.
  - `World::rule_is_active` keeps profiled materials scheduled.
- Tests: `native/tests/test_world.cpp`, the five `behaviour …` cases. The core suite passes 198 tests on Windows with LLVM-MinGW clang 23.1.0, -O1.

## How a material uses it
A `BehaviourProfile` row names a material, the primitive bits it uses, and the parameters for each primitive.

Roles such as `food`, `attract`, `repel`, `deposit_at`, `signal_trigger` and `signal_target` are `MaterialSet`s. A set matches explicit materials and/or whole classes: hot (Fire, Lava, Spark, MoltenGlass), liquid, powder, solid, gas, agent and combustible.

For example, "flee anything hot" is `repel.add_classes(kClassHot)`. It keeps working for every hot material added later.

`World::set_behaviour_profiles(rows, n)` installs up to 16 rows at once. It refuses, and changes nothing, if:
- a material appears twice;
- a row's material is Empty;
- a row combines Signal and Lattice, which both own `state_b`.

## Primitives

| Primitive | Mechanism | Bounded work per update |
|---|---|---|
| **Lattice** | Support distance in `state_b`:<br>• 0 when resting on a non-lattice cell;<br>• the cell below's value when standing on lattice;<br>• otherwise 1 + the best side or top neighbour.<br>Cells beyond `span` fall. A cluster without ground counts upwards until it passes `span` and falls, so nothing floats. Diagonal beams fall too, which fixes the "floating plank" seen in the ENDAMPEN cohesion test. Towers on ground stand at any height; cantilevers reach `span` cells. | 4 reads |
| **Signal** | Excitable medium: rest, then excited, then refractory. An excited cell holds one of two values by tick parity for two ticks. A resting neighbour therefore reads "excited last tick" whatever the scan order, so pulses travel **exactly one cell per tick in every direction**. There is no scan-order streaking or skipping, which would read as strobing.<br>Triggers: any `signal_trigger` member touching the cell.<br>Output: an excited cell converts a touching `signal_target` member into `signal_product`, for example a fuse lighting Gunpowder. | 4 reads + 1 write |
| **Wander** | Persistent heading with a random turn 1 update in 2^`turn_chance_log2`. | — |
| **Seek** | `probes` random samples in the square of radius `sense_radius`. On a `repel` hit it turns away, and on an `attract` hit it turns toward the target along the dominant axis. A hit skips that update's random turn. | `probes` reads |
| **Align** | Adopt the majority heading of same-material neighbours (flocking bands). | 8 reads |
| **Carry** | Pick up one grain of `carry`. Put it down beside a `deposit_at` member, in an empty cell that rests on something. A pickup or drop uses that update's move. Grains are conserved: the test checks grains on the ground plus grains carried, every tick. | 4–8 reads |
| **Metabolise** | Eat a touching `food` member, which becomes `food_waste`, and gain `food_energy`. Lose 1 energy 1 update in 2^`starve_chance_log2`; at 0 the agent becomes `remains`. | 4 reads |
| **Replicate** | At `replicate_energy`, write a child into an empty 4-neighbour. The parent and child split the energy, and the child takes the opposite heading. | 4 reads |

**Agent movement:**
- **Crawlers** (the default) need a non-empty 4-neighbour. Without one they fall. They can step up a one-cell ledge.
- **Fliers** ignore gravity and surfaces.
- **Pace:** moves happen 1 update in 2^`move_chance_log2`.
- **Blocked:** an agent turns the same way each time (wall-following) instead of flip-flopping.

**Bounded growth:** replication costs energy and energy comes only from food, so a colony is bounded by its food and then starves (tested). There is deliberately no global population counter. Other rules can destroy cells without telling the counter, so it would drift.

**Live re-check:** every write that creates or consumes material first re-checks the live cell with `get()`. The kernel read cursor can lag a cell another agent changed this tick.

## Per-cell state of a profiled material
| Bits | Use |
|---|---|
| `state_a` 0–7 | energy (Metabolise, Replicate) |
| `state_a` 8–9 | heading: +x, +y, −x, −y |
| `state_a` 10 | carrying |
| `state_a` 11 | blocked last move (wall-following direction) |
| `state_b` | Signal phase, or Lattice support distance |

## Flicker and strobing mitigations (by design)
- **Signal:** the two-tick parity scheme gives isotropic, one-cell-per-tick pulses. Excited cells stay lit for two ticks, so a pulse is never a single-frame flash.
- **Agents:**
  - The `move_chance_log2` cadence and heading persistence stop jitter from moving every tick.
  - Wall-following stops oscillation at obstacles.
  - Pickups and drops do not also move.
- **Lattice:** there is no slide jitter, because held cells do not move at all.
- **Presentation (recommended for the integrator):** add active materials to `is_temporally_smoothed_material` in `material_palette.gdshader`, so moving agents cross-fade instead of popping.

## Provisional active materials (second round)
Four new material IDs, 132-135 (twelve more in later rounds, below), with flat colours and no art: `NaniteSwarm`, `SynthAnt`, `FuseWire` and `ScaffoldFoam`. Their profiles live in `native/include/cybersand/active_materials.hpp`.
- **Workbench:** launch with `--active-materials`. The GDExtension installs the profiles on the simulation thread before the next tick (`CyberNativeCellWorld.set_active_materials_enabled`). Without the flag the materials are inert placeholders.
- **Brush list:** all four appear (checked on 2026-12-06 by probing `native_materials()` in the project copy). The Workbench launches cleanly, windowed, with gl_compatibility.

| Material | Profile | Tested behaviour |
|---|---|---|
| Nanite swarm | flies; Wander + Seek (attract Metal, repel hot) + Align | at least half of 40 nanites reach a Metal block about 40 cells away within 600 ticks; none lost |
| Synth-ant | crawls; Wander + Seek (repel hot and liquid) + Carry (Sand; strays only, builds onto Sand) | 38 scattered Sand grains: 0 clumped before, all 38 clumped after 3,000 ticks |
| Fuse wire | Signal (trigger hot class; target Gunpowder and combustibles, product Fire; refractory 6) | Lava at one end lights Gunpowder 41 cells away; the wire is not consumed |
| Scaffold foam | Lattice, span 6 | a cantilever from a post holds exactly post + 6 cells |

### Third round: four more (IDs 136-139)

| Material | Profile | Tested behaviour |
|---|---|---|
| Rust mite | crawls; Wander + Seek (attract Rust, repel hot) + Metabolise (Rust becomes Metal) + Replicate | from one mite on an 8×8 Rust heap: peak 4 mites, 17 Metal restored, then the colony starved with 47 Rust left (it never found it) |
| Firefighter drone | flies; Wander + Seek (attract hot class, radius 16) + Metabolise (Fire becomes Smoke; starves to Dust) | gains energy by snuffing a touching Fire within 8 ticks |
| Tripwire gel | Signal (trigger agent class; target Gunpowder and combustibles, product Fire; refractory 10) | a synth-ant touching one end lights Gunpowder 31 cells away; with no agent, nothing fires |
| Brine coral | Lattice (span 3) + Metabolise (drinks Brine) + Replicate into Brine; starves to Sand | from one seed in a 40×20 Brine pool: a 234-cell reef after 3,000 ticks, and the pool drunk dry |

The definition's `initial_state_a` is the starting energy of a painted metabolising material: 120 for the mite and coral, 200 for the drone.

### Fourth round: circuit materials (IDs 140-143)
Owner direction: Tripwire gel and Fuse wire, with the ants and mites, are the roots of a "computational matter" system. Complementary materials are wanted, without fixing that system's scope yet.

**Signal coupling (primitive change).** A `signal_trigger` or `signal_enable` member that is itself a Signal material counts only while it was excited last tick, using the same parity rule. Any other member counts by presence.
- Pulses therefore cross between circuit materials at one cell per tick.
- `active_materials.hpp` gives every circuit material the shared `signal_materials()` set.
- Also new: `autofire_period` (clock), `signal_enable` (gating) and `replicate_into_empty`.

| Material | Profile | Tested behaviour |
|---|---|---|
| Pulsar moss | Signal; self-fires every 60 ticks; triggered by circuit materials | drives a 21-cell fuse wire into Gunpowder with no heat |
| Hive comb | Signal; self-fires every 240 ticks; each pulse hatches synth-ants into empty cells beside it | a 4-cell comb hatches ants within 250 ticks |
| Gate wax | Signal; relays pulses only while each gate cell touches Metal or a creature | fuse, then a 2-cell gate, then fuse: Gunpowder is lit only when Metal keys the gate |
| Mycelium | Signal + Metabolise (Wood becomes Mycelium); starves slowly to Dust | digests a 30×6 Wood log into a 180-cell conductive network, never growing into air |

Mycelium design note: eating Wood into Dust plus Replicate was tried first. It ate its own growth medium and stalled at 2-6 cells. Digesting Wood directly into more Mycelium spreads through the whole log.

### Fifth round: completing the initial collection (IDs 144-147)
Primitive change: roles never target the material itself. `find_touching` and Seek skip same-material cells, so a predator whose food is "any agent" is not cannibalistic; same-material signal relay is handled separately. The profile table is now full: 16 of `kMaxBehaviourProfiles`.

| Material | Profile | Tested behaviour |
|---|---|---|
| Hunter wasp | flies; Wander + Seek (attract agent class, repel hot) + Metabolise (eats any other creature) + Replicate; starves to Dust | 2 wasps among 15 synth-ants: the wasps peaked at 4 and the ants fell to 8 in 3,000 ticks |
| Wet-sense moss | Signal triggered by any liquid (or circuit) | Water at one end fires fuse wire into Gunpowder; Stone there does not |
| Extruder node | Signal; each pulse extrudes Scaffold foam into empty neighbours | pulsar moss → extruder builds foam |
| Arc coil | Signal; each pulse throws Sparks into empty neighbours | pulsar moss → arc coil → one-cell gap → fuse wire → Gunpowder lit |

### Sixth round: self-clumping powders (IDs 148-151)
**New `Clump` primitive.** It runs alone and owns `state_b` bit 0. Its options:
- reach-based hold over gaps, where a grain may rest on a same grain, so staircases support each other;
- rare crumble, up to 1 in 2^14;
- reduced sliding;
- `clump_any`, which sticks to walls and ceilings;
- `gather_radius`, where loose resting grains creep toward each other;
- `clump_freeze`, for diffusion-limited aggregation.

Bound grains on a surface do not slide; otherwise beams slipped apart diagonally. `kMaxBehaviourProfiles` was raised to 24, and 20 are used.

The Clump materials are declared movable `Solid`. As `Powder`, staircase beams still collapsed in a test, but the cause turned out to be crumble cascades, so the state choice is precautionary.

| Material | Profile | Tested behaviour |
|---|---|---|
| Cling sand | reach 2, crumble 1/16384, slide 1/16 | a 2-thick diagonal beam of 40 grains rising from the floor stands for 200 ticks; a lone floating grain falls. This preserves the owner-liked ENDAMPEN "slowly crumbling diagonal beam" behaviour as its own material, separately from wet Sand. |
| Magnet grit | reach 1, gather radius 12 | 37 isolated grains on the floor: 4 isolated after 2,000 ticks. Two painted 4×4 lumps 8 cells apart close the gap to 0 within 1,500 ticks. |
| Tar pellet | `clump_any`, crumble 1/1024 | sticks to a wall side and to a ceiling for 100 ticks |
| Frost bloom | DLA freeze | 12 waves of 14 jittering grains grow a frozen tree 25 cells tall |

**Owner feedback fix (magnet grit "just sits static").** Three causes:
- The hold-in-place rule for grains bound to neighbours ran before gathering, so any grain with a neighbour never moved.
- Gathering only considered complete loners.
- It only sensed grit on the same row.

Now:
- Gathering grains skip that hold-in-place rule.
- Edge grains with fewer than three neighbours also gather.
- Two probes per update cover the surrounding square.
- A grain moves only to close a real gap: the next cell that way must be empty, so its own lump behind it does not count.

Tuning note: one crumbling grain drops every grain it supported, so beam crumble must be much rarer than per-grain intuition suggests. 1 in 2048 collapsed half a 40-grain beam within 200 ticks.

### Seventh round: plant-like growers (IDs 152-159)
Owner request: eight "plantlike" protomaterials on a theme similar to Frost bloom.

**New `Grow` primitive.** It runs alone.
- A tip is a cell with `state_b` > 0, its remaining length. Painted seeds start with the definition's `initial_state_b`.
- A tip grows one cell in a weighted random direction (`grow_weights`, ordered +x, down, −x, up). The child inherits length − 1, and the parent becomes inert stem, which sleeps.
- Options:
  - `branch_chance_log2`: a second child;
  - `crowd_max`: limits same-material cells around a new cell, ignoring the tip's own stem, which gives fractal spacing;
  - `grow_hug`: the new cell must touch a surface;
  - `grow_into` / `grow_into_empty`: the growth medium. Water is rejected (ledger).
- A tip with no open weighted direction goes **dormant**: it stops being scheduled and sleeps, and resumes when a neighbouring change wakes its block. Owner feedback: the first version retired a tip after 16 misses, so kelp or roots painted before their Brine or Sand arrived never grew. A regression now seeds both on a bare floor, adds the medium 300 ticks later, and checks they grow (34 kelp and 18 root cells).
- Growers are dense (5,000), so powders and liquids cannot density-swap them out of place. Sand was pushing roots back up.
- `kMaxBehaviourProfiles` is now 32, with 28 used.

| Material | Profile (weights +x, down, −x, up; branch) | Tested behaviour (1,500 ticks, one seed) |
|---|---|---|
| Vine creeper | 3,1,3,4; branch 1/16; must touch a surface | climbs a wall: 107 cells, 50 high |
| Bramble tree | 2,0,2,6; branch 1/4 | 118-cell tree, 22 high |
| Root tendril | 1,5,1,0; branch 1/8; only into Sand or Dust | 38 cells, reaching the bottom of a 20-deep Sand bed and never leaving it |
| Brine kelp | 1,0,1,8; branch 1/32; only into Brine | 45 cells, topping out exactly at the Brine surface |
| Lichen crust | 4,1,4,1; branch 1/4; must touch a surface; crowd 1 | 89-cell crust |
| Quartz needle | 1,0,1,12; branch 1/16 | 45 cells, 27 high |
| Stalactite | down only; no branch | hangs down from a ceiling seed (at least 10 cells) |
| Mold bloom | 1,1,1,1; branch 1/2; crowd 1; length 10 | 17-cell rosette |

Design note: the first crowding rule counted the tip's own stem, so after one sideways step the old stem sat diagonal and blocked every turn. Roots crept sideways only (7 cells). Ignoring cells touching the tip fixed it.

### Eighth round: second plant set (IDs 160-167)
**New Grow options:**
- `late_below` / `late_weights`: the direction bias changes for a branch's final cells, for example up and then droop.
- `grow_end`: the last cell of a branch becomes another material, such as fruit or buds.
- `hug_set`: hugging counts only those surfaces.

**Behaviour table storage.** `kMaxBehaviourProfiles` is 40, and 36 are used. Profiles are now heap-owned: `std::vector`, assigned only in `set_behaviour_profiles`, never during a tick, and an allocation failure keeps the previous set. Inline storage had pushed `sizeof(World)` past the 64 KiB stack-footprint guard (66,912 bytes).

`Bamboo` already exists as a building material, so the fast straight grower is named **Shoot reed**.

| Material | Profile | Tested behaviour (one seed) |
|---|---|---|
| Weeping willow | up (2,0,2,6), then its last 20 cells droop (2,5,2,0); branch 1/8 | 82 cells |
| Firework bloom | up, branching 1/2; branch tips are Gunpowder buds | grows Gunpowder buds |
| Magma vine | only into Lava | 63 cells within 600 ticks in a Lava pool |
| Strangler fig | only into Wood | 141 cells, staying inside the Wood block |
| Frost fern | hugs Ice only | 40 cells along an Ice wall |
| Seed-pod tree | branch tips are game Seeds (which sprout Plant) | Seeds or Plant appear |
| Shoot reed | straight up every update, unbranched, length 70 | reaches 70 cells high |
| Sea fan | fan (4,0,4,3), only into Brine | 144 cells, within the pool |

### Ninth round: third plant set (IDs 168-171, existing Grow options only)
| Material | Profile | Tested (one seed, 1,500 ticks) |
|---|---|---|
| Hanging ivy | 1,4,1,0; branch 1/8; seeded on a ceiling | 83 cells, draping down |
| Cactus | 1,0,1,8; branch 1/16; length 18 | 19 cells |
| Dune grass | 1,0,1,6; branch 1/4; length 10 | 11-cell tuft. Owner feedback: the first version hugged Sand only, so blades stopped after 1-2 cells once they left the Sand. |
| Mushroom | straight up, then the last 12 cells spread and droop (3,2,3,0; branch 1/2); length 26 | 80 cells, with 55 cap cells drooping below the cap top. Owner feedback: the flat cap should be a dome or downward fan. |

The profile table is now full: 40 of 40.

**Collection summary:** 40 provisional materials, IDs 132-171 (the Clump powders and Grow plants are listed above):
- **Creatures:** nanite swarm, synth-ant, rust mite, firefighter drone, hunter wasp.
- **Structure:** scaffold foam, brine coral.
- **Circuits:** fuse wire, tripwire gel, pulsar moss, gate wax, wet-sense moss, arc coil.
- **Circuit effectors:** hive comb, extruder node.
- **Living wire:** mycelium.

**Primitive changes in this round:**
- `replicate_into` lets static colonies grow into a liquid.
- Metabolising and replicating cells now stay scheduled while settled. A settled coral otherwise slept and never ate; cost scales with living cells.
- **Water guard:** `set_behaviour_profiles` now rejects rows that would create or destroy Water. The first coral design turned Brine into Water, and the quantity ledger correctly aborted with "unclassified Water conversion". A Salt-crust waste was also tried, but it walled the coral in.

**Primitive changes made while building these:**
- **Seek** now samples random offsets in a square, not along axes. Targets off-axis were missed, and nanites barely found Metal.
- **Carry** gained `pickup_max_neighbours`. Synth-ants take only isolated grains and drop beside existing Sand; this is the classic clustering rule. Before this, ants re-took grains from heaps and nothing clumped.
- **Live re-checks** also guard pickups and drops.

**Tests that hard-coded 132 materials** were updated:
- descriptor extent;
- reserved-ID probes (now 136);
- the building-material catalogue loop, now bounded by the new `kLastBuildingMaterial`.

**Integration blocker (for Codex; intentionally not done here).** Adding material IDs changes the material catalogue identity, so these LCB oracle checks fail until the additions are registered:
- `LCB-001 liquid policy identity matches source`: the embedded `catalogue_digest` is stale.

A trial regeneration on 2026-12-06 was reverted. The chain was `tools/lcb/derive_capability_matrix.py`, then `policy_contract.py` (its hypothetical out-of-catalogue ID 132 must become 136), then `native_policy_artifacts.py`, `inertial_parameter_contract.py`, `water_normalization_contract.py`, `physics_contracts.py` and `liquid_run_receipt_contract.py --write`. Two things came out of it:
- `LCB-001 native run receipt identity` still differed from its frozen byte oracle after regeneration.
- Several of these are retained evidence oracles, and AGENTS.md forbids rewriting historical hashes.

The correct registration procedure for new materials belongs to the material-addition pass. The material catalogue (`materials/catalogue/catalogue.json` and its generated shadow) also needs entries.

With that check failing first, the native runner stops there. The behaviour and active-material cases run before it and all pass.

## Example recipes for the material pass
Each is one profile row plus a material definition, appearance and catalogue entry.
- **Nanite swarm:** Wander + Seek (`attract` Metal, `repel` hot) + Align, flying, `move_chance_log2` 1.
- **Grey-goo-safe nanite colony:** Metabolise (food Metal, waste Rust) + Replicate + Wander. Bounded by available Metal; starved units become Dust.
- **Synth-ants:** Wander + Carry (carry Sand, deposit_at Sand) on surfaces. Gives emergent mound-building from scattered grains.
- **Termite bots:** Metabolise (food Wood, waste Empty) + Wander. Tunnels through Wood, starves without it.
- **Fuse or nerve wire:** Signal (trigger the hot class or Spark; target Gunpowder, product Fire). Also suits detonation chains and "the swarm wakes up" triggers.
- **Self-assembling scaffold:** Lattice with span 4–8. Bridges and cantilevers that never float.
- **Fire-fleeing swarm:** Wander + Seek (`repel` hot class) + Align.
- **Repair nanites:** Metabolise (food Rust, waste Metal). They turn Rust back into Metal while fed. Nothing else is needed.

## Not yet (candidates for further primitives)
- **Pheromone/trail field:** agents leave a short-lived marker that others Seek, giving ant trails. It needs a marker material or a sparse side field.
- **Dry-sensitive:** dangerous when dry. It fits the ENDAMPEN absorption table (draft PR #955) as a reverse-quench mechanism.
- **Signal-driven agents:** pulses switch agents between Wander and Seek modes, or trigger Replicate.
- **Timers, phase-change and swelling:** swelling would consume real liquid quantity, which needs quantity-ledger accounting.
- **Mixed Signal and Lattice:** today they cannot share `state_b`. A future layout could pack a 4-bit support distance and a 4-bit phase.

## Integration notes
- **Agent edges:** agents can walk off the reserved simulation region and vanish, like any moved cell. The tests use a closed box.
- **Mite as a stand-in:** the tests use Mite and Paste only as stand-in materials. Profiling a legacy material replaces its kernel, so production rows should use new materials.
- **Profile owner:** profiles are World runtime configuration. A level or preset will need an owner: catalogue data, the GDExtension adapter and save/replay.
- **Determinism:** all randomness is `deterministic_random(x, y, tick, stream)`. Behaviour depends on scan order no more than existing kernels do.
- **Catalogue:** expect material catalogue and documentation-index updates when real materials are added.
