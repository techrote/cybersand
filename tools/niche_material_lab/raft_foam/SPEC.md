# 001 · Raft Foam

**State:** Draft proto-material. Isolated native implementation/witness only. Not a live palette item, not a new Water solver, not a load-bearing material, not yet a playable Workbench release.

**Purpose:** a paintable, deformable floating mass that emerges as cohesive blobs or rafts on a flooded floor, stays where it collects rather than behaving like smoke, can be nudged or dispersed by other falling matter, and ultimately drains away/pop-clears. Useful as readable containment-tank spill debris, a temporary floating obstruction/plug in a narrow overflow, or a movable object to experiment with at water level. A hot process can quickly collapse nearby foam. Those gameplay layouts are proposals, not claims about actor collision or guaranteed flow-through.

### Source check, why not stock Foam?

Exact examined base: [b88087d4](https://github.com/techrote/cybersand/tree/b88087d4df22c6daab168fd792b719ea83fff077) (tree `c0f17352641ec3ba7c09fe79614479d7ee493c18`).

- [material.hpp](https://github.com/techrote/cybersand/blob/b88087d4df22c6daab168fd792b719ea83fff077/native/include/cybersand/material.hpp) defines Material as uint16_t, 329 allocated slots (0–328 including invalid 10), 512 physical catalogue capacity. Foam **37** is Gas density 6, Up, lifetime 120, no lateral yield. [world_base_kernels.inc](https://github.com/techrote/cybersand/blob/b88087d4df22c6daab168fd792b719ea83fff077/native/src/world_base_kernels.inc) explicitly makes Foam rise into air, drift and disappear. Simply darkening it or changing density does not stop the hard-coded upward empty motion or add cohesion. Foams 163 and 262 are not movable: Reactive Foam expands finite credits and cures to Aerogel ([artistic kernel](https://github.com/techrote/cybersand/blob/b88087d4df22c6daab168fd792b719ea83fff077/native/src/material_renaissance002_artistic.inc)); Foam Concrete is structural stock. Paste and Slush are downward whole-cell yielding liquids at 1300/1080 density, Morph Gel/Repair Gel are distinct smart liquids. Do not alter any of them.
- [World movement](https://github.com/techrote/cybersand/blob/b88087d4df22c6daab168fd792b719ea83fff077/native/src/world.cpp) already owns obstacle/mask checks, dirty/wake, full cell-tuple movement and retained Wave face retirement; [material rules](https://github.com/techrote/cybersand/blob/b88087d4df22c6daab168fd792b719ea83fff077/native/src/material_rules.cpp) require direction, relative density and target exchange approval, not just density. Default Workbench WaveFlow bypasses Water's per-cell kernel, so a genuine WaveFlow positive control matters.
- [PrecisionStorage](https://github.com/techrote/cybersand/blob/b88087d4df22c6daab168fd792b719ea83fff077/native/include/cybersand/precision_storage.hpp) already has 16-bit material and A, 8-bit B, 8-bit finish and 8-bit epoch in 8 bytes. No new lane is needed.

### Proposed descriptor & rule

| Field | Candidate | Meaning |
| --- | --- | --- |
| Symbol / authoring name | RaftFoam / Raft Foam | Additional variant of ordinary Foam, not a look |
| ID | Unallocated; scratch patch uses 329 only at pinned 329-slot base | Never serialize this provisional ID into main's starts |
| Phase | Gas, movable | Reuse non-hard loose-cell classification; not a pressure solver |
| Density | 960 (Water 1000, Brine 1120, Oil 800) | Slight positive aqueous buoyancy. Not air-density matching and not a force/percent lift calculation |
| Direction & exchange | Up, target exchange enabled | Candidate explicitly attempts whole-cell upward swaps only into Water or Brine; existing movement rules may allow other materials to displace it |
| Lateral flow mode | None | Specialized sparse local nudge; viscosity index 0 unused; not a selectable CellularYield/FreeMass liquid |
| Cohesion | Local Moore-contact score; acceptance threshold 0 | No clusters, flood fill, mass solver or rigid body allocation |
| Lifetime | A=180 at paint, B=0 | A loses 1 on global four-tick lane; direct existing `is_hot` (Fire, Lava, Spark, Molten Glass) costs 24 instead on that lane. At depletion 1 foam cell → 1 Empty, even if trapped. No water return, fuel, child growth or chain explosion |
| Mechanical/conductive | No hard surface or granular support, no new charge semantics | Not a walkway, payload carrier, pressure seal, load cell or physical slab. No thermal simulator introduced |
| Provisional display | 208,235,219,255 | Colour-only placeholder; no shader or FX work required to evaluate the native law |

1. In the old `RuleKernel::Foam` dispatcher, specialize only the new symbol. Keep the literal old branch unchanged. Quarter-rate lifetime uses global tick modulo four, reducing phase chasing for moving cells. Retain sparse activity with `keep_cell_active` because expiry and nearby water movement are future work. A nominal unmasked cool cell age of 720 selected ticks (~12 s at 60 Hz) is a tuning target, not an absolute guarantee for masked/sleeping or externally displaced cells.
2. Approximately 1/4 of visits attempt any motion, deterministic coordinate/tick stream 2071. Count same-material Moore neighbours at source and each eligible proposed neighbouring destination, ignoring source itself in prospective count. Let Δ = prospective minus current. Score upward into Water/Brine = 2Δ+6; downward into Empty = 2Δ+3; lateral into Empty = 2Δ−1; upward into Empty = 2Δ−4. (The last admits only a strong positive bond gain; it does not fly freely into air.) Highest non-negative score wins; deterministic choice order above, upper diagonals, below, lower diagonals, sides. Left/right use existing direction stream. At most one attempted native move. Empty moves do not swap; wet rises permit the normal exchange law.
3. A candidate may stretch and reconnect without component labels; it can fragment under active flow. This is a small local proxy for interfacial cohesion, not a surface-tension solver. There is no new per-cell allocation, per-blob owner, loop across world coordinates, or extra unrelated simulation state. At most radius 2 reads and radius 1 writes, bounded eight-neighbour scoring; use the native World cursor and movement owner. In a dense region improve the number of reads if costs prove high rather than imposing a global artificial cap. Prefer keeping the hot path narrow and visible gameplay first.

### Reaction & balance matrix

These are intentionally fictional engine rules. Actual prototype only proves the rows named in the evidence.

| Contact/operation | Intended behaviour |
| --- | --- |
| Water at rest | Rise as a compact temporary floating mass, preserve exact stored water quantity (no conversion). |
| Flowing Water / Brine | Deform and collect where current geometry permits; no bespoke flow solver. Brine is allowed by the draft wet target predicate but remains untested. |
| Empty / dry floor | Drift only on sparse accepted motion; downward Empty moves slowly settle or preserve local compactness. Cannot freely rise into Empty. |
| Hot contact | Consume A faster; collapsed cell becomes Empty, no added water, fire or smoke. Does not claim to extinguish Fire; it is not a suppressant. |
| Stock Acid | No new pair reaction. Existing broad acid law treats new material as susceptible by default (threshold 255, cost 24); not acid-proof. No claim of net mixture or heat behaviour from that interaction. |
| Other liquids, powders, agents, hard stock, pressure | No special pairing or value transfer. Existing density rules may let a heavier downward grain/liquid displace foam. No own swapping into Oil, Lava, or metal; no guarantee about actual flow until tested. |
| Expiry, erase, reset | Finite cell lifetime; no autonomous spawn, mass duplication or restart of the timer. Ordinary paint/erase/authoring resets supported only after proper integration. |

Example experiments for later mapper/user: (a) paint 8×8 foam under a reservoir outlet, unpause and watch a skimmable-looking raft emerge at the surface vs Foam37 floating to the ceiling; (b) use an existing empty overflow channel, place foam in the water and compare the rate of real fluid outflow with and without it; (c) author a closed, lit hot quench room and observe foam response at the hot/cold boundary. Show only actual native outcomes; don't add a scripted indicator.

### Integration obligations (not part of this isolated prototype)

Allocate an appended ID on the live catalogue and regenerate canonical material capabilities, picker/help, persistence and wide IDs as appropriate. Retain exact current material meanings and reserved 10. Regenerate all [LCB identity and vectors/receipts](https://github.com/techrote/cybersand/blob/b88087d4df22c6daab168fd792b719ea83fff077/docs/architecture/liquid-solver-family-policy.md#regenerating-identity-after-a-material-or-rule-edit); this test only regenerates the capability matrix, wire vectors and native header for scratch. Confirm unchanged 16 liquid rows, update the outgoing digest acknowledgement for older authored starts only when liquid semantics unchanged, and retain strict stale-runtime refusals. The prototype changes no authored data. If accepted, verify authored material presence in Workbench palette, save/reopen/refusal of provisional ID, reset, same-layer and attached/independent STRATA placement, native render uniform fallback, pressure family and overlap with body masks. Use MaterialRules capability (non-hard/non-granular) for proper ObjectShard behaviour; no new detached physics. A live procedural lookup or Cloner may explicitly create foam once admitted; that is a real source and must be accounted normally, not a self-propagation loop.

### Runnable POC and matched controls

Use a **disposable** checkout of the source pin. The included [native.patch](native.patch) is a research sample, not applied to this draft's real runtime. It appends an isolated symbol to the exact old enum and modifies only the existing Foam dispatch. Never apply it unreviewed on a later catalogue.

```sh
# In a disposable checkout of b88087d4..., using this research directory's files:
git apply --check /path/to/raft_foam/native.patch
git apply /path/to/raft_foam/native.patch
python3 tools/lcb/derive_capability_matrix.py
python3 tools/lcb/policy_contract.py
python3 tools/lcb/native_policy_artifacts.py
g++ -std=c++20 -O2 -pthread -Inative/include /path/to/raft_foam/witness.cpp \
  native/src/world.cpp native/src/material_rules.cpp native/src/render_snapshot.cpp \
  native/src/scheduler_geometry.cpp native/src/settled_world_discovery.cpp -o raft_foam_witness
./raft_foam_witness
```

No test is a standalone imitation of the engine: the witness links the actual native World. No Godot, Vulkan, pressure/IN, shader or player interaction claim. The ordinary Foam37 path is kept byte-for-byte; same World/geometry/paint quantities, same loaded movement rules. See [evidence.txt](evidence.txt) for the result and machine/compiler limits.
