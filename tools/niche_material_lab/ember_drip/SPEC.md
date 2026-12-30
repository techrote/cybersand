# 003 Ember Drip — research-only protomaterial

**Source pinned:** CyberSand main `b88087d4df22c6daab168fd792b719ea83fff077`, not the draft branch. This is a fictional pixel-simulation material, not a real substance or combustion model. Scratch-only ID 329: deliberately overlaps the independent Raft Foam and Metal Etchant patches; never apply these three patches together or allocate 329 in production without a fresh catalogue reconciliation.

## Why a distinct material?
- `native/include/cybersand/material.hpp`: Fire6 is Gas, density 5, upward, initial A240; Smoke4 is a gas. Spark34 is a short-lived upward Agent with electrical effects, not downward thermal transport. Coal27 and Ash134 are downward powders, but the burning Coal kernel pauses falling while state B is burning, emits stock Fire/Smoke and eventually Dust or doused Coal. MoltenGlass36 and Lava8 are distinct heavy liquid families; replacing their law or repurposing them would alter existing behaviours.
- `native/src/world_base_kernels.inc`, combustible case: stock fuel consumes its burn budget, emits via the existing sampled fire emission path, and can produce Ash at burnout. It doesn't provide a deliberate finite downward ignition-carrier. Fire itself drifts upward. `world_expansion_kernels.inc` EmberBloom217 grows a living stem upward; `world_compound_kernels.inc` EmberScreen276 emits rising Fire/Smoke. Neither closes this role.
- `world_rule_prelude.inc`: stock `offer_fire` delegates to `ignite` and respects absorption-quench and fuel-specific burn duration. Ordinary offers may dry fuel or light other materials. We restrict contact to already-dry, nonburning `RuleKernel::Combustible`, immediately below. Do not add to `is_hot` or general reaction pairs.

## Minimal behaviour contract
| Field | Scratch value/rationale |
| --- | --- |
| Role | Orange, hot-looking falling powder for controlled downward transfer in a game |
| Descriptor | Powder; density 600 (between Ash420 and Coal1300); no exchange, no lateral flow; one-cell Moore radius; Expansion kernel |
| State | A96 native active updates, B0; not temperature units or physical time |
| Movement | Down into Empty; otherwise deterministic left/right slope step; never swap with Water/Fire/Smoke, never travel upward; no invented cohesion or liquid pressure |
| Quench | Any adjacent Water/Brine wins over motion and ignition; becomes ordinary Ash, preserves liquid, no Steam spawn |
| Landing | One directly-below, dry, unlit stock combustible cell may receive a strong stock ignition offer. Successful offer consumes the carrier to ordinary Ash. Blocked or ineligible landing cools in place, or continues downward diagonally if possible |
| Extinction | A decrements before a move so the lifetime follows the cell; exactly A96 updates in isolated blocked witness. Once A<=1 becomes Ash. No self reproduction or extra hot product |
| Negative scope | No broad heat classification; no direct general melting, electric trigger, explosive powder special case, or drying of damp fuel. Ash has its own existing subsequent interactions; external systems may still interact with this new ID once admitted |
| Generation | POC is explicitly seeded by authoring or test only; no global burning-solid emission changes. Later candidate: select a few fictional fuels and replace, not augment, some existing terminal Ash outcomes with one Drip. This is a separate design experiment: enforce per-fuel one terminal product, prove closed-loop finite fuel/drip budget before adopting. No change to stock Fire pathway now |

### Authoring sketch
A sealed metal maintenance chute has a small pre-authored Drip pocket over a removable lip. Opening that obstruction admits falling Drips into a lower room and lights one authored dry combustible contact, which can drive a pre-existing smart-material exhibition chain. Side-by-side, an equivalent wet catch-pan extinguishes the pocket to cold Ash. A third closed contact shows the carrier falling down a chute whereas normal Fire starts above the same target and rises away. Don't imply literal glow yet: colour only, no shader or lighting effect was added. The eventual Workbench implementation should expose lifetime and response with an optional emissive material finish only as a distinct future task.

## Actual isolated native evidence
Local Linux C++20 build used the exact source above restored from existing scratch, with only the attached `native.patch`. Liquid roster remains 16; descriptor count grows 329→330, non-liquid count 312→313, capability/catalogue digests regenerated. Witness uses actual `World` and scheduler, not a proxy model. Observer:
- dry Drip starting 11 rows above Wood ignites at t11 (two dry columns); first move is down one cell with A95 carried.
- Fire in matched upper position and Water-/Brine-intercepted Drip columns never ignite Wood during t1..120. Separate isolated wet tests show Drip becomes Ash in one update, exact Water or Brine material preserved, fuel B=0.
- A fully blocked carrier remains active with exact A=96−t and becomes Ash on t96.
- 36 independent pockets across 32-cell chunks, exact comparison of all material/A/B tuples across full 224×224 region at t1,10,30,120 between 1 and 4 workers; four observed, zero differing tuples. Zero Drip cells at t120.
- See `witness.cpp` and `evidence.txt`; this is not serial-vs-phased parity or full regression/temperature/attached-owner qualification. No map, UI or rendering test, save/reload, production ID claim or throughput claim.

## Reproduce (separate disposable checkout only)
```sh
git checkout b88087d4df22c6daab168fd792b719ea83fff077
git apply /path/to/ember_drip/native.patch
python tools/lcb/derive_capability_matrix.py --check
python tools/lcb/native_policy_artifacts.py --check
mkdir -p /tmp/ember-witness
g++ -O2 -std=c++20 -pthread -Inative/include /path/to/ember_drip/witness.cpp native/src/world.cpp native/src/material_rules.cpp native/src/scheduler_geometry.cpp native/src/settled_world_discovery.cpp -o /tmp/ember-witness/run
/tmp/ember-witness/run
```
Before adoption: reconcile live catalogue and ID allocation; audit editor, downstream enum consumers, save/serialization, policy vectors, shader registry without authoring shader here; check all stationary and moving ObjectShard contact mask semantics, stock Fire regression, damp fuels, temperature field and contact scheduling/cadences; evaluate visual density and gameplay in engine. Existing code only reads visible terrain; moving-body payload ignition is not supported/proven. Test wide authoring seeds at fresh ID and worst-case many grains for cost. Do not claim full thermal simulation or unconditional lifetime while offscreen/sleep-paused. Keep as an explicit curated material; do not alter legacy fuels without separate authored feedback.
