# 042 · Pendant Brick (draft passive construction/botanical variant)

**A fixed, ordinary-looking brick which accepts SaltVine roots on its underside, but is not DockMoss backing on its walking face.** Existing brick supports both; most other ordinary masonry supports neither under this exact native botanical rule. Pendant Brick is a deliberately narrow alternate for authored overgrown bridges, cave shelves and floating islands: leave hanging vegetation in the player's lower passage while keeping the deck from growing DockMoss along the same strip. It provides intentional ecological routing without a powered switch, a global plant inhibitor or a new vegetation source. Other plant families can still grow according to their ordinary rules; this is not a blanket foliage-proof wall.

## Exact source audit

Research parent `eb53aaf4fd17c33b04448135aa7a8b1bf9541adf`, material registry `native/include/cybersand/material.hpp` blob `30bb93fa33b1a875a1ba3600050f703f64095dc9`, 329 slots, 16-bit material identity, 512 descriptor capacity. Symbols below are names only, not assigned IDs.

- RedBrick and IndustrialBrick are fixed Solid with RuleKernel::None, normal game density 1900/1950, A/B zero. They provide the exact two-material botanical backing predicate in `native/src/world_expansion_kernels.inc` blob `ccaf83a4187e45e29f1e2d4a552ba6f8ae4da6fe` lines 791–835. DockMoss roots need brick directly below plus actual Water contact; their horizontal shoots also need brick directly below. SaltVine roots need brick directly above plus Brine contact; existing downward descendants instead follow their exact supplied parent. Neither system treats ordinary Slate or Wall as a brick backing in this branch.
- The stock SaltVine/DockMoss/AshFern branch already retains authored root A=0, finite parent indices, B supply threshold and slow lifecycle timing. On missing supply the existing root B decreases by 32 to zero on due accepted updates; on supplied contact it increases by 64 up to 255. SaltVine has up to twelve downward descendants; no new root or extra chain may be made by the backing. The generic Water/Brine wet contact is not consumed by this existing predicate. No new stock, lifecycle branch or timer is needed on the candidate itself.
- The shared prelude `native/src/world_rule_prelude.inc` blob `ae4807c14f1985007fdeded56fea4dee1c781283` already computes the slow lifecycle lane with staggered 8-tick timing. Do not introduce a second update schedule. Real activation, ownership and cadence remain native qualification work.

This is distinct from Siltprint Tile, which records exposure and converts, and the Raft/Rattle Foam transport/lifecycle experiments. No earlier niche is a stateless selective biological backing. It neither gates material motion nor consumes a fluid.

## Proposed descriptor and single local rule

Fixed Solid, nominal density 1950 game units and the ordinary IndustrialBrick mechanical/thermal intent. RuleKernel::None; nonmoving, non-fuel, A=B=0, no signal/charge/payload, no flow, no occupied exchange, no emitter, no special shader. Do not assume descriptor approximation alone guarantees existing mechanics, acid response, structural membership or rendering; audit those during integration.

For the existing **SaltVine authored root** branch only, extend the stock exact brick-support predicate to accept a directly above PendantBrick sample iff it is:
* actual stored visible foreground Play stock, stationary, with coherent current identity and authority (no invisible masked/foreign/detached ownership or overlay stand-in);
* ordinary initial A=B=0; never refresh, write, debit or consume the backing;
* the exact direct cardinal support above, not side, diagonal or below.

Keep the existing RedBrick/IndustrialBrick predicate, including its current legacy visibility behaviour, unchanged. Keep the existing Brine contact requirement, held/inhibitor handling, parent chain validation and slow lifecycle timing unchanged. For DockMoss (both root and horizontal child destination support), PendantBrick is **not** eligible; the ordinary two-brick predicate remains untouched. For adult SaltVine descendants, AshFern, BranchVine, generic Plant and every other species, the existing rules remain unchanged and must not be routed through the new helper.

| Matched layout | Root supply using ordinary wet contact |
|---|---|
| RedBrick/IndustrialBrick, correct face | Both existing species retain existing support |
| PendantBrick directly above SaltVine root, coherent zero-state stored stock, Brine | SaltVine supplied |
| PendantBrick beneath DockMoss root or horizontal child | No DockMoss support |
| PendantBrick above SaltVine without Brine, held root, wrong face, hidden/stale/foreign/detached/nonzero-state sample | No new support; existing decline or idle law |
| Slate/Wall or other non-brick support | Existing negative unchanged |

The new predicate is a bounded, at-most-one direct support check on an existing due root visit. **The backing is strictly conserved:** one authored brick remains one identical brick, no special writes to it, no A/B mutation, no new quantity, no transformation or spontaneous plant. There is no per-brick state or timer, no looping over components, no material ID assignment in this draft. The ordinary plant growth mechanism may still create its existing finite descendants, not a cell-count conservation claim for native biology. Existing supplied root may keep its prior plant B unchanged or native growth may proceed; the new material only changes eligibility. If the backing disappears or becomes invalid, ordinary root supply ceases and the existing fade/parent-chain rules take over; no forced immediate child deletion or replanting. Reinstallation is explicit authored stock, not self-repair. False positives on old brick would regress existing maps.

## Implementation seam and acceptance boundaries

A narrowly scoped future native change belongs at the existing SaltVine root's direct-above support read, not the shared `brick` predicate (which would accidentally enable DockMoss). Preserve old calls untouched. Only perform additional stored/domain validation after visible identity equals the new candidate; maps without candidate bricks incur no additional support scan. Prove that a real stored support read and coherent authority can be supplied in the existing worker/read domain; where not proven or supported, do not admit the additional candidate face. Do not assume `cursor.visible` establishes storage/ownership or mutate ownership flags to make it pass. Candidate itself remains RuleKernel::None and schedules no extra wakes. Ordinary edit/neighbor wake behavior, STRATA, ObjectShard, masks, cross-chunk boundaries, save/reopen and mechanically plausible stock require separate native verification; exclude attached/detached body support until proven.

Native qualification should compare three equal-depth lanes of red or industrial stock, Pendant Brick and Slate: equal independently painted SaltVine root state and Brine contact beneath each; separately run DockMoss atop all three with Water. Count real mature B, actual descendant index/stock, and roof/ledge appearance on the same camera, then remove just the support or wet source and compare native fade and parent loss without adding a new disposal law. Test wrong face and diagonal, masked visual-only and detached-owner negatives, inhibitor, dry control, ordinary empty/occupied destination, cut descendant cannot create own root, row across chunk boundary, 1/4 workers, and save/reopen. Confirm existing foliage families, normal density/strength/collision/thermal semantics, no existing maps changed, no extra global activity, and native cost. Not a real horticultural/chemical specification.

## Standalone evidence

The accompanying oracle models only the new root support eligibility and the existing root supply/readiness decision, not World physics or child growth. It tests the legacy backing equivalence across both plants and wrong-face/ownership cases, exact no-support-write conservation and supplied/unsupplied root state progression under synthetic due/acceptance flags. Existing non-root decisions are explicitly delegated to native behavior (not approximated). See executed output in the journal/index. Native execution, scheduling, material appearance and physical map performance are not qualified.

Executed Node v24.24.0: `{"symbolicRows":55296,"checks":4479053,"newlyEligible":1,"matchedRootSequences":8}`, exit 0. A ready result means eligibility to attempt the unchanged ordinary child placement, not a created child or evidence that an actual destination was Empty. All backing tuples unchanged, including synthetic temperature/finish/epoch; one newly eligible support combination. Eight matched root sequences plus dry/denied/delegated and missing-support controls.
