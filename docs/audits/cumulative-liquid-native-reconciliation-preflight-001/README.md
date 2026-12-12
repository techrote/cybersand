# CUMULATIVE-LIQUID-NATIVE-RECONCILIATION-PREFLIGHT-001 — Astra handover

2026-12-05 UTC. **Experimental / Draft/HOLD. Source reconciliation partial; execution not yet established.** No merge, Ready promotion, production runtime selection, global default change or physical owner acceptance. Do not mistake donor execution for combined-source evidence.

## Actual checkpoints and donor selection

| Stage | Commit | Tree | Disposition |
| --- | --- | --- | --- |
| C0 | 2268eb67ec2f0fff4c37d43e351a9c1c841c7e03 | 435c3303c99f0e4d7e8eaa3a55399f87390ecd5e | #905 retained baseline |
| C0.1 | 60213abd6acd76bcbc832c3ab6bbcd7c00517146 | 2963c0f1d3554e5f413a4985e5e40c0af2d9714a | Native staging |
| C0.2 | baf4b6025e961c61352628be774c2ba5cdbfd2ae | 55aaab56067a162be4c60bf9546170938db2e864 | Application staging |
| C1 | e525bb572649a3e6a927383484a3a89eec2bb30e | cabc3bd15664fa7a4c3a21ac29d08fe725b3948c | Genuine two-parent accepted-main merge |
| C2a | a93d504eed5130909cbe634ad9aff144fe4522cc | 5cf47495edec221f5a927de989e5704cda495fec | B2 botanical cache invalidation correction and fresh-restore test |
| C2b | 701c7fc94016d77f560bebaab63b721cba1487ad | 8dce4b200bb18e7f14d8cb9675dd8857d8cc9ecf | Six exact protected-source transitions, pending guard execution |
| C3 | not qualified | — | Combined app source exists, no resulting-source Godot execution |
| C4 | not created | — | #922 remains separately owned and unmerged |
| C5 | not achieved | — | Requires executed source and matched evidence |

C1 retains actual main `05e8049054bc3b7ef8c87a809ffd1c57fcba972e` (tree `596592a843aaddbb3bca35fa20e0998bd19ccddc`) as second parent. Main #920 merged at 2026-12-05 02:16:46 UTC. Compare main to C2a: ahead 816 / behind 0; merge base is exactly accepted main. The full three-way tree comparison against `7b991938a2b66e3d82e062873eac654eada02282` found 7,702 cumulative-only paths, 40 main-only and 30 shared changed paths. See [C1-HISTORY-JOIN.md](C1-HISTORY-JOIN.md), [NATIVE-STAGING.md](NATIVE-STAGING.md), [APPLICATION-STAGING.md](APPLICATION-STAGING.md), [C2A-BOTANICAL-INVALIDATION.md](C2A-BOTANICAL-INVALIDATION.md), [C2B-PROTECTED-SOURCE.md](C2B-PROTECTED-SOURCE.md).

- #878: cumulative ancestor `6639cedf0ba6c357d871d0be56aaf5a8982a2f47`; final donor `ac0c0da661f56ed017243e214742b74e287bd3d5` is one publication-only commit (Windows DLL pointer and two manifests). Do not re-import.
- #887: exact donor ancestry retained, zero missing commits relative to C0.
- #886: cumulative ancestor `b009820be21c2fa82f9e87bf47b659f0f3f3a478`; final donor `d52688eb2e49079019db66ac81abf7cedc80ed3e` is one publication-only commit (two native pointers and four native/Rapier manifests). Do not re-import.
- #905's 11/11 original jobs (run 47384441140) remain historical evidence.
- #913 head `c6b83434364faa40a1b27ab4f8f3927ee0492c48` remains independent; proposed corrected source b2edb331 and route-only qualifier are frozen; no competing Workbench fixes imported. Its PR reports Windows full GDE failure 0xC0000005 in test_liquid_desktop_default_host despite 92 assertions, zero assertion failures and six retirement witnesses. Do not waive the independent coverage reducer or attribute cause.
- #922 head `27d41d8b8512bab6220be3e6ae707499a44ba84c` remains unmerged at inspection. Preserve current #920 launch in this branch; stack only the independently handed-off #922 successor later, as a distinct C4, including adv2 canvas, preset, explicit launch, ballistic capacity, config readback and tests. No #922 solver-law claim.
- #917 H execution and #924 current independent work not imported. No Salva import.

## Downstream compatibility map (source/API review, not executed compatibility)

The exact combined source for the map is C2b above. Consumer heads below are observed PR heads, not newly qualified adoption candidates.

