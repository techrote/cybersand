# Mechanical and environmental integration seams

**Static handover only.** The material candidate remains frozen at `6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b`, native `e8d49d56440cbfc90f92df480559a403ac2ebcfd`, and Draft/HOLD. No Rapier, ObjectShard, vehicle or Web integration was imported or qualified here. The companion JSON preserves immutable source excerpts, complete relevant headers, changed-file inventories and reviewed patches.

| Programme | Reviewed source | Scope |
|---|---|---|
| Selected material | `6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b` | Native digest `4a29eeedd4c8d3cb5bc0295d5e930d333d6425eac4ef4e803cac48cafad8719c` |
| Rapier #863 | `ec3755372b78ab6929c86492b8e2a9eeeb3cfe52` | Bridge ownership, masks and overlap |
| ObjectShard #851 | `7d8dee034ef3411e3a45638b2c6488ed09273e9b` | Mutation, composition, lifecycle and owner fencing |

Both donors were open Drafts based on accepted main `7b991938a2b66e3d82e062873eac654eada02282`. Heads were rechecked unchanged after patch retrieval. This supplements [the frozen #815/#800 review](../native-convergence-seams.md), without claiming execution of a combined candidate.

## Masks and contact authority

The #863 inventory changes no native/src or native/include files; its one native change is a pressure-capacity test. The bridge retains clear/set transient-mask APIs. Overlap reconciliation reads stored material, leaves hard surfaces to their collider route, refuses nonmovable descriptors, and uses World::relocate_stored_cell for eligible matter. New impulse moments and body high-water observations do not create a botanical mutation API.

In the selected material source, mask changes wake cells and invalidate radius-one botanical certificates through wake_cell_neighborhood. Relocation uses the established material/state/resource-preserving native move path. Retaining these paths is an integration requirement, not proof that an unbuilt combined bridge already works.

The #851 composer validates sorted inputs, bounds, capacity, body domains and overlap before changing occupancy. Successful composition uses the same clear/set APIs. Receipts bind World lifetime token, completed tick and composition revision; partial publication quarantines the owner. Preserve both receipt fencing and botanical invalidation. Directly copying a body-ID plane would bypass the reviewed route. Do not advance native ticks during partial clear/raster/publication.

Sources: [Rapier bridge](https://github.com/techrote/cybersand/blob/ec3755372b78ab6929c86492b8e2a9eeeb3cfe52/godot/native_extension/cyber_native_cell_world.cpp), [ObjectShard World](https://github.com/techrote/cybersand/blob/7d8dee034ef3411e3a45638b2c6488ed09273e9b/native/src/world.cpp), [selected material World](https://github.com/techrote/cybersand/blob/6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b/native/src/world.cpp).

## Independent journals and temporal wake

ObjectShard's opt-in journal is bounded to at most 1024 by 1024 coordinates. It tracks general payload revisions and a separate topology-class queue. Serial dirty publication and merged worker effects feed it. The topology queue deliberately excludes changes irrelevant to admitted structural topology. Neither that queue nor its bounded coverage replaces botanical invalidation: same-material nutrient/state edits, temperature, masks, coverage, support, aquatic contacts and bulk Wave writes remain significant.

Keep both observers at shared mutation/merge callsites. Packed certificate clearing stays on the existing owner/coordinator paths; the journal's worker rules do not prove safety for overlapping neighboring cache-bit writes. Conservative extra invalidation can cost time, but suppressing an affected evaluation is a correctness defect.

ObjectShard adds pending Acid wake for mutable masked targets. The cumulative material source already has reviewed MoltenGlass countdown and other temporal deadlines in the same function. Preserve both, including pair-reaction precedence and loop exit conditions. New deadlines must use the scheduling helper that invalidates the resting-metadata certificate. Replacing the whole function with either donor's version discards the other's behavior.

The shared material_lifecycle header retains coordinate/tick random streams and explicit byte narrowing for authored wide Fire, Smoke and Acid values. It introduces no general thermodynamics. The 198-slot catalogue, invalid ID10, capability/appearance contracts and full 16-bit botanical state remain protected.

Sources: [mutation journal](https://github.com/techrote/cybersand/blob/7d8dee034ef3411e3a45638b2c6488ed09273e9b/native/include/cybersand/object_shard_mutation.hpp), [lifecycle decisions](https://github.com/techrote/cybersand/blob/7d8dee034ef3411e3a45638b2c6488ed09273e9b/native/include/cybersand/material_lifecycle.hpp).

## Moving flora and retirement remain explicit boundaries

ObjectShard explicitly admits fourteen structural materials: Wood, Wall, RedBrick, Concrete, GraniteBlock, IndustrialBrick, ReinforcedConcrete, SteelPlate, PaintedSteel, CorrugatedSteel, SteelGrating, CeramicTile, ChemicalGlass and DarkGlass. Products are Fire/Smoke; cargo is Sand. Botanical IDs are absent. Its storage implementation also guards against silently adding kernels or reactions to the admitted inert materials. A Solid descriptor or hard-surface appearance must not become implicit permission to capture living tissue.

The payload retains material identity, 16-bit state_a, 8-bit state_b and signed temperature. Preserve exclusive ownership and finite debit/credit accounting. General tree felling, crushing, uprooting and moving biological lifecycles remain separate work; do not expand the whitelist for convenience.

The mutable adapter checks owner thread before World/coordinator reads, then World address, session/incarnation and body/material/geometry/pose revisions. Release requires both empty owned material and acknowledged body retirement; a draining product-only owner still holds resources. Replacement must drain operations, retire dependent owners, then retire chunk-owned botanical metadata. Certificates and borrowed journal spans must not survive into a replacement World. Prepared installation starts with empty derived state or explicitly invalidates written neighborhoods.

Sources: [payload and admission](https://github.com/techrote/cybersand/blob/7d8dee034ef3411e3a45638b2c6488ed09273e9b/native/include/cybersand/object_shard.hpp), [inert storage guard](https://github.com/techrote/cybersand/blob/7d8dee034ef3411e3a45638b2c6488ed09273e9b/native/src/object_shard.cpp), [mutable owner adapter](https://github.com/techrote/cybersand/blob/7d8dee034ef3411e3a45638b2c6488ed09273e9b/native/include/cybersand/object_shard_m4_mutable_adapter.hpp).

## Required witnesses on an eventual combined source

| Shared seam | Required actual comparison |
|---|---|
| Moving masks | Warm certificates, move/unmask/reraster bodies and compare literal reevaluation, tuples, saves and work across chunk edges/negative coordinates; include rejected overlap and duplicate compositions. |
| Support and resources | Remove support, edit donor credit without changing material ID, alter coverage/temperature, and repeat damage/wake/return-to-rest without free nutrients. |
| Workers and cache ownership | Execute actual 1/2/4/6-worker trajectories, aligned packing, unaligned byte fallback, same-job invalidation, allocation refusal and all three certificate oracles. |
| Temporal chemistry | Preserve cumulative quality tests, Acid mutable-mask opportunities, MoltenGlass/Ice deadlines and single-consumption Fire/Lava/Acid boundary controls. |
| Replacement and retirement | Exercise held-owner refusals, stale tickets, failed preparation, repeated World replacement and optional-allocation refusal; distinguish allocator retention from live resources. |
| Large Worlds and downstream platforms | Preserve the 8,388,608-cell envelope and existing bounds; measure journal/cache/storage residency separately. Machinery uses owner-controlled edits. WASM compiler/exception/threading and browser-memory qualification remain unexecuted. |

Existing mutation, prepared/persistence, allocation and native trajectory witnesses are useful apparatus. They must execute on the actual combined source before compatibility is claimed. Source-specific predecessor runtimes or captures cannot be relabelled as the future build.

## Evidence boundary

This publication is immutable source review only. A separate header-only catalogue/admission probe completed locally before executor unavailability, but its detailed receipt is presently inaccessible and is not included as qualification here. New local c9 outlined-cache semantic receipts are also distinct from already-public source-bound evidence. Neither limitation changes the frozen candidate or permits production admission.
