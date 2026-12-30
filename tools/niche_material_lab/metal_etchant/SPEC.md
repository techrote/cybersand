# 002 · Metal Etchant

**State:** draft research only. A disposable native patch and actual headless World/attached ObjectShard witness, not a live catalogue slot, Workbench tool, renderer, authored map or release. This is a fictional game material, not a model of real chemical processes.

**Gameplay niche:** remove selected uncoated metallic supports, grids and panels from a composite structure without consuming the surrounding stone, walls, timber, glass or protected machinery. A controlled release of a small metal floor or grate can drop a charge into a factory receiver; a selective spill can leave tiled rooms intact while exposed steel fails. Use the existing broad Acid when the desired outcome is indiscriminate erosion. An enclosure with selective etchant on one side and standard Acid on the other could expose the difference in actual Workbench. No real-world material inference from these game-only categories.

## Why not the existing catalogue?

Source pin: [b88087d4](https://github.com/techrote/cybersand/tree/b88087d4df22c6daab168fd792b719ea83fff077), the same native baseline as the first independent foam experiment. The runtime material array contains 329 slots through SentryTripped 328, ID10 invalid. [material.hpp](https://github.com/techrote/cybersand/blob/b88087d4df22c6daab168fd792b719ea83fff077/native/include/cybersand/material.hpp) defines ordinary Acid12 as a downward, movable, density1050 CellularYield liquid, initial A255, B0, viscosity64. No second Acid kernel material or selective equivalent exists in that array. Rust Lichen, chemical glass, glazed lining, Soda Ash and enamel stock serve different roles.

- [material_lifecycle.hpp](https://github.com/techrote/cybersand/blob/b88087d4df22c6daab168fd792b719ea83fff077/native/include/cybersand/material_lifecycle.hpp) gives ordinary Acid broad eligibility, with explicit exclusions (Wall, Empty, Acid, Glazed Lining, Chemical Glass, Enamel Steel, Gold Leaf). Resistant masonry/steel receive staged or slower bites; other stock gets 24-unit bites by default. Broadness isn't reducible to density or viscosity. Existing pair precedence separately covers examples such as Metal, Marble, Chalk, Zinc Sheet and Bare Iron, with authored products ([interaction_rules.hpp](https://github.com/techrote/cybersand/blob/b88087d4df22c6daab168fd792b719ea83fff077/native/include/cybersand/interaction_rules.hpp)).
- The [actual World Acid kernel](https://github.com/techrote/cybersand/blob/b88087d4df22c6daab168fd792b719ea83fff077/native/src/world_base_kernels.inc) attempts ordinary downward/lateral motion before a bounded contact sample; retries are scheduled by [World's pending reaction wake](https://github.com/techrote/cybersand/blob/b88087d4df22c6daab168fd792b719ea83fff077/native/src/world.cpp). Merely creating a differently coloured descriptor with RuleKernel::Acid would retain the broad law, incorrectly return stock Acid from accepted bites, and miss masked owners' source admission.
- The [attached ObjectShard coordinator](https://github.com/techrote/cybersand/blob/b88087d4df22c6daab168fd792b719ea83fff077/native/src/object_shard_coordinator.cpp) is the second real Acid contact path: the ordinary cell kernel stages one selected neighbour in a per-coordinate one-tick journal; the owner resolves intersecting strip candidates and exact local structural cell, rejects ambiguous contacts/immutable masks, reserves both payloads and executes the shared bite. It does not expose hidden body cells to ordinary transport or let World edit that inventory itself. The existing mutation path invalidates source slots on writes and moves. A variant must follow this contract as a source family, not add an unconditional second broad contact pass.

## Candidate descriptor and reaction table

| Field | Candidate |
| --- | --- |
| Symbol / name | MetalEtchant / Metal Etchant |
| ID | Unallocated. Scratch 329 is provisional **and overlaps the independent Raft Foam scratch ID**. Never combine patches without allocating distinct live appended IDs. |
| Phase, mobility | Liquid; movable, downward density exchange; ordinary Acid lateral CellularYield viscosity64 |
| Density / visual placeholder | 1050, RGBA(112,213,183,255) |
| Initial compact state | A255 finite bite capacity, B0. No new bytes, no overfill policy, no coating lookup, no timer restart |
| Hardness and conductivity | Non-hard liquid; no new charge, structural, or thermal effect |
| Source law | Same native sampled contact cadence and motion precedence as ordinary Acid, **different source-aware eligibility and debit** |

The following whitelist is an authored game rule only. Only accepted eligible contact samples consume source capacity. Values are simulation A-units and byte-roll thresholds; no chemical concentration or real kinetics.

| Contact class | Explicit material IDs/names | Accepted roll ≤ | A cost per one removed voxel | Maximum accepted bites from A255 against fresh targets |
| --- | --- | ---: | ---: | ---: |
| Weak/weathered | Rust29, RustedSteel65, VerdigrisCopper54 | 191 | 32 | 8 |
| Uncoated/conductive framing | Metal28, BareIron117, WroughtIron50, Copper53, CopperPipe69, SteelGrating66, Chainlink67 | 127 | 64 | 4 |
| Heavy uncoated structural stock | SteelPlate62, CorrugatedSteel64, SteelPipe68 | 63 | 128 | 2 |
| **Everything else** | Masonry, tiles, glass, wood/bio/smart materials, both ordinary and enamelled coatings (PaintedSteel63, EnamelSteel322), Wall, Water, other liquids/agents | Never | 0 | 0 |

For a successful bite, one target voxel becomes Empty. If A exceeds the tier cost, the source remains **MetalEtchant** with A minus cost; otherwise the source becomes Empty. Like ordinary Acid's final fractional bite, the last nonzero capacity may complete one target. A0 has no accepted bite. No own staged target etch, smoke or flame, conversion into stock Acid, even-sized global cascade, child material creation, or synthesis loop. This bounded one-stage cut is useful for clearly read selective loss; the stock broad staged etch and products remain unchanged. No special interaction with Water, Brine or Oil; their existing direction/density exchange rules still apply where supported. Protected materials are untouched by this source's kernel, not universally unbreakable or protected against unrelated fire, collapse, broad Acid or other reactions. Ordinary Acid can still affect the newly introduced material by its broad default; no bespoke mixing rule is asserted.

## Implementation detail and performance

The [native scratch patch](native.patch) adds two compact constexpr source-aware overloads around the old literal law plus a positive table, a source predicate, the provisional descriptor, and exact source admission/invalidation/pending-wake changes in World and the existing coordinator. Broad Acid's old decision implementation and explicit pair rules are unchanged. Biology, Soda Ash, the stock Acid-specific smart reaction handlers and botanical-cache safety checks remain literal Acid-only intentionally: do **not** broaden them just because the new liquid shares the kernel. That preserves the selective niche. No extra per-shard scan or per-cell storage. A regular world sample checks a small switch; existing source journal and existing exact row/strip ordering handle both source IDs. Owner scan activation is a pair of quantity-ledger lookups. Existing mask admission still scans potentially resistant body contact when the material is hidden; it subsequently rejects non-targets with no debit and no geometry mutation. It is not proof that huge object-shard situations have become cheaper, and accepted removal can legitimately dirty geometry and trigger collapse. Keep actual shard body masks and hardpoint/support rules intact. If measured performance is an issue, assess material eligibility of an already-resolved owner cell and actual geometry changes before expanding any work bounds; never add a new global search or delay local breaks just to hide hitches.

## Actual isolated native witness

The [witness.cpp](witness.cpp) links the **real** World, MaterialRules, and ObjectShard coordinator compiled with GCC 14.2 C++20, using standalone ground/attached architecture fixtures. For the detached test it instantiates ordinary World with transient composition, attaches the native Coordinator in every-solid architecture mode, discovers/promotes an actual one-cell structural owner, installs acknowledged geometry, then exercises the real admission/pre-tick/World/after-tick path. Legacy standalone Lab discovery cannot discover all metal stock; initial attempt refused correctly and the witness switched to the real attached architecture API, not an invented body or changed admission rule.

At fixed contact tick 43, native RNG selects the sole target and roll30, allowing direct positive and matched negative comparison without time-dependent sampling noise:

| Native mode (each of ground and actual detached owner) | Initial → final target count | Source A | Target payload |
| --- | --- | --- | --- |
| MetalEtchant / RustedSteel | 1 → 0 | 255 → 223 | removed |
| MetalEtchant / Copper | 1 → 0 | 255 → 191 | removed |
| MetalEtchant / SteelPlate | 1 → 0 | 255 → 127 | removed |
| MetalEtchant / Concrete | 1 → 1 | 255 → 255 | all material/A/B/temperature unchanged |
| MetalEtchant / EnamelSteel | 1 → 1 | 255 → 255 | same exact payload (wide ID322) |
| MetalEtchant / Wood | 1 → 1 | 255 → 255 | same exact payload |
| Broad Acid / Concrete | 1 → 1 | 255 → 219 | A0→192 stock staged etch |

Owners maintain exact wide-ID inventory accounting, no authored removal debit, and retire emptied bodies through the existing acknowledgement. Direct-law finite counts are 8 / 4 / 2; zero-A offers rejected. Old broad overload vs source-aware Acid wrapper compared 10,496 sampled valid-material/A/strength/roll tuples exactly. A separate unforced 36-pocket cross-chunk native World witness compared actual one vs four workers, exact material/A/B tuples at t100/t1000; all 18 targeted specimens remove, 18 protected remain. Etchant source identity and exact single debit maintained without manipulating contact ticks in those cases. Representative median sealed 4096-cell pocket: Acid 0.03473 ms/tick, etchant 0.03537. Alternating 2048 steel/2048 liquid cells: Acid 0.70663, etchant 0.93983. Both sampled three 80-tick replicates, trajectories diverge; this is an isolated CPU timing, **not** equivalent-work performance or detached-world/gameplay FPS. The new variant can be more expensive when it does more work; do not claim a speedup.

## Reproduce and admission gates

In a **disposable** checkout of b88087d4 (never apply the provisional patch to the active draft or a later catalogue):

```sh
git apply --check /path/to/metal_etchant/native.patch
git apply /path/to/metal_etchant/native.patch
python3 tools/lcb/derive_capability_matrix.py
python3 tools/lcb/policy_contract.py
python3 tools/lcb/native_policy_artifacts.py
g++ -std=c++20 -O2 -pthread -Inative/include /path/to/metal_etchant/witness.cpp \
  native/src/world.cpp native/src/material_rules.cpp native/src/scheduler_geometry.cpp \
  native/src/settled_world_discovery.cpp native/src/object_shard.cpp \
  native/src/object_shard_coordinator.cpp -o metal_etchant_witness
./metal_etchant_witness
```

The generated scratch LCB matrix gains seventeenth liquid row (CellularYield default; other families rejected as with stock Acid). No production ID or persistence policy changed here. Adoption must allocate after the then-current catalogue, regenerate official capabilities/wire/native artifacts and audit the *changed liquid row set*, versioned compatibility/fallback and runtime matching. Do not simply acknowledge an old digest as equivalent when the real liquid roster changed. Audit catalogue/picker/help, explicit material family queries, quantity/canonical interaction metadata (currently broad Acid representative for RuleKernel::Acid), STRATA attachment and render fallback; actual Play collision, authored strata and visual layer semantics are separate. If deliberately admitting a neutralizer or bio reaction later, specify an explicit variant rule rather than generalizing every stock Acid-only consumer. Default paint should initialize A255; manufactured empty-source A0 is inert in this scratch law, not generated by the actual bite. Verify old-save compatibility, live ID refusal/migration as required, reset, both grounded and moving/rotated or overlapping owners, no double charge after source write/move, mixed broad/variant competing source order, and no-target geometry revision changes. Test actual broad Acid regression suite where code changes enter production. No GUI, render, saved canvas, attached STRATA, moving-body, mixed-source conflict or huge-collapse benchmark is claimed by this draft.

See [evidence.txt](evidence.txt) for the exact witness output and limitations. Next distinct niche: downward finite Ember Drip, rather than a second cosmetic colour of this Acid variant.