| Consumer | Observed head | Actual integration boundary / next witness |
| --- | --- | --- |
| #917 M5 | 3925554479c106c06c17ac695cdb4c014e7c1755 | Keep its actual executed H source 6c008c411beb9fbfb0fd8546f30850e2c7cecbdf and Registry/Coordinator. Reconcile world.hpp, world.cpp, world_quantity.inc, world_pressure_bulk.inc, world_wave.inc, native adapter and prepared-world interfaces. Check exact stored-cell relocation and B2/ballistic visible+overfill+in-flight custody across edits, compact retirement, terrain and botanical invalidation. No competing M5 ownership. |
| #924 M5 | 21a3f4e1d68e169b81861ccaff4f70a9b816b911 | Current independent four-slot bounded compact lifecycle. Use #917-compatible source join above; validate completed pose/generation, credit and acknowledged retirement before reuse. Do not import its entire programme. |
| #897 vehicles | 99e59380deb02a19d8fade7ecb3ce84da943c4c1 | Preserve segment-duration admission correction and immutable completed-body readback. Refresh native occupancy and prepared-world construction; test moving masks and terrain change against each selected water law, separately measure buoyancy/water-relative drag, track traction/excavation, aircraft water contact/cargo/breakup. Do not infer reciprocal hydrodynamics. |
| #900 thermal | 2cbb44fbd18296e9693244963f42d0556655d760 | Retain bounded FreeMass donor qualification only. world.cpp, world_quantity.inc, world_pressure_bulk.inc, world_wave.inc and ballistic transfers are future energy-payload custody seams. Require energy ledger for each alternate liquid transfer, exact stored-cell relocation and coherent fragmentation. Numerical temperature equality alone is insufficient. |
| #912 Web | 2c3fefa21f1aa89136345b124afae6afa4ca45e3 | Rebuild WASM from combined native sources and actual selected material catalogue. Shared Workbench construction, launch, generated ID menus and browser persistence must be independently exercised; check worker counts, allocation ceilings and browser capability. Desktop qualification is not Web evidence. |
| #893 Salva | d13cab99655798dae0a95be142a3885e9cd1b4ef | Separate particle authority and bounded FreeMass reservation/debit/admit/refund/deposit escrow; shared terrain collider, authoring, native material and segment boundaries only. |
| #923 Salva | facb79a11cef5fe54f0b3ae98fb55f43606f3a6f | Bigger particle sizes and interpolated pixel field; retain experimental separation, no default change or assumption that larger particle exchange inherits radius-4 qualification. |

## Actual runtime frontier

Both accepted main #920 and #905 runtime bytes are historical/stale for this new source union; accepted #920 native pointers/manifests are retained as source-bound historical custody, NOT a new runtime choice. Rebuild Windows/Linux native test executables, GDExtension, all affected native helpers and any affected Rapier/helper binaries after verifying complete build inventories. Check exact source commits/tree, build inputs, Godot version, dependencies, dynamic load, source receipt and LFS publication. Rebuild WASM separately. Do not arm the historical branch-scoped PressureFlow publisher on this branch. Keep 32,768 Ballistic parcel capacity distinct from 32,768 terrain rectangle cap.

## Qualification status and unresolved gates

Local checkout failed because github.com could not be resolved. Connector permits source reads and Git objects, not shell/CI dispatch. Resulting-source compilation, native test populations, fresh botanical oracle, sanitizer, MSVC/Godot, runtime builds, docs/M11/repository/compatibility/retrieval policy checks, owner canvas and matched performance matrix are **NOT RUN at this checkpoint**. Existing PR workflows are the only immediately available execution route. Do not promote Ready or weaken draft qualification rules.

Retain all original adverse outcomes: material ordinary-tail and AMD retention, botanical maturity/rest, original large forest matched controls, full-law TSan spill timeout, Water apparatus, Architecture routes, mechanical owned/legacy throughput, all twelve CCD physical failures, Windows lifecycle, exact live coherent-state reconstruction, #913 initial-request readiness. These have not been cleared by #920 or this source join.

Principal unresolved new seams: B2 botanical cache test and broader motion/occupancy invalidation; validate B2 time accounting separately (currently outside cumulative pressure-preparation scope), combined configuration correctness/retained setup/recovery; validate all fixture predicates including LIFE011 44-control population. Source custody is not scientific qualification.

## Astra handoff order

Use C2b plus this source-bound handover as a **provisional source starting point**, not a qualified executable. Specialist A: compile and test exact native union, prove ordinary PF equivalence, B2/ballistic conservation and fresh-restore botanical fixture, original adverse material obligations, matched three owner canvases (adv2 after C4); correct integration failures without changing selected laws. Specialist B: Godot construction readback, persistent Workbench/session fixes only through independent handoff, moving mask and actual mechanical consumers, M5 adoption boundary. Specialist C: resulting-source guard/doc/M11/retrieval checks, MSVC/sanitizer and source-bound experimental runtime inventory and CI; keep historical manifests distinct. Principal: reconcile actual evidence, review C4 only after Wave owner handoff, choose C5 only after actual execution. No production promotion.

This is real implementation history with unqualified source, not a completed C5 mission. No separate historical portfolio census restarted.
